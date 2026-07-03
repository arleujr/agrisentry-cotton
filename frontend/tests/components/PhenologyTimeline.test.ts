import { mount } from '@vue/test-utils';
import { createMemoryHistory, createRouter } from 'vue-router';
import { describe, expect, it } from 'vitest';

import PhenologyTimeline from '@/components/phenology/PhenologyTimeline.vue';
import type { StageGuideStage } from '@/types/domain';

const stages: StageGuideStage[] = [
  {
    crop_stage_id: 'stage-v',
    stage_code: 'V',
    display_order: 1,
    names_i18n: { 'pt-BR': 'Vegetativo' },
    descriptions_i18n: { 'pt-BR': 'Desenvolvimento vegetativo.' },
    dae_start: 0,
    dae_end: 25,
    targets: [],
  },
  {
    crop_stage_id: 'stage-b',
    stage_code: 'B',
    display_order: 2,
    names_i18n: { 'pt-BR': 'Botão floral' },
    descriptions_i18n: { 'pt-BR': 'Formação de botões.' },
    dae_start: 26,
    dae_end: 55,
    targets: [],
  },
];

function makeRouter() {
  return createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: '/',
        component: { template: '<div />' },
      },
      {
        path: '/app/education/stages',
        component: { template: '<div>Guia</div>' },
      },
    ],
  });
}

describe('PhenologyTimeline', () => {
  it('marks the stage matching the current DAE', async () => {
    const router = makeRouter();
    await router.push('/');
    await router.isReady();

    const wrapper = mount(PhenologyTimeline, {
      props: {
        stages,
        currentDae: 32,
      },
      global: {
        plugins: [router],
      },
    });

    const tabs = wrapper.findAll('[role="tab"]');
    expect(tabs).toHaveLength(2);
    expect(tabs[1]!.classes()).toContain('current');
  });

  it('allows the user to change the selected stage', async () => {
    const router = makeRouter();
    await router.push('/');
    await router.isReady();

    const wrapper = mount(PhenologyTimeline, {
      props: { stages, currentDae: 10 },
      global: { plugins: [router] },
    });

    await wrapper.findAll('[role="tab"]')[1]!.trigger('click');
    expect(wrapper.text()).toContain('Botão floral');
  });
});
