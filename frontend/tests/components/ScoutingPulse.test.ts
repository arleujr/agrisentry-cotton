import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import ScoutingPulse from '@/components/dashboard/ScoutingPulse.vue';
import type {
  ScoutingObservationResponse,
  ScoutingSessionResponse,
} from '@/types/domain';

const sessions: ScoutingSessionResponse[] = [
  {
    id: 'session-1',
    crop_cycle_id: 'cycle-1',
    status: 'COMPLETED',
    started_at: '2026-07-03T10:00:00Z',
    completed_at: '2026-07-03T12:00:00Z',
    observation_count: 1,
    detected_count: 1,
  },
];

const observations: ScoutingObservationResponse[] = [
  {
    id: 'observation-1',
    scouting_session_id: 'session-1',
    biological_target_id: 'target-1',
    observation_state: 'DETECTED',
    observed_at: '2026-07-03T11:30:00Z',
    point_geojson: {
      type: 'Point',
      coordinates: [-44.995, -14.995],
    },
    evidence_metadata: {},
    measurements: [],
  },
];

describe('ScoutingPulse', () => {
  it('shows recent observations and opens the related session', async () => {
    const wrapper = mount(ScoutingPulse, {
      props: {
        sessions,
        observations,
        targetNames: { 'target-1': 'Caruru-palmeri' },
      },
    });

    expect(wrapper.text()).toContain('Caruru-palmeri');
    expect(wrapper.text()).toContain('Detectado');

    await wrapper.get('.pulse-item').trigger('click');
    expect(wrapper.emitted('open')).toEqual([['session-1']]);
  });

  it('renders an empty state without located observations', () => {
    const wrapper = mount(ScoutingPulse, {
      props: { sessions, observations: [] },
    });

    expect(wrapper.text()).toContain('Nenhuma observação localizada');
  });
});
