export const appConfig = {
  apiBaseUrl: (import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:8000').replace(/\/$/, ''),
  useMockApi: (import.meta.env.VITE_USE_MOCK_API ?? 'true').toLowerCase() === 'true',
  autoGuestLogin: (import.meta.env.VITE_AUTO_GUEST_LOGIN ?? 'true').toLowerCase() === 'true',
  useTrustedHeaders: (import.meta.env.VITE_USE_TRUSTED_HEADERS ?? 'false').toLowerCase() === 'true',
  trustedOrganizationId:
    import.meta.env.VITE_TRUSTED_ORGANIZATION_ID ?? 'b2222222-2222-4222-8222-222222222222',
  trustedUserId:
    import.meta.env.VITE_TRUSTED_USER_ID ?? 'a1111111-1111-4111-8111-111111111111',
  requestTimeoutMs: Number(import.meta.env.VITE_REQUEST_TIMEOUT_MS ?? 15000),
} as const;
