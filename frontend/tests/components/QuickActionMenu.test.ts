import { flushPromises, mount } from '@vue/test-utils';
import { createMemoryHistory, createRouter } from 'vue-router';
import { describe, expect, it } from 'vitest';

import QuickActionMenu from '@/components/layout/QuickActionMenu.vue';

function makeRouter() {
  return createRouter({
    history: createMemoryHistory(),
    routes: [
      { path: '/', component: { template: '<div />' } },
      { path: '/app/fields/new', component: { template: '<div>Novo talhão</div>' } },
      { path: '/app/crop-cycles/new', component: { template: '<div>Novo ciclo</div>' } },
      { path: '/app/scouting/new', component: { template: '<div>Novo scouting</div>' } },
      { path: '/app/auditor', component: { template: '<div>Auditor</div>' } },
    ],
  });
}

describe('QuickActionMenu', () => {
  it('shows the operational quick actions', async () => {
    const router = makeRouter();
    await router.push('/');
    await router.isReady();

    const wrapper = mount(QuickActionMenu, {
      global: { plugins: [router] },
    });

    await wrapper.get('button[aria-haspopup="menu"]').trigger('click');

    expect(wrapper.text()).toContain('Novo talhão');
    expect(wrapper.text()).toContain('Novo ciclo agrícola');
    expect(wrapper.text()).toContain('Registrar scouting');
    expect(wrapper.text()).toContain('Auditor técnico');
  });

  it('navigates and closes after choosing an action', async () => {
    const router = makeRouter();
    await router.push('/');
    await router.isReady();

    const wrapper = mount(QuickActionMenu, {
      global: { plugins: [router] },
    });

    await wrapper.get('button[aria-haspopup="menu"]').trigger('click');
    const action = wrapper
      .findAll('[role="menuitem"]')
      .find((item) => item.text().includes('Registrar scouting'));

    expect(action).toBeDefined();
    await action!.trigger('click');
    await flushPromises();

    expect(router.currentRoute.value.path).toBe('/app/scouting/new');
    expect(wrapper.find('[role="menu"]').exists()).toBe(false);
  });
});
