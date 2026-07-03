import { ref } from 'vue';
import { defineStore } from 'pinia';

export interface ToastMessage {
  id: string;
  title: string;
  description?: string;
  tone: 'success' | 'warning' | 'danger' | 'info';
}

export const useUiStore = defineStore('ui', () => {
  const sidebarOpen = ref(false);
  const toasts = ref<ToastMessage[]>([]);

  function toggleSidebar(): void {
    sidebarOpen.value = !sidebarOpen.value;
  }

  function closeSidebar(): void {
    sidebarOpen.value = false;
  }

  function notify(message: Omit<ToastMessage, 'id'>): void {
    const toast: ToastMessage = { ...message, id: crypto.randomUUID() };
    toasts.value.push(toast);
    window.setTimeout(() => dismiss(toast.id), 4500);
  }

  function dismiss(id: string): void {
    toasts.value = toasts.value.filter((toast) => toast.id !== id);
  }

  return { sidebarOpen, toasts, toggleSidebar, closeSidebar, notify, dismiss };
});
