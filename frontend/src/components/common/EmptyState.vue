<script setup lang="ts">
import { Inbox } from '@lucide/vue';

withDefaults(
  defineProps<{
    title: string;
    description?: string;
    actionLabel?: string;
  }>(),
  { description: '', actionLabel: '' },
);

const emit = defineEmits<{ action: [] }>();
</script>

<template>
  <div class="empty-state">
    <div class="empty-icon"><Inbox :size="24" /></div>
    <h3>{{ title }}</h3>
    <p v-if="description">{{ description }}</p>
    <button v-if="actionLabel" class="button button-secondary" type="button" @click="emit('action')">
      {{ actionLabel }}
    </button>
  </div>
</template>

<style scoped>
.empty-state {
  display: grid;
  min-height: 220px;
  place-items: center;
  align-content: center;
  padding: 28px;
  text-align: center;
}

.empty-icon {
  display: grid;
  width: 52px;
  height: 52px;
  margin-bottom: 14px;
  place-items: center;
  border-radius: 16px;
  color: var(--green-700);
  background: var(--green-100);
}

h3 {
  margin-bottom: 7px;
}

p {
  max-width: 450px;
  margin-bottom: 18px;
  color: var(--ink-500);
  line-height: 1.55;
}
</style>
