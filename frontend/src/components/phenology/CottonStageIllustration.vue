<script setup lang="ts">
const props = defineProps<{ stage: string; active?: boolean }>();
</script>

<template>
  <svg class="cotton-stage" viewBox="0 0 140 150" aria-hidden="true">
    <defs>
      <linearGradient id="stem" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#4f9d6f" />
        <stop offset="1" stop-color="#1d6548" />
      </linearGradient>
      <filter id="soft-shadow" x="-30%" y="-30%" width="160%" height="160%">
        <feDropShadow dx="0" dy="5" stdDeviation="4" flood-color="#143d32" flood-opacity=".18" />
      </filter>
    </defs>
    <ellipse cx="70" cy="139" rx="38" ry="6" fill="#173e31" opacity=".10" />
    <g filter="url(#soft-shadow)" :opacity="active ? 1 : .82">
      <path d="M70 136C68 105 70 70 69 35" stroke="url(#stem)" stroke-width="5" stroke-linecap="round" />
      <path v-if="stage !== 'V'" d="M69 86C53 76 41 72 29 66M69 68C88 57 99 52 112 49" stroke="url(#stem)" stroke-width="3.8" stroke-linecap="round" />
      <path v-if="stage === 'F' || stage === 'C'" d="M69 104C89 92 101 88 115 80M69 51C54 41 43 36 32 31" stroke="url(#stem)" stroke-width="3.5" stroke-linecap="round" />
      <g fill="#3f9167" stroke="#1c6044" stroke-width="1.5">
        <path d="M66 112C50 111 39 102 38 88c16 0 27 9 28 24Z" />
        <path d="M73 100c17-1 29-10 31-25-17-1-29 9-31 25Z" />
        <path d="M66 82C51 80 42 71 42 57c15 0 25 10 24 25Z" />
        <path d="M73 61c15-1 25-10 26-23-15-1-25 8-26 23Z" />
      </g>
      <g v-if="stage !== 'V'" transform="translate(20 52)">
        <path d="M9 17C1 11 1 3 9 0c8 3 8 11 0 17Z" fill="#80ad5d" stroke="#2f6f4d" stroke-width="1.5" />
        <circle cx="9" cy="8" r="3" fill="#d6b95a" />
      </g>
      <g v-if="stage === 'B' || stage === 'F' || stage === 'C'" transform="translate(104 37)">
        <path d="M9 18C0 12 1 3 9 0c9 4 9 12 0 18Z" fill="#78a958" stroke="#2f6f4d" stroke-width="1.5" />
        <circle cx="9" cy="9" r="3" fill="#d6b95a" />
      </g>
      <g v-if="stage === 'F'" transform="translate(100 66)">
        <path d="M14 5c8-7 17 1 12 9 7 7 0 16-9 12-5 9-16 4-15-6-9-3-7-14 2-16 2-9 13-10 16-2Z" fill="#fff7e8" stroke="#d8b97e" stroke-width="1.4" />
        <circle cx="14" cy="14" r="4" fill="#bc6c37" />
      </g>
      <g v-if="stage === 'C'" transform="translate(99 67)">
        <path d="M14 4c7-7 15 0 12 7 8 4 4 14-4 14-2 8-13 8-16 1-8 2-13-7-7-13-5-7 4-14 11-9 1-9 11-8 12 0Z" fill="#fff" stroke="#d9d2c6" stroke-width="1.3" />
        <path d="M14 15 8 26M14 15l7 11M14 15V29" stroke="#d9d2c6" stroke-width="1" />
      </g>
      <path v-if="stage === 'V'" d="M70 39C62 34 59 26 63 18c8 4 11 12 7 21ZM70 39c8-4 12-12 9-20-8 3-12 11-9 20Z" fill="#4f9969" stroke="#1c6044" stroke-width="1.5" />
    </g>
  </svg>
</template>

<style scoped>
.cotton-stage { width: 100%; height: 100%; }
</style>
