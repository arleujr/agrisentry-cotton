<script setup lang="ts">
import {
  BookOpenText,
  Bug,
  ClipboardCheck,
  Gauge,
  Leaf,
  LogOut,
  MapPinned,
  Microscope,
  ShieldCheck,
  Sprout,
  X,
} from '@lucide/vue';
import { useRoute, useRouter } from 'vue-router';

import BrandLogo from '@/components/common/BrandLogo.vue';
import { useAuthStore } from '@/stores/auth';
import { useUiStore } from '@/stores/ui';

const route = useRoute();
const router = useRouter();
const auth = useAuthStore();
const ui = useUiStore();

const navigation = [
  { label: 'Visão geral', icon: Gauge, to: '/app' },
  { label: 'Talhões', icon: MapPinned, to: '/app/fields' },
  { label: 'Ciclos agrícolas', icon: Sprout, to: '/app/crop-cycles' },
  { label: 'Scouting', icon: Microscope, to: '/app/scouting' },
  { label: 'Auditor Técnico', icon: ClipboardCheck, to: '/app/auditor' },
  { label: 'Stewardship', icon: ShieldCheck, to: '/app/stewardship' },
  { label: 'Guia fenológico', icon: Leaf, to: '/app/education/stages' },
  { label: 'Catálogo de alvos', icon: Bug, to: '/app/catalog/targets' },
  { label: 'Biblioteca técnica', icon: BookOpenText, to: '/app/catalog/library' },
];

function isActive(to: string): boolean {
  if (to === '/app') return route.path === '/app';
  return route.path.startsWith(to);
}

function navigate(to: string): void {
  ui.closeSidebar();
  void router.push(to);
}

function logout(): void {
  auth.logout();
  ui.closeSidebar();
  void router.push('/login');
}
</script>

<template>
  <aside class="sidebar" :class="{ 'sidebar-open': ui.sidebarOpen }">
    <div class="sidebar-head">
      <BrandLogo inverse />
      <button class="sidebar-close" type="button" aria-label="Fechar menu" @click="ui.closeSidebar">
        <X :size="20" />
      </button>
    </div>

    <div class="workspace-card">
      <span class="workspace-label">Workspace</span>
      <strong>AgriSentry Demo</strong>
      <small>Tenant corporativo</small>
    </div>

    <nav class="sidebar-nav" aria-label="Navegação principal">
      <button
        v-for="item in navigation"
        :key="item.to"
        class="nav-item"
        :class="{ active: isActive(item.to) }"
        type="button"
        @click="navigate(item.to)"
      >
        <component :is="item.icon" :size="19" />
        <span>{{ item.label }}</span>
      </button>
    </nav>

    <div class="sidebar-footer">
      <div class="user-block">
        <span class="avatar">{{ auth.initials }}</span>
        <div>
          <strong>{{ auth.displayName }}</strong>
          <small>Modo demonstração</small>
        </div>
      </div>
      <button class="logout-button" type="button" aria-label="Sair" @click="logout">
        <LogOut :size="18" />
      </button>
    </div>
  </aside>
  <Transition name="fade">
    <button v-if="ui.sidebarOpen" class="sidebar-overlay" aria-label="Fechar menu" @click="ui.closeSidebar" />
  </Transition>
</template>

<style scoped>
.sidebar {
  position: fixed;
  z-index: 400;
  inset: 0 auto 0 0;
  display: flex;
  width: var(--sidebar-width);
  flex-direction: column;
  padding: 22px 16px 18px;
  color: #eaf6f1;
  background:
    radial-gradient(circle at 20% 0%, rgb(76 153 126 / 30%), transparent 22rem),
    linear-gradient(180deg, var(--green-950), #0d3329 72%, #0a2b23);
  box-shadow: 20px 0 60px rgb(11 42 34 / 9%);
}
.sidebar-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 5px 18px;
}
.sidebar-close {
  display: none;
  width: 38px;
  height: 38px;
  place-items: center;
  border-radius: 10px;
  cursor: pointer;
  color: #fff;
  background: rgb(255 255 255 / 8%);
}
.workspace-card {
  display: grid;
  gap: 4px;
  margin: 2px 0 18px;
  padding: 15px;
  border: 1px solid rgb(255 255 255 / 9%);
  border-radius: 14px;
  background: rgb(255 255 255 / 6%);
}
.workspace-card strong { font-size: .88rem; }
.workspace-card small { color: #a8c8bc; font-size: .74rem; }
.workspace-label {
  color: #7eb09f;
  font-size: .66rem;
  font-weight: 850;
  letter-spacing: .12em;
  text-transform: uppercase;
}
.sidebar-nav {
  display: grid;
  gap: 5px;
  overflow-y: auto;
  padding: 2px 0 16px;
}
.nav-item {
  display: flex;
  min-height: 44px;
  align-items: center;
  gap: 12px;
  padding: 0 13px;
  border-radius: 11px;
  cursor: pointer;
  color: #b9d0c7;
  background: transparent;
  text-align: left;
  transition: 150ms ease;
}
.nav-item:hover {
  color: #fff;
  background: rgb(255 255 255 / 7%);
}
.nav-item.active {
  color: #fff;
  background: linear-gradient(135deg, rgb(71 151 121 / 46%), rgb(52 122 97 / 25%));
  box-shadow: inset 0 0 0 1px rgb(151 208 188 / 16%);
}
.nav-item span { font-size: .86rem; font-weight: 700; }
.sidebar-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-top: auto;
  padding: 15px 5px 0;
  border-top: 1px solid rgb(255 255 255 / 9%);
}
.user-block { display: flex; min-width: 0; align-items: center; gap: 10px; }
.user-block > div { display: grid; min-width: 0; gap: 3px; }
.user-block strong { overflow: hidden; font-size: .8rem; text-overflow: ellipsis; white-space: nowrap; }
.user-block small { color: #8eb3a5; font-size: .7rem; }
.avatar {
  display: grid;
  width: 36px;
  height: 36px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 12px;
  color: var(--green-950);
  background: #d7ede4;
  font-size: .76rem;
  font-weight: 850;
}
.logout-button {
  display: grid;
  width: 36px;
  height: 36px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 10px;
  cursor: pointer;
  color: #a8c8bc;
  background: transparent;
}
.logout-button:hover { color: #fff; background: rgb(255 255 255 / 7%); }
.sidebar-overlay { display: none; }

@media (max-width: 980px) {
  .sidebar {
    width: min(var(--sidebar-width), calc(100vw - 52px));
    transform: translateX(-105%);
    transition: transform 220ms ease;
  }
  .sidebar-open { transform: translateX(0); }
  .sidebar-close { display: grid; }
  .sidebar-overlay {
    position: fixed;
    z-index: 350;
    inset: 0;
    display: block;
    background: rgb(7 29 24 / 52%);
    backdrop-filter: blur(4px);
  }
}
</style>
