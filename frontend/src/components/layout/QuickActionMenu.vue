<script setup lang="ts">
import {
  ChevronDown,
  ClipboardCheck,
  MapPlus,
  Microscope,
  Plus,
  Sprout,
} from '@lucide/vue';
import { onBeforeUnmount, onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';

const router = useRouter();
const isOpen = ref(false);
const root = ref<HTMLElement | null>(null);

const actions = [
  {
    label: 'Novo talhão',
    description: 'Cadastre uma nova área operacional.',
    icon: MapPlus,
    to: '/app/fields/new',
  },
  {
    label: 'Novo ciclo agrícola',
    description: 'Planeje uma nova safra para um talhão.',
    icon: Sprout,
    to: '/app/crop-cycles/new',
  },
  {
    label: 'Registrar scouting',
    description: 'Abra uma sessão de monitoramento em campo.',
    icon: Microscope,
    to: '/app/scouting/new',
  },
  {
    label: 'Auditor técnico',
    description: 'Avalie uma intervenção agronômica.',
    icon: ClipboardCheck,
    to: '/app/auditor',
  },
];

function toggle(): void {
  isOpen.value = !isOpen.value;
}

function close(): void {
  isOpen.value = false;
}

function navigate(to: string): void {
  close();
  void router.push(to);
}

function onDocumentClick(event: MouseEvent): void {
  if (!root.value?.contains(event.target as Node)) close();
}

function onDocumentKeydown(event: KeyboardEvent): void {
  if (event.key === 'Escape') close();
}

onMounted(() => {
  document.addEventListener('click', onDocumentClick);
  document.addEventListener('keydown', onDocumentKeydown);
});

onBeforeUnmount(() => {
  document.removeEventListener('click', onDocumentClick);
  document.removeEventListener('keydown', onDocumentKeydown);
});
</script>

<template>
  <div ref="root" class="quick-action-menu">
    <button
      class="quick-action-trigger"
      type="button"
      :aria-expanded="isOpen"
      aria-haspopup="menu"
      @click.stop="toggle"
    >
      <Plus :size="18" />
      <span>Nova ação</span>
      <ChevronDown :size="15" :class="{ rotated: isOpen }" />
    </button>

    <Transition name="quick-menu">
      <div v-if="isOpen" class="quick-action-popover" role="menu">
        <div class="quick-action-header">
          <span>Ações rápidas</span>
          <small>Comece um novo fluxo operacional</small>
        </div>

        <button
          v-for="action in actions"
          :key="action.to"
          class="quick-action-item"
          type="button"
          role="menuitem"
          @click="navigate(action.to)"
        >
          <span class="quick-action-icon">
            <component :is="action.icon" :size="18" />
          </span>
          <span class="quick-action-copy">
            <strong>{{ action.label }}</strong>
            <small>{{ action.description }}</small>
          </span>
        </button>
      </div>
    </Transition>
  </div>
</template>

<style scoped>
.quick-action-menu {
  position: relative;
}

.quick-action-trigger {
  display: inline-flex;
  min-height: 42px;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 0 13px;
  border-radius: 12px;
  color: #fff;
  background: linear-gradient(135deg, var(--green-700), var(--green-600));
  box-shadow: 0 8px 20px rgb(36 101 83 / 20%);
  cursor: pointer;
  font-weight: 780;
}

.quick-action-trigger:hover {
  background: linear-gradient(135deg, var(--green-800), var(--green-700));
  box-shadow: 0 12px 26px rgb(36 101 83 / 24%);
  transform: translateY(-1px);
}

.quick-action-trigger svg:last-child {
  transition: transform 160ms ease;
}

.quick-action-trigger svg.rotated {
  transform: rotate(180deg);
}

.quick-action-popover {
  position: absolute;
  z-index: 520;
  top: calc(100% + 12px);
  right: 0;
  width: min(360px, calc(100vw - 28px));
  overflow: hidden;
  padding: 8px;
  border: 1px solid rgb(219 229 225 / 90%);
  border-radius: 18px;
  background: rgb(255 255 255 / 98%);
  box-shadow: 0 22px 55px rgb(11 42 34 / 18%);
  backdrop-filter: blur(18px);
}

.quick-action-header {
  display: grid;
  gap: 3px;
  padding: 10px 11px 12px;
  border-bottom: 1px solid var(--line);
}

.quick-action-header span {
  font-size: .82rem;
  font-weight: 850;
}

.quick-action-header small {
  color: var(--ink-500);
  font-size: .72rem;
}

.quick-action-item {
  display: flex;
  width: 100%;
  align-items: center;
  gap: 12px;
  padding: 11px;
  border-radius: 12px;
  text-align: left;
  background: transparent;
  cursor: pointer;
}

.quick-action-item:hover,
.quick-action-item:focus-visible {
  outline: 0;
  background: var(--green-50);
}

.quick-action-icon {
  display: grid;
  width: 38px;
  height: 38px;
  flex: 0 0 auto;
  place-items: center;
  border-radius: 11px;
  color: var(--green-800);
  background: var(--green-100);
}

.quick-action-copy {
  display: grid;
  min-width: 0;
  gap: 3px;
}

.quick-action-copy strong {
  color: var(--ink-900);
  font-size: .82rem;
}

.quick-action-copy small {
  color: var(--ink-500);
  font-size: .72rem;
  line-height: 1.4;
}

.quick-menu-enter-active,
.quick-menu-leave-active {
  transition: opacity 140ms ease, transform 140ms ease;
  transform-origin: top right;
}

.quick-menu-enter-from,
.quick-menu-leave-to {
  opacity: 0;
  transform: translateY(-6px) scale(.98);
}

@media (max-width: 680px) {
  .quick-action-trigger {
    width: 42px;
    padding: 0;
  }

  .quick-action-trigger span,
  .quick-action-trigger svg:last-child {
    display: none;
  }
}
</style>
