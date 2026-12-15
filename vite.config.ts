/// <reference types="vitest/config" />
import { defineConfig, loadEnv, type Plugin, type ProxyOptions } from 'vite'
import react from '@vitejs/plugin-react'
import path from 'path'

// Vitest 读取本文件的 test 段；此处显式声明，避免 vitest/config 与根 Vite 插件类型相互冲突。
declare module 'vite' {
  interface UserConfig {
    test?: {
      testTimeout?: number
      hookTimeout?: number
    }
  }
}

/**
 * 运行时的 wasm 由 public/libredwg/ 提供（prebuild 拷贝），应用始终通过
 * LibreDwg.create(wasmBase) 指定 locateFile。但 @mlightcad/libredwg-web 的
 * Emscripten glue 里还有一个 `new URL('libredwg-web.wasm', import.meta.url)`
 * 兜底分支，会让 Vite 把同一份 9.5MB wasm 再 emit 到 dist/assets/。
 * 该分支只在未传 wasmBase 时才会执行，构建时直接移除这份重复资产。
 */
function dropDuplicateLibredwgWasm(): Plugin {
  return {
    name: 'drop-duplicate-libredwg-wasm',
    apply: 'build',
    generateBundle(_options, bundle) {
      for (const fileName of Object.keys(bundle)) {
        const output = bundle[fileName]
        if (output.type === 'asset' && fileName.endsWith('.wasm') && fileName.includes('libredwg-web')) {
          delete bundle[fileName]
        }
      }
    },
  }
}

/**
 * 本地开发镜像线上 Nginx 对 /api/ai-quote 的网关限制：
 * 仅允许无查询参数的 POST 请求，提前在开发期拦截 GET/DELETE 或 ? 参数，避免上线返工。
 */
function guardAiQuoteDevProxy(): Plugin {
  return {
    name: 'guard-ai-quote-dev-proxy',
    apply: 'serve',
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const rawUrl = req.url ?? ''
        const [pathname, query] = rawUrl.split('?', 2)
        if (pathname !== '/api/ai-quote') {
          next()
          return
        }
        if (req.method !== 'POST') {
          res.statusCode = 405
          res.end('405 Not Allowed')
          return
        }
        if (query !== undefined) {
          res.statusCode = 400
          res.end('400 Bad Request')
          return
        }
        next()
      })
    },
  }
}

// https://vite.dev/config/
// Vitest 3 reads this file automatically for aliases and plugins.
// Test-specific config (environment, globals) uses vitest defaults.
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, __dirname, ['VITE_SUPABASE_URL', 'QUOTE_REQUEST_FORWARD_SECRET']);
  const proxy: Record<string, string | ProxyOptions> = { '/api/dwg/edit': 'http://127.0.0.1:5198' };
  proxy['^/api/ai-quote$'] = 'http://127.0.0.1:5199';
  if (env.VITE_SUPABASE_URL && env.QUOTE_REQUEST_FORWARD_SECRET) {
    proxy['^/api/quote-request/(prepare|upload|finalize)$'] = {
      target: env.VITE_SUPABASE_URL,
      changeOrigin: true,
      headers: { 'x-quote-forward-secret': env.QUOTE_REQUEST_FORWARD_SECRET },
      rewrite: (url) => url.replace('/api/', '/functions/v1/'),
    };
  }
  return {
    server: { proxy },
    worker: { format: 'es' },
    plugins: [react(), guardAiQuoteDevProxy(), dropDuplicateLibredwgWasm()],
    // PGlite 隔离数据库用例在并行负载下可能超过 5s 默认超时；统一提高超时而不跳过断言。
    test: {
      testTimeout: 30000,
      hookTimeout: 60000,
    },
    optimizeDeps: {
      include: [
        '@xyflow/react',
        'lucide-react',
        'react',
        'react-dom',
        'react/jsx-runtime',
        'zustand',
      ],
    },
    resolve: {
      alias: {
        '@': path.resolve(__dirname, './src'),
      },
      dedupe: ['react', 'react-dom'],
    },
  };
});
