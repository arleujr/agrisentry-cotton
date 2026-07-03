<script setup lang="ts">
import { onMounted } from 'vue';

import { useOperationalContextStore } from '@/stores/operational-context';

import AppSidebar from './AppSidebar.vue';
import AppTopbar from './AppTopbar.vue';
import OperationalContextBar from './OperationalContextBar.vue';

const operationalContext = useOperationalContextStore();

onMounted(() => {
  void operationalContext.load();
});
</script>

<template>
  <div class="app-shell">
    <AppSidebar />
    <div class="app-main">
      <AppTopbar />
      <OperationalContextBar />
      <main><RouterView /></main>
    </div>
  </div>
</template>

<style scoped>
.app-shell { min-height: 100vh; }
.app-main { min-height: 100vh; margin-left: var(--sidebar-width); }
main { min-height: calc(100vh - var(--topbar-height) - var(--contextbar-height)); }
@media (max-width: 980px) {
  .app-main { margin-left: 0; }
}
</style>
