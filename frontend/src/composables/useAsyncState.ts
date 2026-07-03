import { ref, type Ref } from 'vue';

export interface AsyncState<T> {
  data: Ref<T>;
  isLoading: Ref<boolean>;
  error: Ref<string | null>;
  execute: () => Promise<T>;
}

export function useAsyncState<T>(loader: () => Promise<T>, initialValue: T): AsyncState<T> {
  const data = ref(initialValue) as Ref<T>;
  const isLoading = ref(false);
  const error = ref<string | null>(null);

  async function execute(): Promise<T> {
    isLoading.value = true;
    error.value = null;
    try {
      const result = await loader();
      data.value = result;
      return result;
    } catch (cause) {
      error.value = cause instanceof Error ? cause.message : 'Não foi possível carregar os dados.';
      throw cause;
    } finally {
      isLoading.value = false;
    }
  }

  return { data, isLoading, error, execute };
}
