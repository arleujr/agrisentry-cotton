<script setup lang="ts">
import { onBeforeUnmount, onMounted } from 'vue';
import { X } from '@lucide/vue';

const props = withDefaults(
  defineProps<{
    open: boolean;
    title: string;
    description?: string;
    width?: string;
  }>(),
  { description: '', width: '680px' },
);

const emit = defineEmits<{ close: [] }>();

function handleKeydown(event: KeyboardEvent): void {
  if (event.key === 'Escape' && props.open) emit('close');
}

onMounted(() => window.addEventListener('keydown', handleKeydown));
onBeforeUnmount(() => window.removeEventListener('keydown', handleKeydown));
</script>

<template>
  <Teleport to="body">
    <Transition name="fade">
      <div v-if="open" class="modal-backdrop" @click.self="emit('close')">
        <section class="modal-card card" :style="{ maxWidth: width }" role="dialog" aria-modal="true">
          <header class="modal-header">
            <div>
              <h2>{{ title }}</h2>
              <p v-if="description">{{ description }}</p>
            </div>
            <button class="button button-ghost button-icon" type="button" aria-label="Fechar" @click="emit('close')">
              <X :size="20" />
            </button>
          </header>
          <div class="modal-body"><slot /></div>
          <footer v-if="$slots.footer" class="modal-footer"><slot name="footer" /></footer>
        </section>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.modal-backdrop {
  position: fixed;
  z-index: 1000;
  inset: 0;
  display: grid;
  place-items: center;
  padding: 20px;
  background: rgb(5 25 20 / 55%);
  backdrop-filter: blur(7px);
}
.modal-card {
  width: 100%;
  max-height: calc(100vh - 40px);
  overflow: auto;
  box-shadow: 0 30px 90px rgb(0 0 0 / 28%);
}
.modal-header {
  position: sticky;
  z-index: 2;
  top: 0;
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
  padding: 22px 22px 16px;
  border-bottom: 1px solid var(--line);
  background: rgb(255 255 255 / 96%);
  backdrop-filter: blur(10px);
}
.modal-header h2 { margin-bottom: 5px; font-size: 1.25rem; }
.modal-header p { margin-bottom: 0; color: var(--ink-500); font-size: .86rem; }
.modal-body { padding: 22px; }
.modal-footer {
  position: sticky;
  bottom: 0;
  display: flex;
  justify-content: flex-end;
  gap: 10px;
  padding: 16px 22px;
  border-top: 1px solid var(--line);
  background: rgb(255 255 255 / 96%);
  backdrop-filter: blur(10px);
}
</style>
