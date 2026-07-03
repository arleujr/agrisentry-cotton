# Integração com o repositório atual

O pacote foi entregue como backend V2 isolado para não sobrescrever a API
V1 antes da validação.

## Estratégia recomendada

No repositório `cottonweed`:

```text
cottonweed/
  backend/          API atual
  frontend/         Vue atual
  backend-v2/       conteúdo de backend deste pacote
```

Isso permite executar:

```text
V1: porta 8000
V2: porta 8001 durante a transição
```

Depois que o frontend migrar para `/v2`, a V2 pode assumir a porta 8000.

## Ordem

1. aplicar Partes 2, 3, 4A.1 e 4A.2;
2. aplicar `038_v2_worker_claim_and_outbox_functions.sql`;
3. copiar `backend/.env.example` para `backend/.env`;
4. ajustar `DATABASE_URL`;
5. iniciar Redis;
6. iniciar API;
7. iniciar worker de avaliações;
8. iniciar worker dispatcher;
9. iniciar Celery Beat;
10. testar `/v2/health/ready`;
11. criar um ciclo agrícola V2;
12. submeter a primeira avaliação.

## Compose existente

O arquivo:

```text
docker/docker-compose.services.yml
```

pressupõe que o compose principal já possui um serviço chamado
`postgres`.

Execute a partir da raiz deste pacote usando `--project-directory` para
que os caminhos de build apontem corretamente para `./backend`.

## Banco de desenvolvimento

O usuário PostgreSQL local criado por `POSTGRES_USER` normalmente possui
privilégios elevados. Mesmo assim, a aplicação faz:

```sql
SET LOCAL ROLE agrisentry_runtime;
```

e os workers fazem:

```sql
SET LOCAL ROLE agrisentry_worker;
```

Em produção, prefira logins próprios com associação somente ao papel
correspondente.
