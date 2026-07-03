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
    meta: { public: true },
  },
  {
    path: '/app',
    component: AppShell,
    children: [
      { path: '', name: 'dashboard', component: () => import('@/views/DashboardView.vue') },
      { path: 'fields', name: 'fields', component: () => import('@/views/fields/FieldsListView.vue') },
      { path: 'fields/new', name: 'field-new', component: () => import('@/views/fields/NewFieldView.vue') },
      { path: 'fields/:fieldId', name: 'field-detail', component: () => import('@/views/fields/FieldDetailView.vue') },
      { path: 'crop-cycles', name: 'cycles', component: () => import('@/views/crop-cycles/CropCyclesListView.vue') },
      { path: 'crop-cycles/new', name: 'cycle-new', component: () => import('@/views/crop-cycles/NewCropCycleView.vue') },
      { path: 'crop-cycles/:cycleId', name: 'cycle-detail', component: () => import('@/views/crop-cycles/CropCycleDetailView.vue') },
      { path: 'scouting', name: 'scouting', component: () => import('@/views/scouting/ScoutingListView.vue') },
      { path: 'scouting/new', name: 'scouting-new', component: () => import('@/views/scouting/NewScoutingView.vue') },
      { path: 'scouting/sessions/:sessionId', name: 'scouting-session', component: () => import('@/views/scouting/ScoutingSessionView.vue') },
      { path: 'auditor', name: 'auditor', component: () => import('@/views/auditor/AuditorView.vue') },
      { path: 'stewardship', name: 'stewardship', component: () => import('@/views/stewardship/StewardshipView.vue') },
      { path: 'education/stages', name: 'stage-guide', component: () => import('@/views/education/StageGuideView.vue') },
      { path: 'education/targets/:targetId', name: 'target-detail', component: () => import('@/views/education/TargetDetailView.vue') },
      { path: 'education/articles/:slug', name: 'article', component: () => import('@/views/education/ArticleView.vue') },
      { path: 'catalog/targets', name: 'target-catalog', component: () => import('@/views/catalog/TargetsCatalogView.vue') },
      { path: 'catalog/library', name: 'library', component: () => import('@/views/catalog/LibraryView.vue') },
    ],
  },
  {
    path: '/:pathMatch(.*)*',
    name: 'not-found',
    component: () => import('@/views/NotFoundView.vue'),
    meta: { public: true },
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
