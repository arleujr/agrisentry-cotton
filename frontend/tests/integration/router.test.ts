import { describe, expect, it } from 'vitest';

import router from '@/router';

describe('application routes', () => {
  it('exposes the main operational and educational areas', () => {
    const names = new Set(
      router
        .getRoutes()
        .map((route) => route.name)
        .filter(Boolean),
    );

    for (const expected of [
      'dashboard',
      'fields',
      'field-new',
      'cycles',
      'scouting',
      'auditor',
      'stewardship',
      'stage-guide',
      'target-detail',
      'target-catalog',
    ]) {
      expect(names.has(expected)).toBe(true);
    }
  });

  it('contains a not-found route', () => {
    expect(
      router.getRoutes().some((route) => route.name === 'not-found'),
    ).toBe(true);
  });
});
