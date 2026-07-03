import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import FieldOperationsMap from '@/components/dashboard/FieldOperationsMap.vue';
import type { FieldResponse, ScoutingObservationResponse } from '@/types/domain';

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

const observations: ScoutingObservationResponse[] = [
  {
    id: 'observation-1',
    scouting_session_id: 'session-1',
    biological_target_id: 'target-1',
    observation_state: 'DETECTED',
    observed_at: '2026-07-03T12:00:00Z',
    point_geojson: {
      type: 'Point',
      coordinates: [-44.995, -14.995],
    },
    evidence_metadata: {},
    measurements: [],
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

  it('renders and toggles georeferenced scouting observations', async () => {
    const wrapper = mount(FieldOperationsMap, {
      props: {
        fields,
        observations,
        targetNames: { 'target-1': 'Caruru-palmeri' },
        selectedFieldId: 'field-1',
      },
    });

    const marker = wrapper.get('[data-observation-id="observation-1"]');
    expect(marker.attributes('aria-label')).toContain('Caruru-palmeri');
    expect(marker.classes()).toContain('marker-detected');

    await wrapper.get('[data-layer="scouting"]').trigger('click');
    expect(wrapper.find('[data-observation-id="observation-1"]').exists()).toBe(false);
  });
});
