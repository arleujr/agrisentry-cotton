import { describe, expect, it } from 'vitest';

import {
  compactNumber,
  formatArea,
  formatDate,
  titleCase,
} from '@/utils/format';

describe('format utilities', () => {
  it('formats hectares using the Brazilian locale', () => {
    expect(formatArea(125.45)).toContain('125,45');
    expect(formatArea(125.45)).toContain('ha');
  });

  it('handles an absent area', () => {
    expect(formatArea(null)).toBe('Área não informada');
  });

  it('turns enum-like values into labels', () => {
    expect(titleCase('ELIGIBLE_WITH_CONDITIONS')).toBe(
      'Eligible With Conditions',
    );
  });

  it('keeps an invalid date visible instead of hiding it', () => {
    expect(formatDate('not-a-date')).toBe('not-a-date');
  });

  it('formats compact numbers', () => {
    expect(compactNumber(1500)).toMatch(/1,5|1\.5/);
  });
});
