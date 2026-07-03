import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import FieldCycleTimeline from '@/components/fields/FieldCycleTimeline.vue';
import type { CropCycleResponse } from '@/types/domain';

const cycles: CropCycleResponse[] = [
  {
    id: 'cycle-harvested',
    field_id: 'field-1',
    crop_id: 'cotton',
    season_code: '2025/26',
    status: 'HARVESTED',
    planting_date: '2025-11-10',
    timezone: 'America/Sao_Paulo',
    cultivar_verification: 'VERIFIED',
    stack_verification: 'VERIFIED',
  },
  {
    id: 'cycle-active',
    field_id: 'field-1',
    crop_id: 'cotton',
    season_code: '2026/27',
    status: 'ACTIVE',
    planting_date: '2026-05-29',
    timezone: 'America/Sao_Paulo',
    cultivar_verification: 'VERIFIED',
    stack_verification: 'VERIFIED',
    dae: 30,
  },
];

describe('FieldCycleTimeline', () => {
  it('prioritizes the active cycle and highlights the selected one', () => {
    const wrapper = mount(FieldCycleTimeline, {
      props: { cycles, selectedCycleId: 'cycle-active' },
    });

    const items = wrapper.findAll('li');
    expect(items[0]?.text()).toContain('2026/27');
    expect(items[0]?.classes()).toContain('selected');
    expect(wrapper.text()).toContain('30 DAE');
  });

  it('emits the selected cycle id', async () => {
    const wrapper = mount(FieldCycleTimeline, { props: { cycles } });

    await wrapper.findAll('button')[0]?.trigger('click');

    expect(wrapper.emitted('open')?.[0]).toEqual(['cycle-active']);
  });
});
