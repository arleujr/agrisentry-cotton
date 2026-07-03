<script setup lang="ts">
defineProps<{ compact?: boolean; inverse?: boolean }>();
</script>

<template>
  <div class="brand" :class="{ 'brand-compact': compact, 'brand-inverse': inverse }">
    <svg class="brand-mark" viewBox="0 0 48 48" aria-hidden="true">
      <path d="M24 42C14.7 35.6 10 27.8 10 18.5 10 10.8 16.3 5 24 5s14 5.8 14 13.5C38 27.8 33.3 35.6 24 42Z" fill="currentColor" opacity=".16" />
      <path d="M24 39V18" stroke="currentColor" stroke-width="3.2" stroke-linecap="round" />
      <path d="M24 27c-6.1 0-10-3.7-10-9.5 6.1 0 10 3.8 10 9.5Z" fill="currentColor" />
      <path d="M24 21.8c6.1 0 10-3.8 10-9.5-6.1 0-10 3.7-10 9.5Z" fill="currentColor" />
      <path d="M19.3 12.5c0-3.2 2.1-5.7 4.7-5.7s4.7 2.5 4.7 5.7c0 2.6-1.4 4.4-4.7 6.2-3.3-1.8-4.7-3.6-4.7-6.2Z" fill="#fff" stroke="currentColor" stroke-width="2.2" />
    </svg>
    <div v-if="!compact" class="brand-copy">
      <strong>AgriSentry</strong>
      <span>Cotton</span>
    </div>
  </div>
</template>

<style scoped>
.brand {
  display: inline-flex;
  align-items: center;
  gap: 11px;
  color: var(--green-800);
}

.brand-inverse {
  color: #eef9f4;
}

.brand-mark {
  width: 42px;
  height: 42px;
  flex: 0 0 auto;
}

.brand-compact .brand-mark {
  width: 36px;
  height: 36px;
}

.brand-copy {
  display: grid;
  line-height: 1;
}

.brand-copy strong {
  font-size: 1.06rem;
  letter-spacing: -0.03em;
}

.brand-copy span {
  margin-top: 4px;
  color: var(--green-500);
  font-size: 0.72rem;
  font-weight: 850;
  letter-spacing: 0.15em;
  text-transform: uppercase;
}

.brand-inverse .brand-copy span {
  color: var(--green-300);
}
</style>
