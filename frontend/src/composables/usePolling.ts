import { onBeforeUnmount, ref } from 'vue';

export function usePolling<T>(
  fetcher: () => Promise<T>,
  isComplete: (value: T) => boolean,
  intervalMs = 1200,
) {
  const value = ref<T | null>(null);
  const isPolling = ref(false);
  const error = ref<string | null>(null);
  let timer: number | null = null;

  async function tick(): Promise<void> {
    try {
      const result = await fetcher();
      value.value = result;
      if (isComplete(result)) {
        stop();
        return;
      }
      timer = window.setTimeout(tick, intervalMs);
    } catch (cause) {
      error.value = cause instanceof Error ? cause.message : 'Falha ao consultar o processamento.';
      stop();
    }
  }

  function start(): void {
    stop();
    isPolling.value = true;
    error.value = null;
    void tick();
  }

  function stop(): void {
    isPolling.value = false;
    if (timer != null) window.clearTimeout(timer);
    timer = null;
  }

  onBeforeUnmount(stop);

  return { value, isPolling, error, start, stop };
}
