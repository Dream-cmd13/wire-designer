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
  render(
    <AdminShell
      route={appRoutes['request-quote']}
      currentUser={role && { role, id: 'u', name: '测试', email: 'test@example.com', createdAt: 1 }}
      saveBlocked={false}
      canUndo={false}
      canRedo={false}
      onNavigate={vi.fn()}
      onUndo={vi.fn()}
      onRedo={vi.fn()}
      onOpenAuth={vi.fn()}
      onCloseProject={vi.fn()}
    >
      <div />
    </AdminShell>,
  );
  expect(Boolean(screen.queryByTitle('选型'))).toBe(allowed);
});

it('renders native website and shop selector UIs from real snapshots', async () => {
  render(<ConnectorPreview />);

  // 官网选型默认展示 PCB板级互连 与首批匹配料号
  expect(await screen.findByText('13,318 个料号', undefined, { timeout: 10000 })).toBeTruthy();
  expect(screen.getByRole('button', { name: /PCB板级互连/ })).toBeTruthy();
  expect(screen.getByRole('heading', { name: 'A1502HM-105S0' })).toBeTruthy();
  expect(screen.getByText('官网参考面价')).toBeTruthy();
  expect(screen.getByRole('region', { name: '产品图片' })).toBeTruthy();
  expect(screen.getByRole('region', { name: '产品图纸' })).toBeTruthy();
  expect(screen.getByRole('region', { name: '选型参数' })).toBeTruthy();

  // 点击其他料号可切换详情面板
  fireEvent.click(screen.getByRole('button', { name: /A1502HM-102S0/ }));
  expect(screen.getByRole('heading', { name: 'A1502HM-102S0' })).toBeTruthy();

  // 搜索与重置条件正常联动
  const searchInput = screen.getByLabelText('搜索料号或分类');
  fireEvent.change(searchInput, { target: { value: 'A1502HM-103S0' } });
  expect(await screen.findByText('1 个料号')).toBeTruthy();
  expect(screen.getByRole('heading', { name: 'A1502HM-103S0' })).toBeTruthy();
  fireEvent.click(screen.getByRole('button', { name: '重置条件' }));
  expect(await screen.findByText('13,318 个料号')).toBeTruthy();

  // 切换至商城选型并验证双价格展示与价格模式切换
  fireEvent.click(screen.getByRole('button', { name: '商城选型' }));
  expect(await screen.findByText('18,724 个料号', undefined, { timeout: 10000 })).toBeTruthy();
  const categoryNav = screen.getByRole('navigation', { name: '商城二级分类' });
  expect(categoryNav.textContent).toContain('全部分类');
  expect(categoryNav.textContent).toContain('线对板连接器');
  expect(screen.getByRole('heading', { name: 'A1002W9-1022DS1' })).toBeTruthy();
  expect(screen.getAllByText('商品面价').length).toBeGreaterThan(0);
  expect(screen.getAllByText('最低售价（内部）').length).toBeGreaterThan(0);

  fireEvent.click(screen.getByRole('button', { name: '最低售价（内部）' }));
  expect(screen.getByRole('button', { name: '最低售价（内部）' }).getAttribute('aria-pressed')).toBe('true');

  // 切回官网选型可立即从缓存恢复
  fireEvent.click(screen.getByRole('button', { name: '官网选型' }));
  expect(screen.getByText('13,318 个料号')).toBeTruthy();
}, 20000);
