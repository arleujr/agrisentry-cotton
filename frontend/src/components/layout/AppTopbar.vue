<script setup lang="ts">
import { Bell, Menu, Plus, Search } from '@lucide/vue';
import { ref } from 'vue';
import { useRouter } from 'vue-router';

import { useAuthStore } from '@/stores/auth';
import { useUiStore } from '@/stores/ui';

const auth = useAuthStore();
const ui = useUiStore();
const router = useRouter();
const search = ref('');

function submitSearch(): void {
  const query = search.value.trim();
  if (!query) return;
  void router.push({ path: '/app/catalog/targets', query: { q: query } });
}
</script>

<template>
  <header class="topbar">
    <div class="topbar-left">
      <button class="menu-button" type="button" aria-label="Abrir menu" @click="ui.toggleSidebar">
        <Menu :size="21" />
      </button>
      <form class="global-search" @submit.prevent="submitSearch">
        <Search :size="18" />
        <input v-model="search" type="search" placeholder="Buscar alvo, talhão ou cultivar" />
      </form>
    </div>
    <div class="topbar-actions">
      <button class="button button-primary quick-create" type="button" @click="router.push('/app/fields/new')">
        <Plus :size="18" />
        <span>Novo talhão</span>
      </button>
      <button class="notification-button" type="button" aria-label="Notificações">
        <Bell :size="19" />
        <span class="notification-dot" />
      </button>
      <div class="mobile-user">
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
  display: flex;
  min-height: 72px;
  align-items: center;
  justify-content: space-between;
  gap: 20px;
  padding: 0 30px;
  border-bottom: 1px solid rgb(219 229 225 / 85%);
  background: rgb(248 251 249 / 86%);
  backdrop-filter: blur(16px);
}
.topbar-left,
.topbar-actions { display: flex; align-items: center; gap: 12px; }
.menu-button {
  display: none;
  width: 42px;
  height: 42px;
  place-items: center;
  border-radius: 12px;
  cursor: pointer;
  color: var(--ink-700);
  background: #fff;
  box-shadow: var(--shadow-sm);
}
.global-search {
  display: flex;
  width: min(420px, 36vw);
  height: 42px;
  align-items: center;
  gap: 10px;
  padding: 0 13px;
  border: 1px solid var(--line);
  border-radius: 12px;
  color: var(--ink-500);
  background: #fff;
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
.notification-button {
  position: relative;
  display: grid;
  width: 42px;
  height: 42px;
  place-items: center;
  border: 1px solid var(--line);
  border-radius: 12px;
  cursor: pointer;
  color: var(--ink-700);
  background: #fff;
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
.mobile-user { display: none; }

@media (max-width: 980px) {
  .topbar { padding: 0 18px; }
  .menu-button { display: grid; }
  .global-search { width: min(380px, 48vw); }
}

@media (max-width: 680px) {
  .topbar { min-height: 64px; padding: 0 14px; }
  .global-search { display: none; }
  .quick-create span { display: none; }
  .quick-create { width: 42px; padding: 0; }
  .notification-button { display: none; }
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
