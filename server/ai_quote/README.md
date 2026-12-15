# AI 拆图报价服务（Gemini / GPT 手动选择）

该服务为 `/ai-quote` 管理员/工程师 Tab 提供无状态的图纸分析接口。每次只处理一个产品；接受 PDF / JPG / PNG（最多 5 份，合计最多 20 MiB、6 页），可附加不超过 2000 字的文字说明。PDF 在服务器按最高 180 DPI、长边最多 3200 像素渲染，经配置的中转站交给本次选定的模型分析；输入同时包含补充说明、数量和工程审核规则。

服务目前从数据库获取调用人的角色及 `pricing_settings`。AI 材料估价**未做数据库检索或联网核价**，均标 C 级类比估价；金额是内部参考、不可对外，且疑点、缺价、超 5 米、未知长度都隐藏对外售价与订单总价。无原始图纸时不接受纯文字请求。图纸、说明、模型输出、Excel 和历史任务**不会写入数据库或磁盘持久化**；处理临时文件在响应结束时清理。请只上传获准提交给第三方模型的资料。本地临时文件清理不代表中转站和上游不留存数据。

## 渠道和请求约定

`POST /api/ai-quote` 使用登录用户的 Bearer 令牌和 multipart 表单。在 `drawings`、`quantity`、`notes`、`mode` 之外，必须提交唯一的 `modelKey`，并可附带可选字段 `reasoningEffort`（支持 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`，缺省为 `high`）。`gemini` 使用与 Claude Code 相同的 Anthropic Messages 图文协议（通过 `thinking.type="adaptive"` 与 `output_config.effort` 传递推理强度），`gpt` 使用 Codex 对应的 Responses 协议（通过 `reasoning.effort` 传递推理强度）。两者都走一次非流式请求，共用本地 `Drawing` 校验与报价逻辑。页面和工作簿标注请求的模型 ID 与推理强度，无法由此推断中转站内部最终使用的上游模型。

服务不会自动读取或切换 CC Switch。配置时核对供应商实际请求地址和模型映射，列表中的官网、余额与分组名称不足以确定这些参数。Messages 的地址通常以 `/v1/messages` 结尾，Responses 通常以 `/v1/responses` 结尾。填写经确认的完整 HTTPS 地址，服务不再拼接路径。Gemini 通过 `ANTHROPIC_AUTH_TOKEN` 方式接入的渠道选择 `bearer`，需要 `x-api-key` 请求头的渠道选择 `x-api-key`。

仅检查所选渠道。缺少配置时返回 503，任务忙时返回 429。服务不会切换至另一渠道、回退直连或自动重试。超时或关闭页面仍可能计费，手动重提前应核对用量记录。只校验数据格式无法保证图纸识别准确，结果需人工复核。

## 云服务器配置

1. 在已部署的 HTTPS 站点同源反向代理 `/api/ai-quote` 到 `127.0.0.1:5199`。仅开放 HTTPS 给浏览器；不要将 Flask/Waitress 端口对公网监听。
2. 在服务器克隆与线上前端相同的应用提交，并从项目根目录使用独立虚拟环境安装：

   ```bash
   python3 -m venv /opt/wire-harness-designer/venv
   /opt/wire-harness-designer/venv/bin/pip install -r /opt/wire-harness-designer/server/ai_quote/requirements.txt
   ```

3. 以专用、无登录 shell 的 Linux 服务用户运行：

   ```bash
   cd /opt/wire-harness-designer
   exec /opt/wire-harness-designer/venv/bin/python -m waitress --host=127.0.0.1 --port=5199 --threads=4 server.ai_quote.app:app
   ```

   建议使用 systemd 托管，配 `Restart=on-failure`、`NoNewPrivileges=true`、`PrivateTmp=true`、`ProtectSystem=strict`、`MemoryMax` 和 `TimeoutStopSec`。每个服务进程一次仅处理一个拆图任务。需要 Python 3.11+ 和仓库内 `.agents/skills/harness-bom-quote` 完整目录。若云服务器与前端不在同一主机，代理应通过受保护的内网连接到服务，不能直接照搬下面的回环地址。

4. systemd `EnvironmentFile` 保留在仓库之外（`root:root`、`chmod 600`），只定义：

   ```dotenv
   AI_QUOTE_GEMINI_ENDPOINT=https://relay.example.invalid/v1/messages
   AI_QUOTE_GEMINI_MODEL=该分组支持的Gemini模型ID
   AI_QUOTE_GEMINI_API_KEY=Gemini渠道业务密钥
   AI_QUOTE_GEMINI_AUTH=bearer
   AI_QUOTE_GPT_ENDPOINT=https://relay.example.invalid/v1/responses
   AI_QUOTE_GPT_MODEL=该分组支持的GPT模型ID
   AI_QUOTE_GPT_API_KEY=GPT渠道业务密钥
   SUPABASE_URL=https://项目.supabase.co
   SUPABASE_PUBLISHABLE_KEY=Supabase publishable key
   ```

   示例地址不可用，请替换为已确认的服务地址。旧版 `OPENAI_API_KEY` 和 `AI_QUOTE_MODEL` 不再用于报价。严禁将凭据写入仓库、Vite 环境变量、systemd unit 文本、客户端代码或日志。运行身份**不能**读取 Supabase `service_role` / secret key，也不能更改 RLS。

5. Nginx 代理示例（位于现有 HTTPS `server` 中）：

   ```nginx
   location = /api/ai-quote {
       client_max_body_size 21m;
       proxy_connect_timeout 5s;
       proxy_send_timeout 360s;
       proxy_read_timeout 360s;
       proxy_pass http://127.0.0.1:5199;
       proxy_set_header Host $host;
       proxy_set_header X-Forwarded-Proto $scheme;
   }
   ```

   上线前做 `nginx -t`，重载后用登录后的工程师/管理员页面验证。不增设跨域规则或公网 API 端口。前端开发模式已经由 `vite.config.ts` 将此路径代理到 `localhost:5199`。

## 首轮模型验证

先取得获准外发的历史线束图纸和人工确认版 BOM、工艺与实际询价记录，建立固定的脱敏对照集。统计物料及用量、关键规格、工序、图文冲突和工程疑点的识别准确率，以及耗时和费用。记录模型 ID、日期、页码和人工修订。运行 `python -B -m unittest server.ai_quote.test_quote` 使用模拟 API 响应验证权限、流程和 Excel，不能替代模型实测。

按[第一阶段验收表](../../docs/ai-quote-shuaiapi-phase-1.md)在取得外发与计费授权后，分别使用两条渠道处理相同的单页和多页样本。核对模型标记、图片页数、工价与报价拦截，确认失败时没有额外请求。不要把样本图、凭据或原始模型响应提交到仓库。
