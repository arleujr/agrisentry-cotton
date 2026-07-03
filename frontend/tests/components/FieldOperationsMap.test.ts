import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import FieldOperationsMap from '@/components/dashboard/FieldOperationsMap.vue';
import type { FieldResponse } from '@/types/domain';

const fields: FieldResponse[] = [
  {
    id: 'field-1',
    name: 'Talhão Horizonte',
    external_code: 'TH-01',
    jurisdiction_code: 'BR',
    timezone: 'America/Sao_Paulo',
    registration_status: 'ACTIVE',
    calculated_area_ha: 52.1,
    boundary_geojson: {
      type: 'Polygon',
      coordinates: [[[-45, -15], [-44.99, -15], [-44.99, -14.99], [-45, -15]]],
    },
    current_season_code: '2026/27',
    current_cycle_status: 'ACTIVE',
  },
  {
    id: 'field-2',
    name: 'Talhão Veredas',
    external_code: 'TV-02',
    jurisdiction_code: 'BR',
    timezone: 'America/Sao_Paulo',
    registration_status: 'ACTIVE',
    calculated_area_ha: 34.4,
    boundary_geojson: {
      type: 'Polygon',
      coordinates: [[[-45.02, -15.01], [-45.01, -15.01], [-45.01, -15], [-45.02, -15.01]]],
    },
    current_season_code: '2026/27',
    current_cycle_status: 'PLANNED',
  },
];

describe('FieldOperationsMap', () => {
  it('renders mapped fields and the selected field summary', () => {
    const wrapper = mount(FieldOperationsMap, {
      props: {
        fields,
        selectedFieldId: 'field-1',
        detectedCount: 3,
      },
    });

    expect(wrapper.text()).toContain('2 talhões mapeados');
    expect(wrapper.text()).toContain('3 detecções recentes');
    expect(wrapper.text()).toContain('Talhão Horizonte');
    expect(wrapper.text()).toContain('52,1 ha');
    expect(wrapper.find('[data-field-id="field-1"]').classes()).toContain('selected');
  });

  it('emits selection and open events', async () => {
    const wrapper = mount(FieldOperationsMap, {
      props: {
        fields,
        selectedFieldId: 'field-1',
      },
    });

    await wrapper.get('[data-field-id="field-2"]').trigger('click');
    expect(wrapper.emitted('select')).toEqual([['field-2']]);

    await wrapper.setProps({ selectedFieldId: 'field-2' });
    await wrapper.get('button[aria-label="Abrir painel do talhão"]').trigger('click');
    expect(wrapper.emitted('open')).toEqual([['field-2']]);
  });

  it('supports keyboard selection', async () => {
    const wrapper = mount(FieldOperationsMap, {
      props: { fields, selectedFieldId: 'field-1' },
    });

    await wrapper.get('[data-field-id="field-2"]').trigger('keydown', { key: 'Enter' });
    expect(wrapper.emitted('select')).toEqual([['field-2']]);
  });
});
