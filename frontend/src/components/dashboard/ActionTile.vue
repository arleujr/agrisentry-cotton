<script setup lang="ts">
import type { Component } from 'vue';
import { ArrowUpRight } from '@lucide/vue';
import { useRouter } from 'vue-router';

const props = defineProps<{
  title: string;
  description: string;
  icon: Component;
  to: string;
  tone?: 'green' | 'sand' | 'blue';
}>();
const router = useRouter();
</script>

<template>
  <button class="action-tile" :class="`action-${tone ?? 'green'}`" type="button" @click="router.push(to)">
    <span class="action-icon"><component :is="icon" :size="22" /></span>
    <div class="action-copy">
      <strong>{{ title }}</strong>
      <span>{{ description }}</span>
    </div>
    <ArrowUpRight class="action-arrow" :size="19" />
  </button>
</template>

<style scoped>
.action-tile {
  position: relative;
  display: grid;
  min-height: 148px;
  grid-template-columns: auto 1fr auto;
  align-items: start;
  gap: 14px;
  overflow: hidden;
  padding: 20px;
  border: 1px solid var(--line);
  border-radius: 17px;
  cursor: pointer;
  color: var(--ink-900);
  background: #fff;
  text-align: left;
  box-shadow: var(--shadow-sm);
  transition: 170ms ease;
}
.action-tile:hover { transform: translateY(-3px); box-shadow: var(--shadow-md); }
.action-tile::after { position: absolute; right: -25px; bottom: -45px; width: 130px; height: 130px; border-radius: 999px; content: ''; background: currentColor; opacity: .04; }
.action-icon { display: grid; width: 44px; height: 44px; place-items: center; border-radius: 14px; }
.action-green .action-icon { color: var(--green-800); background: var(--green-100); }
.action-sand .action-icon { color: #8b5a13; background: var(--amber-100); }
.action-blue .action-icon { color: var(--blue-600); background: var(--blue-100); }
.action-copy { display: grid; gap: 7px; }
.action-copy strong { font-size: .94rem; }
.action-copy span { color: var(--ink-500); font-size: .78rem; line-height: 1.5; }
.action-arrow { color: var(--ink-300); }
</style>
