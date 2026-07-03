<script setup lang="ts">
import { Bell, Menu, Search } from '@lucide/vue';
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';

import { useAuthStore } from '@/stores/auth';
import { useUiStore } from '@/stores/ui';

import QuickActionMenu from './QuickActionMenu.vue';

const auth = useAuthStore();
const ui = useUiStore();
const route = useRoute();
const router = useRouter();
const search = ref('');
const searchInput = ref<HTMLInputElement | null>(null);

const pageTitle = computed(() =>
  typeof route.meta.title === 'string' ? route.meta.title : 'AgriSentry',
);

const pageSection = computed(() =>
  typeof route.meta.section === 'string' ? route.meta.section : 'Operação',
);

function submitSearch(): void {
  const query = search.value.trim();
  if (!query) return;
  void router.push({ path: '/app/catalog/targets', query: { q: query } });
}

function focusGlobalSearch(event: KeyboardEvent): void {
  if (event.key !== '/' || event.ctrlKey || event.metaKey || event.altKey) return;

  const target = event.target as HTMLElement | null;
  if (target?.matches('input, textarea, select, [contenteditable="true"]')) return;

  event.preventDefault();
  searchInput.value?.focus();
}

onMounted(() => window.addEventListener('keydown', focusGlobalSearch));
onBeforeUnmount(() => window.removeEventListener('keydown', focusGlobalSearch));
</script>

<template>
  <header class="topbar">
    <div class="topbar-left">
      <button
        class="menu-button"
        type="button"
        aria-label="Abrir menu"
        @click="ui.toggleSidebar"
      >
        <Menu :size="21" />
      </button>

      <div class="page-identity">
        <span>{{ pageSection }}</span>
        <strong>{{ pageTitle }}</strong>
      </div>
    </div>

    <form class="global-search" role="search" @submit.prevent="submitSearch">
      <Search :size="18" />
      <input
        ref="searchInput"
        v-model="search"
        type="search"
        aria-label="Buscar no AgriSentry"
        placeholder="Buscar alvo, talhão ou cultivar"
      />
      <kbd>/</kbd>
    </form>

    <div class="topbar-actions">
      <QuickActionMenu />

      <button
        class="notification-button"
        type="button"
        aria-label="Central de alertas"
        title="Central de alertas"
      >
        <Bell :size="19" />
        <span class="notification-dot" />
      </button>

      <div class="mobile-user" :title="auth.displayName">
        <span>{{ auth.initials }}</span>
      </div>
    </div>
  </header>
</template>

<style scoped>
.topbar {
  position: sticky;
  z-index: 200;
  top: 0;
  display: grid;
  min-height: var(--topbar-height);
  grid-template-columns: minmax(190px, 1fr) minmax(280px, 480px) minmax(190px, 1fr);
  align-items: center;
  gap: 20px;
  padding: 0 30px;
  border-bottom: 1px solid rgb(219 229 225 / 85%);
  background: rgb(248 251 249 / 88%);
  box-shadow: 0 6px 24px rgb(11 42 34 / 3%);
  backdrop-filter: blur(18px);
}

.topbar-left,
.topbar-actions {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: 12px;
}

.topbar-actions {
  justify-content: flex-end;
}

.menu-button {
  display: none;
  width: 42px;
  height: 42px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 12px;
  color: var(--ink-700);
  background: #fff;
  box-shadow: var(--shadow-sm);
  cursor: pointer;
}

.page-identity {
  display: grid;
  min-width: 0;
  gap: 2px;
}

.page-identity span {
  color: var(--green-700);
  font-size: .65rem;
  font-weight: 850;
  letter-spacing: .1em;
  text-transform: uppercase;
}

.page-identity strong {
  overflow: hidden;
  font-size: .94rem;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.global-search {
  display: flex;
  width: 100%;
  height: 42px;
  align-items: center;
  gap: 10px;
  padding: 0 10px 0 13px;
  border: 1px solid var(--line);
  border-radius: 13px;
  color: var(--ink-500);
  background: rgb(255 255 255 / 94%);
  box-shadow: 0 4px 14px rgb(11 42 34 / 3%);
}

.global-search:focus-within {
  border-color: var(--green-400, var(--green-500));
  box-shadow: 0 0 0 4px rgb(63 149 121 / 10%);
}

.global-search input {
  width: 100%;
  border: 0;
  outline: 0;
  color: var(--ink-900);
  background: transparent;
}

.global-search kbd {
  display: grid;
  min-width: 24px;
  height: 24px;
  place-items: center;
  border: 1px solid var(--line);
  border-bottom-color: var(--ink-300);
  border-radius: 7px;
  color: var(--ink-500);
  background: var(--surface-muted);
  font-family: inherit;
  font-size: .68rem;
  font-weight: 800;
}

.notification-button {
  position: relative;
  display: grid;
  width: 42px;
  height: 42px;
  flex: 0 0 auto;
  place-items: center;
  border: 1px solid var(--line);
  border-radius: 12px;
  color: var(--ink-700);
  background: #fff;
  cursor: pointer;
}

.notification-button:hover {
  color: var(--green-800);
  border-color: var(--green-300);
  background: var(--green-50);
}

.notification-dot {
  position: absolute;
  top: 8px;
  right: 8px;
  width: 7px;
  height: 7px;
  border: 2px solid #fff;
  border-radius: 99px;
  background: var(--amber-500);
}

.mobile-user {
  display: none;
}

@media (max-width: 1180px) {
  .topbar {
    grid-template-columns: minmax(170px, .7fr) minmax(240px, 1fr) auto;
  }
}

@media (max-width: 980px) {
  .topbar {
    grid-template-columns: auto minmax(220px, 1fr) auto;
    padding: 0 18px;
  }

  .menu-button {
    display: grid;
  }

  .page-identity {
    display: none;
  }
}

@media (max-width: 760px) {
  .topbar {
    grid-template-columns: auto 1fr auto;
  }

  .global-search {
    max-width: none;
  }

  .global-search kbd {
    display: none;
  }

  .notification-button {
    display: none;
  }
}

@media (max-width: 680px) {
  .topbar {
    min-height: var(--topbar-height);
    grid-template-columns: auto 1fr auto;
    gap: 10px;
    padding: 0 14px;
  }

  .global-search {
    display: none;
  }

  .mobile-user {
    display: grid;
    width: 38px;
    height: 38px;
    place-items: center;
    border-radius: 12px;
    color: #fff;
    background: var(--green-700);
    font-size: .74rem;
    font-weight: 850;
  }
}
</style>
