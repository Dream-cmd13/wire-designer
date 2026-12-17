import type { AppRole } from './permissions';

export type AppRouteId =
  | 'designer-projects'
  | 'auto-quote'
  | 'ai-quote'
  | 'ai-bom'
  | 'request-quote'
  | 'quote-requests'
  | 'designer-design'
  | 'designer-product-image'
  | 'drawing-workbench'
  | 'dwg-viewer'
  | 'model-viewer'
  | 'materials'
  | 'selection';

export interface AppRoute {
  id: AppRouteId;
  path: string;
  title: string;
  section: 'projects' | 'auto-quote' | 'ai-quote' | 'ai-bom' | 'quote-requests' | 'designer' | 'drawing' | 'materials' | 'selection';
}

export const appRoutes: Record<AppRouteId, AppRoute> = {
  'designer-projects': {
    id: 'designer-projects',
    path: '/designer',
    title: '项目管理',
    section: 'projects',
  },
  'auto-quote': {
    id: 'auto-quote',
    path: '/auto-quote',
    title: '自动报价',
    section: 'auto-quote',
  },
  'ai-quote': { id: 'ai-quote', path: '/ai-quote', title: 'AI 拆图报价', section: 'ai-quote' },
  'ai-bom': { id: 'ai-bom', path: '/ai-bom', title: 'AI 纯 BOM', section: 'ai-bom' },
  'request-quote': { id: 'request-quote', path: '/request-quote', title: '提交询价', section: 'quote-requests' },
  'quote-requests': { id: 'quote-requests', path: '/quote-requests', title: '询价管理', section: 'quote-requests' },
  'designer-design': {
    id: 'designer-design',
    path: '/designer/design',
    title: '设计图',
    section: 'designer',
  },
  'designer-product-image': {
    id: 'designer-product-image',
    path: '/designer/product-image',
    title: '成品图',
    section: 'designer',
  },
  'drawing-workbench': {
    id: 'drawing-workbench',
    path: '/drawing-workbench',
    title: '制作图纸',
    section: 'drawing',
  },
  'dwg-viewer': {
    id: 'dwg-viewer',
    path: '/dwg-viewer',
    title: 'DWG 图纸',
    section: 'drawing',
  },
  'model-viewer': { id: 'model-viewer', path: '/model-viewer', title: '3D 模型', section: 'drawing' },
  materials: {
    id: 'materials',
    path: '/materials',
    title: '物料库',
    section: 'materials',
  },
  selection: { id: 'selection', path: '/selection', title: '选型', section: 'selection' },
};

export const defaultRoute = appRoutes['designer-projects'];

/**
 * 制作图纸和提交询价允许匿名访问。
 * DWG 查看页的图纸存于私有桶，需要登录后通过签名 URL 访问。
 */
export function requiresAuth(route: AppRoute): boolean {
  return route.id !== 'drawing-workbench' && route.id !== 'request-quote';
}

/**
 * 匿名用户登录成功后是否保留当前路由，以恢复项目或独立工具的直达链接。
 */
export function shouldKeepRouteAfterLogin(route: AppRoute): boolean {
  return route.section === 'designer'
    || route.id === 'materials'
    || route.id === 'selection'
    || route.id === 'drawing-workbench'
    || route.id === 'dwg-viewer'
    || route.id === 'model-viewer'
    || route.id === 'auto-quote'
    || route.id === 'ai-quote'
    || route.id === 'ai-bom'
    || route.id === 'request-quote'
    || route.id === 'quote-requests';
}

export function resolveRoleRoute(route: AppRoute, role: AppRole | undefined): AppRoute {
  if (role === 'sales' && route.id !== 'auto-quote' && route.section !== 'quote-requests') {
    return appRoutes['auto-quote'];
  }
  return route;
}

export const projectIdQueryKey = 'projectId';

const routeBaseUrl = 'http://wire-harness-designer.local';

function toUrl(path: string): URL {
  return new URL(path, routeBaseUrl);
}

const routeByPath = new Map(
  Object.values(appRoutes).flatMap((route) => {
    let aliases: string[];
    if (route.id === 'materials') {
      aliases = [route.path, '/library/connectors', '/library/harnesses', '/library'];
    } else {
      aliases = [route.path];
    }
    return aliases.map((path) => [path, route] as const);
  }),
);

export function getRouteByPath(pathname: string): AppRoute {
  return routeByPath.get(toUrl(pathname).pathname) ?? defaultRoute;
}

export function getProjectIdFromSearch(search: string): string | null {
  const projectId = new URLSearchParams(search).get(projectIdQueryKey)?.trim();
  return projectId || null;
}

/** DWG 查看页用 `?file=<文件名>` 直达内置图纸。 */
export const dwgFileQueryKey = 'file';

export function getDwgFileFromSearch(search: string): string | null {
  const file = new URLSearchParams(search).get(dwgFileQueryKey)?.trim();
  return file || null;
}

export function buildDwgViewerRoutePath(path: string, file: string | null = null): string {
  const url = toUrl(path);
  if (file) {
    url.searchParams.set(dwgFileQueryKey, file);
  } else {
    url.searchParams.delete(dwgFileQueryKey);
  }

  return `${url.pathname}${url.search}${url.hash}`;
}

/**
 * 计算路由的规范 URL，只保留当前路由支持的直达参数。
 */
export function buildRoutePath(route: AppRoute, projectId: string | null, search: string): string {
  if (route.id === 'model-viewer') return buildModelViewerRoutePath(route.path, getModelIdFromSearch(search));
  if (route.id === 'dwg-viewer') {
    return buildDwgViewerRoutePath(route.path, getDwgFileFromSearch(search));
  }
  return buildProjectRoutePath(route.path, route.section === 'designer' ? projectId : null);
}

export function getModelIdFromSearch(search: string): string | null {
  const id = new URLSearchParams(search).get('modelId')?.trim();
  return id && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id) ? id : null;
}
export function buildModelViewerRoutePath(path: string, modelId: string | null = null): string {
  const url = toUrl(path);
  url.search = '';
  if (modelId) url.searchParams.set('modelId', modelId);
  return `${url.pathname}${url.search}${url.hash}`;
}

export function buildProjectRoutePath(path: string, projectId: string | null = null): string {
  const url = toUrl(path);
  if (projectId) {
    url.searchParams.set(projectIdQueryKey, projectId);
  } else {
    url.searchParams.delete(projectIdQueryKey);
  }

  return `${url.pathname}${url.search}${url.hash}`;
}
