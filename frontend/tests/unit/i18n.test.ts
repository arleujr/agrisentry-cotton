import { describe, expect, it } from 'vitest';

import { localizedText } from '@/utils/i18n';

describe('localizedText', () => {
  it('uses the requested locale first', () => {
    expect(
      localizedText(
        {
          'pt-BR': 'Botão floral',
          en: 'Square',
        },
        'en',
      ),
    ).toBe('Square');
  });

  it('falls back to Brazilian Portuguese', () => {
    expect(localizedText({ 'pt-BR': 'Talhão' }, 'fr')).toBe('Talhão');
  });

  it('returns the explicit fallback for missing content', () => {
    expect(localizedText(null, 'pt-BR', 'Sem conteúdo')).toBe(
      'Sem conteúdo',
    );
  });
});
