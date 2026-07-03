import { appConfig } from '@/config';

export interface SessionHeaders {
  accessToken?: string | null;
  organizationId?: string | null;
  userId?: string | null;
}

export class ApiError extends Error {
  readonly status: number;
  readonly details: unknown;

  constructor(message: string, status: number, details?: unknown) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.details = details;
  }
}

let sessionProvider: () => SessionHeaders = () => ({});

export function setSessionProvider(provider: () => SessionHeaders): void {
  sessionProvider = provider;
}

function buildHeaders(init?: RequestInit): Headers {
  const session = sessionProvider();
  const headers = new Headers(init?.headers);
  headers.set('Accept', 'application/json');
  if (init?.body && !headers.has('Content-Type')) headers.set('Content-Type', 'application/json');
  if (session.accessToken) headers.set('Authorization', `Bearer ${session.accessToken}`);
  if (appConfig.useTrustedHeaders || !session.accessToken) {
    headers.set('X-Organization-ID', session.organizationId ?? appConfig.trustedOrganizationId);
    headers.set('X-User-ID', session.userId ?? appConfig.trustedUserId);
  }
  if (!headers.has('X-Request-ID')) headers.set('X-Request-ID', crypto.randomUUID());
  if (!headers.has('X-Correlation-ID')) headers.set('X-Correlation-ID', crypto.randomUUID());
  return headers;
}

export async function apiRequest<T>(path: string, init: RequestInit = {}): Promise<T> {
  const controller = new AbortController();
  const timeout = window.setTimeout(() => controller.abort(), appConfig.requestTimeoutMs);
  try {
    const response = await fetch(`${appConfig.apiBaseUrl}${path}`, {
      ...init,
      headers: buildHeaders(init),
      signal: controller.signal,
    });
    const contentType = response.headers.get('content-type') ?? '';
    const payload = contentType.includes('application/json') ? await response.json() : await response.text();
    if (!response.ok) {
      const message =
        typeof payload === 'object' && payload && 'error' in payload
          ? String((payload as { error?: { message?: string } }).error?.message ?? response.statusText)
          : typeof payload === 'string'
            ? payload
            : response.statusText;
      throw new ApiError(message || 'Falha na comunicação com a API.', response.status, payload);
    }
    return payload as T;
  } catch (error) {
    if (error instanceof ApiError) throw error;
    if (error instanceof DOMException && error.name === 'AbortError') {
      throw new ApiError('A solicitação excedeu o tempo limite.', 408);
    }
    throw new ApiError(error instanceof Error ? error.message : 'Falha de rede.', 0, error);
  } finally {
    window.clearTimeout(timeout);
  }
}

export function queryString(params: Record<string, string | number | boolean | null | undefined>): string {
  const query = new URLSearchParams();
  Object.entries(params).forEach(([key, value]) => {
    if (value !== undefined && value !== null && value !== '') query.set(key, String(value));
  });
  const encoded = query.toString();
  return encoded ? `?${encoded}` : '';
}
