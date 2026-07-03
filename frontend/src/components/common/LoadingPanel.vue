<script setup lang="ts">
withDefaults(defineProps<{ rows?: number }>(), { rows: 3 });
</script>

<template>
  <div class="loading-panel" aria-label="Carregando">
    <div v-for="index in rows" :key="index" class="loading-row">
      <div class="skeleton loading-icon" />
      <div class="loading-copy">
        <div class="skeleton loading-line loading-line-main" />
        <div class="skeleton loading-line loading-line-sub" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.loading-panel {
  display: grid;
  gap: 14px;
  padding: 20px;
}
.loading-row {
  display: flex;
  align-items: center;
  gap: 13px;
}
.loading-icon {
  width: 46px;
  height: 46px;
  flex: 0 0 auto;
}
.loading-copy {
  display: grid;
  flex: 1;
  gap: 8px;
}
.loading-line {
  height: 11px;
}
.loading-line-main {
  width: min(72%, 390px);
}
.loading-line-sub {
  width: min(45%, 230px);
}
</style>
