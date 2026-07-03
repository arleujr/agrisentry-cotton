import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';

import StatusBadge from '@/components/common/StatusBadge.vue';

describe('StatusBadge', () => {
  it('uses the success tone for eligible decisions', () => {
    const wrapper = mount(StatusBadge, {
      props: { status: 'ELIGIBLE' },
    });

    expect(wrapper.classes()).toContain('badge-success');
    expect(wrapper.text()).toContain('ELIGIBLE');
  });

  it('uses the danger tone for blocked decisions', () => {
    const wrapper = mount(StatusBadge, {
      props: { status: 'BLOCKED', label: 'Bloqueado' },
    });

    expect(wrapper.classes()).toContain('badge-danger');
    expect(wrapper.text()).toBe('Bloqueado');
  });

  it('uses the warning tone while an assessment is queued', () => {
    const wrapper = mount(StatusBadge, {
      props: { status: 'QUEUED' },
    });

    expect(wrapper.classes()).toContain('badge-warning');
  });
});
