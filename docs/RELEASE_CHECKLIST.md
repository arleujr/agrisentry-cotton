# Checklist da primeira publicação

## Antes do push

- [ ] `.env`, `backend/.env` e `frontend/.env.local` não estão staged
- [ ] o repositório será criado como privado
- [ ] `npm run check` está verde
- [ ] backend pytest/Ruff/mypy estão verdes
- [ ] o banco local conclui migrações 001–041 e seed 040
- [ ] nenhum dado real de cliente está presente

## Depois do push

- [ ] Frontend CI verde
- [ ] Backend CI verde
- [ ] Database CI verde
- [ ] Docker Build verde
- [ ] proteção da branch `main`
- [ ] pull request obrigatório
- [ ] checks obrigatórios
- [ ] Dependabot habilitado
- [ ] primeira tag `v0.5.1-github-ready`

## Antes de tornar público

- [ ] revisão de autenticação
- [ ] revisão de RLS e isolamento por tenant
- [ ] revisão de licença
- [ ] rotação de todos os segredos
- [ ] remoção de dados e credenciais demonstrativas sensíveis
- [ ] política de privacidade e termos de uso
- [ ] revisão agronômica dos conteúdos publicados
