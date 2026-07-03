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


  it('provides product section metadata for the premium shell', () => {
    const dashboard = router.getRoutes().find((route) => route.name === 'dashboard');
    const auditor = router.getRoutes().find((route) => route.name === 'auditor');
    const library = router.getRoutes().find((route) => route.name === 'library');

    expect(dashboard?.meta).toMatchObject({
      title: 'Visão geral',
      section: 'Operação',
    });
    expect(auditor?.meta).toMatchObject({
      title: 'Auditor Técnico',
      section: 'Decisão',
    });
    expect(library?.meta).toMatchObject({
      title: 'Biblioteca técnica',
      section: 'Conhecimento',
    });
  });

  it('contains a not-found route', () => {
    expect(
      router.getRoutes().some((route) => route.name === 'not-found'),
    ).toBe(true);
  });
});
