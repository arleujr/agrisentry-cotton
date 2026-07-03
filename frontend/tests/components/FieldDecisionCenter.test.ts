import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import FieldDecisionCenter from '@/components/dashboard/FieldDecisionCenter.vue';

describe('FieldDecisionCenter', () => {
  it('recommends scouting when the context exists without observations', async () => {
    const wrapper = mount(FieldDecisionCenter, {
      props: {
        contextReady: true,
        seasonCode: '2026/27-DEMO',
        dae: 30,
        stageName: 'Vegetativo V4',
        observationCount: 0,
        detectedCount: 0,
        hasTechnologyStack: true,
      },
    });

    expect(wrapper.text()).toContain('Vegetativo V4');
    expect(wrapper.text()).toContain('Registre evidências de campo');

    const action = wrapper.findAll('button').find((button) => button.text().includes('Novo scouting'));
    expect(action).toBeTruthy();
    await action!.trigger('click');
    expect(wrapper.emitted('navigate')).toContainEqual(['scouting']);
  });

  it('recommends the Auditor when detections are present', async () => {
    const wrapper = mount(FieldDecisionCenter, {
      props: {
        contextReady: true,
        seasonCode: '2026/27-DEMO',
        dae: 30,
        observationCount: 4,
        detectedCount: 2,
        hasTechnologyStack: true,
      },
    });

    expect(wrapper.text()).toContain('Avalie as detecções recentes');
    expect(wrapper.text()).toContain('2 detecções');

    const action = wrapper.findAll('button').find((button) => button.text().includes('Abrir Auditor'));
    expect(action).toBeTruthy();
    await action!.trigger('click');
    expect(wrapper.emitted('navigate')).toContainEqual(['auditor']);
  });
});
