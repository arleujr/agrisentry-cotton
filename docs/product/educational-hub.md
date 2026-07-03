# Hub Educacional e cartilha fenológica

## Objetivo

A página inicial poderá apresentar uma cartilha interativa:

```text
estádio da cultura
  → alvos mais relevantes
  → identificação
  → sintomas e danos
  → controle cultural
  → controle físico
  → controle biológico
  → princípios ativos elegíveis
  → artigos e mídia
```

## Estruturas criadas

```text
education.media_assets
education.knowledge_articles
education.knowledge_article_revisions
education.article_crop_stages
education.article_media
education.target_media
education.stage_target_cards
```

## Read models

```text
education.current_articles
education.current_media_assets
education.stage_guide_view
```

## Endpoints

```http
GET /v2/education/stage-guide
GET /v2/education/targets/{target_id}
GET /v2/education/articles/{slug}
```

## Princípios ativos

O detalhe de um alvo não consulta uma lista solta de ingredientes. Ele
retorna apenas ingredientes ligados a padrões de uso regulatórios
publicados para a cultura e o alvo.

Produtos comerciais continuam fora do contrato público.

## Imagens

A modelagem suporta fotografia de identificação, sintomas e danos,
ilustração, diagrama, vídeo, miniatura, texto alternativo, atribuição,
licença e vínculos por alvo, artigo ou cartão fenológico.

O seed desta entrega não inclui fotografias reais. As mídias devem ser
adicionadas posteriormente com licença e atribuição verificadas.
