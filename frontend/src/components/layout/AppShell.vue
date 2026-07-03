<script setup lang="ts">
import AppSidebar from './AppSidebar.vue';
import AppTopbar from './AppTopbar.vue';
</script>

<template>
  <div class="app-shell">
    <AppSidebar />
    <div class="app-main">
      <AppTopbar />
      <main><RouterView /></main>
    </div>
  </div>
</template>

<style scoped>
.app-shell { min-height: 100vh; }
.app-main { min-height: 100vh; margin-left: var(--sidebar-width); }
main { min-height: calc(100vh - 72px); }
@media (max-width: 980px) {
  .app-main { margin-left: 0; }
}
</style>
