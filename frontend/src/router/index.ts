import { createRouter, createWebHistory, type RouteRecordRaw } from 'vue-router';

import AppShell from '@/components/layout/AppShell.vue';
import { useAuthStore } from '@/stores/auth';

const routes: RouteRecordRaw[] = [
  {
    path: '/',
    redirect: '/app',
  },
  {
    path: '/login',
    name: 'login',
    component: () => import('@/views/LoginView.vue'),
    meta: { public: true, title: 'Entrar', section: 'Conta' },
  },
  {
    path: '/app',
    component: AppShell,
    children: [
      {
        path: '',
        name: 'dashboard',
        component: () => import('@/views/DashboardView.vue'),
        meta: { title: 'Visão geral', section: 'Operação' },
      },
      {
        path: 'fields',
        name: 'fields',
        component: () => import('@/views/fields/FieldsListView.vue'),
        meta: { title: 'Talhões', section: 'Operação' },
      },
      {
        path: 'fields/new',
        name: 'field-new',
        component: () => import('@/views/fields/NewFieldView.vue'),
        meta: { title: 'Novo talhão', section: 'Operação' },
      },
      {
        path: 'fields/:fieldId',
        name: 'field-detail',
        component: () => import('@/views/fields/FieldDetailView.vue'),
        meta: { title: 'Detalhes do talhão', section: 'Operação' },
      },
      {
        path: 'crop-cycles',
        name: 'cycles',
        component: () => import('@/views/crop-cycles/CropCyclesListView.vue'),
        meta: { title: 'Ciclos agrícolas', section: 'Operação' },
      },
      {
        path: 'crop-cycles/new',
        name: 'cycle-new',
        component: () => import('@/views/crop-cycles/NewCropCycleView.vue'),
        meta: { title: 'Novo ciclo agrícola', section: 'Operação' },
      },
      {
        path: 'crop-cycles/:cycleId',
        name: 'cycle-detail',
        component: () => import('@/views/crop-cycles/CropCycleDetailView.vue'),
        meta: { title: 'Detalhes do ciclo', section: 'Operação' },
      },
      {
        path: 'scouting',
        name: 'scouting',
        component: () => import('@/views/scouting/ScoutingListView.vue'),
        meta: { title: 'Scouting', section: 'Operação' },
      },
      {
        path: 'scouting/new',
        name: 'scouting-new',
        component: () => import('@/views/scouting/NewScoutingView.vue'),
        meta: { title: 'Novo scouting', section: 'Operação' },
      },
      {
        path: 'scouting/sessions/:sessionId',
        name: 'scouting-session',
        component: () => import('@/views/scouting/ScoutingSessionView.vue'),
        meta: { title: 'Sessão de scouting', section: 'Operação' },
      },
      {
        path: 'auditor',
        name: 'auditor',
        component: () => import('@/views/auditor/AuditorView.vue'),
        meta: { title: 'Auditor Técnico', section: 'Decisão' },
      },
      {
        path: 'stewardship',
        name: 'stewardship',
        component: () => import('@/views/stewardship/StewardshipView.vue'),
        meta: { title: 'Stewardship', section: 'Manejo' },
      },
      {
        path: 'education/stages',
        name: 'stage-guide',
        component: () => import('@/views/education/StageGuideView.vue'),
        meta: { title: 'Guia fenológico', section: 'Conhecimento' },
      },
      {
        path: 'education/targets/:targetId',
        name: 'target-detail',
        component: () => import('@/views/education/TargetDetailView.vue'),
        meta: { title: 'Detalhes do alvo', section: 'Conhecimento' },
      },
      {
        path: 'education/articles/:slug',
        name: 'article',
        component: () => import('@/views/education/ArticleView.vue'),
        meta: { title: 'Artigo técnico', section: 'Conhecimento' },
      },
      {
        path: 'catalog/targets',
        name: 'target-catalog',
        component: () => import('@/views/catalog/TargetsCatalogView.vue'),
        meta: { title: 'Catálogo de alvos', section: 'Conhecimento' },
      },
      {
        path: 'catalog/library',
        name: 'library',
        component: () => import('@/views/catalog/LibraryView.vue'),
        meta: { title: 'Biblioteca técnica', section: 'Conhecimento' },
      },
    ],
  },
  {
    path: '/:pathMatch(.*)*',
    name: 'not-found',
    component: () => import('@/views/NotFoundView.vue'),
    meta: { public: true, title: 'Página não encontrada', section: 'Sistema' },
  },
];

const router = createRouter({
  history: createWebHistory(),
  routes,
  scrollBehavior() {
    return { top: 0, behavior: 'smooth' };
  },
});

router.beforeEach(async (to) => {
  if (to.meta.public) return true;
  const auth = useAuthStore();
  try {
    await auth.ensureSession();
  } catch {
    return { name: 'login', query: { redirect: to.fullPath } };
  }
  if (!auth.isAuthenticated && !auth.organizationId) {
    return { name: 'login', query: { redirect: to.fullPath } };
  }
  return true;
});

export default router;
