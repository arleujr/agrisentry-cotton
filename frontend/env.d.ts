/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_API_BASE_URL?: string;
  readonly VITE_USE_MOCK_API?: string;
  readonly VITE_AUTO_GUEST_LOGIN?: string;
  readonly VITE_USE_TRUSTED_HEADERS?: string;
  readonly VITE_TRUSTED_ORGANIZATION_ID?: string;
  readonly VITE_TRUSTED_USER_ID?: string;
  readonly VITE_REQUEST_TIMEOUT_MS?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
