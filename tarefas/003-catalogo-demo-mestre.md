# Tarefa 003 — Reconstruir o catálogo demo/mestre

Correção do Thiago (2026-12-14): o catálogo demo é o modelo/mestre a partir do qual os catálogos dos lojistas são criados. Ele não é a Manto Dez Sports; são coisas separadas. A loja fictícia de 3 times criada para destravar o botão de demonstração é só um placeholder, não a reconstrução do catálogo mestre.

## Objetivo
Reconstruir o catálogo demo/mestre no projeto novo: ligas, times, logos das ligas, escudos dos times, fotos de jogadores sem fundo e enquadradas, e produtos — de forma que uma loja nova criada a partir dele já nasça com o catálogo completo.

## Fontes conhecidas
- Fotos de jogadores: álbum do Google Fotos "Fotos Jogadores Katalogo Hub" compartilhado pelo Thiago (originais, com fundo, sem corte). Identificação do time pelo escudo/cores/patrocinador na camisa; lista numerada para revisão, perguntar só nos duvidosos.
- Escudos: pasta "Manto Dez - Escudos" no Google Drive do Thiago tem 48 PNGs — é só parte do acervo, faltam muitos times e as logos das ligas.
- Teste de corte aprovado como direção: fundo removido, jogador centralizado, canvas 1000x1250; fotos com outro jogador encostado vão para folha de revisão.

## Primeiro passo (reportar antes de executar em massa)
1. Mapear no código/banco como o catálogo mestre funciona: tabelas, flags (eh_catalogo_mestre, usa_catalogo_mestre, catalogo_mestre_id), como uma loja nova herda ligas/times/produtos/fotos.
2. Inventário do que o mestre precisa ter: quantas ligas, quantos times, quantos produtos — pela estrutura do código, seeds antigos, landing e fornecedor.
3. Plano de reconstrução em lote: de onde vêm logos faltantes, como as fotos de jogadores entram (R2), e como provar que uma loja nova nasce completa.
4. Como o Thiago acessa o painel administrador do catálogo mestre no projeto novo (a conta antiga era do banco perdido; login atual falha).

Não focar na Manto Dez nesta tarefa.

## Correção adicional do Thiago (2026-12-14 17:03)
Era para copiar tudo exatamente como funcionava antes, a partir do repositório catalogo-demo. O repositório é o mesmo; o que mudou foi o projeto Supabase. Código, painel, catálogo e estrutura foram preservados/recriados, mas os dados e arquivos do catálogo mestre não vieram. Não inventar demo fictícia como substituta: reconstruir o mestre fiel ao comportamento descrito no código.

Mapa já confirmado no schema:
- `ligas`: nome, icone_url (logo da liga), foto_atleta_url (foto do jogador da liga), ordem, loja_id.
- `subligas`: liga_nome, nome, icone_url, ordem, loja_id.
- `teams`: nome, sigla, cor, imagem_url (foto do jogador do time), escudo_url, liga, subliga, continente, loja_id.
- `products` + `product_images`: produtos do mestre herdados pelas lojas com usa_catalogo_mestre.
- `lojas`: eh_catalogo_mestre, usa_catalogo_mestre, catalogo_mestre_id.
