import { computed, ref } from 'vue';
import { defineStore } from 'pinia';

import { appConfig } from '@/config';
import { api } from '@/services/api';
import { setSessionProvider } from '@/services/api/client';
import type { GuestSession } from '@/types/domain';

const STORAGE_KEY = 'agrisentry-auth-v5b';

interface StoredSession {
  accessToken: string;
  expiresAt: string;
  organizationId: string;
  userId: string;
  displayName: string;
}

function loadSession(): StoredSession | null {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    const session = JSON.parse(raw) as StoredSession;
    if (new Date(session.expiresAt).getTime() <= Date.now()) {
      localStorage.removeItem(STORAGE_KEY);
      return null;
    }
    return session;
  } catch {
    return null;
  }
}

export const useAuthStore = defineStore('auth', () => {
  const initial = loadSession();
  const accessToken = ref<string | null>(initial?.accessToken ?? null);
  const expiresAt = ref<string | null>(initial?.expiresAt ?? null);
  const organizationId = ref<string | null>(initial?.organizationId ?? null);
  const userId = ref<string | null>(initial?.userId ?? null);
  const displayName = ref(initial?.displayName ?? 'Visitante Demo');
  const isLoading = ref(false);
  const error = ref<string | null>(null);

  const isAuthenticated = computed(() => {
    if (appConfig.useTrustedHeaders) return true;
    if (!accessToken.value || !expiresAt.value) return false;
    return new Date(expiresAt.value).getTime() > Date.now();
  });

  const initials = computed(() =>
    displayName.value
      .split(' ')
      .filter(Boolean)
      .slice(0, 2)
      .map((part) => part.charAt(0).toUpperCase())
      .join(''),
  );

  function persist(): void {
    if (!accessToken.value || !expiresAt.value || !organizationId.value || !userId.value) return;
    const session: StoredSession = {
      accessToken: accessToken.value,
      expiresAt: expiresAt.value,
      organizationId: organizationId.value,
      userId: userId.value,
      displayName: displayName.value,
    };
    localStorage.setItem(STORAGE_KEY, JSON.stringify(session));
  }

  function applySession(session: GuestSession): void {
    accessToken.value = session.access_token;
    expiresAt.value = session.expires_at;
    organizationId.value = session.organization_id;
    userId.value = session.user_id;
    displayName.value = 'Visitante Demo';
    persist();
  }

  async function loginAsGuest(): Promise<void> {
    isLoading.value = true;
    error.value = null;
    try {
      applySession(await api.guestLogin());
    } catch (cause) {
      error.value = cause instanceof Error ? cause.message : 'Não foi possível iniciar o modo demonstração.';
      throw cause;
    } finally {
      isLoading.value = false;
    }
  }

  async function ensureSession(): Promise<void> {
    if (isAuthenticated.value) return;
    if (appConfig.useTrustedHeaders) {
      organizationId.value = appConfig.trustedOrganizationId;
      userId.value = appConfig.trustedUserId;
      return;
    }
    if (appConfig.autoGuestLogin) await loginAsGuest();
  }

  function logout(): void {
    accessToken.value = null;
    expiresAt.value = null;
    organizationId.value = null;
    userId.value = null;
    displayName.value = 'Visitante Demo';
    localStorage.removeItem(STORAGE_KEY);
  }

  setSessionProvider(() => ({
    accessToken: accessToken.value,
    organizationId: organizationId.value,
    userId: userId.value,
  }));

  return {
    accessToken,
    expiresAt,
    organizationId,
    userId,
    displayName,
    isLoading,
    error,
    isAuthenticated,
    initials,
    loginAsGuest,
    ensureSession,
    logout,
  };
});
