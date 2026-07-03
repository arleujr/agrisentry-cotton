import type { I18nText } from '@/types/domain';

export function localizedText(
  value: I18nText | null | undefined,
  locale = 'pt-BR',
  fallback = '—',
): string {
  if (!value) return fallback;
  return value[locale] ?? value['pt-BR'] ?? value.en ?? Object.values(value)[0] ?? fallback;
}
