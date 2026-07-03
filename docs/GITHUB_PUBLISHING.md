# Publicação no GitHub

## Recomendação inicial

Crie o repositório como **privado**. O sistema ainda contém autenticação de
demonstração e precisa de revisão de segurança antes de qualquer abertura.

## Pela interface do GitHub

1. Crie um repositório vazio chamado `agrisentry-cotton`.
2. Não marque README, `.gitignore` ou licença na criação.
3. Na pasta deste projeto, execute os comandos exibidos abaixo.

## Comandos

```powershell
git init
git branch -M main
git add .
git commit -m "chore: initialize AgriSentry Cotton V2"
git remote add origin https://github.com/SEU-USUARIO/agrisentry-cotton.git
git push -u origin main
```

## Depois do primeiro push

- proteja a branch `main`;
- exija pull request;
- exija os checks de CI;
- habilite Dependabot;
- mantenha Actions com permissão mínima;
- cadastre segredos somente em GitHub Secrets;
- crie a tag `v0.5.1-github-ready` após o primeiro CI verde.

## Conteúdo que não deve ser enviado

```text
.env
backend/.env
frontend/.env.local
senhas
tokens
volumes Docker
node_modules
dados reais de clientes
```
