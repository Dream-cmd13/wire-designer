// @vitest-environment jsdom
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, expect, it, vi } from 'vitest';
import { AdminShell } from '@/components/layout/AdminShell';
import { appRoutes, getRouteByPath, requiresAuth, resolveRoleRoute, shouldKeepRouteAfterLogin } from '@/lib/appRoute';
import ConnectorPreview from './ConnectorPreview';

afterEach(cleanup);

it.each([null, 'sales', 'engineer', 'admin'] as const)('selection navigation and route access for %s', role => {
  const route = getRouteByPath('/selection');
  expect(route).toBe(appRoutes.selection);
  expect(requiresAuth(route)).toBe(true);
  expect(shouldKeepRouteAfterLogin(route)).toBe(true);
  const allowed = role === 'admin' || role === 'engineer';
  if (role) expect(resolveRoleRoute(route, role) === route).toBe(allowed);
  render(<AdminShell route={appRoutes['request-quote']} currentUser={role && {role, id:'u', name:'测试', email:'test@example.com', createdAt:1}}
    saveBlocked={false} canUndo={false} canRedo={false} onNavigate={vi.fn()} onUndo={vi.fn()} onRedo={vi.fn()} onOpenAuth={vi.fn()} onCloseProject={vi.fn()}><div /></AdminShell>);
  expect(Boolean(screen.queryByTitle('选型'))).toBe(allowed);
});

it('loads the real website and shop snapshots without a directory picker', async () => {
  render(<ConnectorPreview />);
  expect((await screen.findByTitle('官网选型')).getAttribute('srcdoc')).toContain('接插件选型 · 物料库');
  fireEvent.click(screen.getByRole('button', {name:'商城选型'}));
  expect((await screen.findByTitle('商城选型')).getAttribute('srcdoc')).toContain('商城接插件选型 · 物料库');
  expect(screen.queryByTitle('官网选型')).toBeNull();
});
