<script setup lang="ts">
import { AlertTriangle, CheckCircle2, Info, X, XCircle } from '@lucide/vue';
import { useUiStore } from '@/stores/ui';

const ui = useUiStore();
const icons = { success: CheckCircle2, warning: AlertTriangle, danger: XCircle, info: Info };
</script>

<template>
  <Teleport to="body">
    <div class="toast-host" aria-live="polite">
      <TransitionGroup name="slide-up">
        <article v-for="toast in ui.toasts" :key="toast.id" class="toast" :class="`toast-${toast.tone}`">
          <component :is="icons[toast.tone]" :size="20" />
          <div class="toast-copy">
            <strong>{{ toast.title }}</strong>
            <span v-if="toast.description">{{ toast.description }}</span>
          </div>
          <button type="button" aria-label="Fechar notificação" @click="ui.dismiss(toast.id)"><X :size="17" /></button>
        </article>
      </TransitionGroup>
    </div>
  </Teleport>
</template>

<style scoped>
.toast-host {
  position: fixed;
  z-index: 1200;
  right: 20px;
  bottom: 20px;
  display: grid;
  width: min(390px, calc(100vw - 32px));
  gap: 10px;
}
.toast {
  display: grid;
  grid-template-columns: auto 1fr auto;
  align-items: start;
  gap: 11px;
  padding: 15px;
  border: 1px solid var(--line);
  border-radius: 14px;
  background: #fff;
  box-shadow: var(--shadow-md);
}
.toast-success > svg { color: var(--green-700); }
.toast-warning > svg { color: var(--amber-500); }
.toast-danger > svg { color: var(--red-600); }
.toast-info > svg { color: var(--blue-600); }
.toast-copy { display: grid; gap: 3px; }
.toast-copy strong { font-size: .88rem; }
.toast-copy span { color: var(--ink-500); font-size: .79rem; line-height: 1.45; }
.toast button { padding: 0; cursor: pointer; color: var(--ink-500); background: transparent; }
</style>
