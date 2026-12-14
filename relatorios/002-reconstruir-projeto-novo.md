# Tarefa 002 — Reconstruir em projeto Supabase novo (parcial, 14/12/2026)

Estado: **em andamento**. Banco e as 15 Edge Functions estão no projeto novo. Faltam: segredos (Thiago), troca de URL/chave no site (aguarda OK do Thiago) e prova ponta a ponta.

## 1. Premissa da tarefa que não se confirmou
- O repositório tinha **1 migration** (`cancelamento_assinatura`, 23 linhas), sem nenhum `CREATE TABLE`. O código usa 27 tabelas e ~20 RPCs.
- Com autorização do Thiago ("só a estrutura"), o esquema foi reconstruído a partir do **catálogo do projeto antigo** (somente DDL: tabelas, colunas, índices, RLS, funções, triggers, grants). **Nenhuma linha de dados, foto ou objeto de Storage foi lida.**
- 4 funções chamadas pelo código não existiam no repo: `criar-assinatura`, `calcular-frete`, `importar-produto`, `reimportar-fotos`. Só o **código** foi recuperado do projeto antigo e salvo em `supabase/functions/`. `importar-produto` e `reimportar-fotos` gravavam no Storage do Supabase; foram **adaptadas para o R2** (módulo `r2.ts`, mesma lógica do `r2-upload`).

## 2. Projeto novo
| Item | Valor |
|---|---|
| Nome / ref | `katalogohub` / `fggftrbtseydecnmywvo` |
| Região | sa-east-1 (mesma do antigo) |
| Plano | free, sem cobrança (criado sem formulário de custo) |
| Storage | 0 objetos |

## 3. Migrations (ordem corrigida)
| Arquivo | Conteúdo |
|---|---|
| `20261001000000_schema_base_tabelas.sql` | 27 tabelas, PK/UNIQUE/CHECK, FKs, 31 índices, identity em `pedidos.numero` e `tentativas_cadastro.id` |
| `20261001000100_schema_funcoes_rls.sql` | 31 funções/RPCs, 9 triggers, RLS nas 27 tabelas, 58 policies |
| `20261001000200_grants.sql` | revoga execução de funções internas (ex.: `pedido_confirmar_pago`) para anon/authenticated e replica grants estreitos de `lojas`, `carrinhos_abandonados`, `loja_infinitepay`, `loja_custos` |
| `20261001000300_sync_config_r2.sql` | `sync_config` mínima (só service role) com `r2_public_url = https://fotos.katalogohub.com`, lida por `r2-upload`, `importar-produto` e `reimportar-fotos` |
| `20261019120000_cancelamento_assinatura.sql` | existente; agora roda depois das bases; cria o cron `expirar-acessos-cancelados` (no projeto novo foi aplicado com `create extension if not exists pg_cron` antes; o arquivo do repo não foi alterado) |

Verificado no projeto novo (SQL de contagem): 27 tabelas, 0 sem RLS, 58 policies, 32 funções, 9 triggers, 1 cron.

## 4. Decisões que mudam comportamento
- **Defaults de `loja_id` removidos.** No antigo, 8 tabelas tinham default = loja-mestre Manto Dez (`6313e64a-…`). No projeto novo essa linha não existe; o default quebraria a FK. Todo insert precisa informar `loja_id` (o painel já informa; conferir no teste ponta a ponta).
- **Não recriado de propósito:** `sync_*`, `migracao_r2_*`, `reimport_claim`, `orfaos_importado` e os crons correspondentes (maquinário do projeto travado). A chave que estava na URL do cron `reimport-fotos` **não foi copiada nem reutilizada**.
- `mp_contas` e `mp_oauth_states` ficam com RLS e sem policy (acesso só por service role), igual ao antigo.
- Política de Storage de INSERT não recriada: fotos só vão para o R2.

## 5. O que se perde de propósito
- Todas as fotos do projeto antigo (2,1 GB) e todos os cadastros (lojas, produtos, pedidos, assinaturas, usuários de auth). O projeto antigo fica travado, sem exclusão.
- Manto Dez precisa ser recadastrada do zero (conta, loja, produtos, fotos do fornecedor).

## 6. Edge Functions no projeto novo (15, todas ACTIVE)
| Função | verify_jwt | Origem |
|---|---|---|
| asaas-webhook, checkout, criar-assinatura, dominio, infinitepay-webhook, mp-conectar, mp-webhook | false | repo / recuperada |
| calcular-frete, cancelar-assinatura, enviar-boas-vindas, importar-produto, mudar-plano, r2-upload, reimportar-fotos, renovar-assinatura | true | repo / recuperada / PR #4 |

- Os deploys foram feitos por transcrição do código; alguns comentários de cabeçalho foram encurtados. A lógica é a do repo.
- `criar-assinatura` e `calcular-frete` ainda dizem "Manto Hub" (descrição da assinatura no Asaas e User-Agent do SuperFrete). Código recuperado mantido como estava; decidir se renomeia para Katalogo Hub.
- Fotos só no R2: `r2-upload`, `importar-produto` e `reimportar-fotos` gravam em R2. O Storage do Supabase do projeto novo continua com 0 objetos.
- Sem os segredos `R2_*` as três funções de foto respondem "Armazenamento de fotos não configurado".

## 7. Pendente
1. Segredos (somente Thiago, no painel do Supabase do projeto novo): `MP_CLIENT_ID`, `MP_CLIENT_SECRET`, `ASAAS_API_KEY`, `ASAAS_AMBIENTE`, `ASAAS_WEBHOOK_TOKEN` (novo; o mesmo no painel do Asaas), `RESEND_API_KEY`, `EMAIL_FROM`, `ALERTA_EMAIL`, `META_*` (opcional), `VERCEL_TOKEN/PROJECT_ID/TEAM_ID` (domínios), `SUPERFRETE_TOKEN`, `SUPERFRETE_CEP_ORIGEM`, `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`. Nunca no chat, commit ou relatório.
2. Reapontar webhooks e redirect OAuth para o projeto novo: Asaas, Mercado Pago (`mp-conectar`) e InfinitePay.
3. Trocar URL/chave pública do Supabase no código (10 ocorrências) e nas variáveis da Vercel; conferir domínios `katalogohub.com`, `www` e subdomínios. **Só com OK do Thiago, depois dos segredos.**
4. Prova ponta a ponta (loja de teste, foto no R2, catálogo, pedido WhatsApp, checkout em teste, Storage do Supabase = 0).
5. PR #4 (R2) e este PR: revisão e merge são do Thiago.
