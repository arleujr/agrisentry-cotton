import { describe, expect, it } from 'vitest';

import { queryString } from '@/services/api/client';

describe('API client helpers', () => {
  it('builds a query string and omits empty values', () => {
    expect(
      queryString({
        crop_id: 'crop-1',
        category: 'WEED',
        q: '',
        offset: 0,
        active: true,
        ignored: null,
      }),
    ).toBe(
      '?crop_id=crop-1&category=WEED&offset=0&active=true',
    );
  });

  it('returns an empty suffix when no query value exists', () => {
    expect(
      queryString({
        q: '',
        crop_id: undefined,
      }),
    ).toBe('');
  });
});
