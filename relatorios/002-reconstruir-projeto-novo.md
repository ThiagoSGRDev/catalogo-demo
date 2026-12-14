# Tarefa 002 — Reconstruir em projeto Supabase novo (parcial, 14/12/2026)

Estado: **em andamento**. Banco do projeto novo pronto; faltam funções, segredos, R2, troca no site e prova ponta a ponta.

## 1. Premissa da tarefa que não se confirmou
- O repositório tinha **1 migration** (`cancelamento_assinatura`, 23 linhas), sem nenhum `CREATE TABLE`. O código usa 27 tabelas e ~20 RPCs.
- Com autorização do Thiago ("só a estrutura"), o esquema foi reconstruído a partir do **catálogo do projeto antigo** (somente DDL: tabelas, colunas, índices, RLS, funções, triggers, grants). **Nenhuma linha de dados, foto ou objeto de Storage foi lida.**
- 4 funções chamadas pelo código não existem no repo: `criar-assinatura`, `calcular-frete`, `importar-produto`, `reimportar-fotos` (ainda não recuperadas).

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
| `20261019120000_cancelamento_assinatura.sql` | existente; agora roda depois das bases; cria o cron `expirar-acessos-cancelados` |

Verificado no projeto novo (SQL de contagem): 27 tabelas, 0 sem RLS, 58 policies, 32 funções, 9 triggers, 1 cron.

## 4. Decisões que mudam comportamento
- **Defaults de `loja_id` removidos.** No antigo, 8 tabelas tinham default = loja-mestre Manto Dez (`6313e64a-…`). No projeto novo essa linha não existe; o default quebraria a FK. Todo insert precisa informar `loja_id` (o painel já informa; conferir no teste ponta a ponta).
- **Não recriado de propósito:** `sync_*`, `migracao_r2_*`, `reimport_claim`, `orfaos_importado` e os crons correspondentes (maquinário do projeto travado). A chave que estava na URL do cron `reimport-fotos` **não foi copiada nem reutilizada**.
- `mp_contas` e `mp_oauth_states` ficam com RLS e sem policy (acesso só por service role), igual ao antigo.
- Política de Storage de INSERT não recriada: fotos só vão para o R2.

## 5. O que se perde de propósito
- Todas as fotos do projeto antigo (2,1 GB) e todos os cadastros (lojas, produtos, pedidos, assinaturas, usuários de auth). O projeto antigo fica travado, sem exclusão.
- Manto Dez precisa ser recadastrada do zero (conta, loja, produtos, fotos do fornecedor).

## 6. Pendente
1. Deploy das Edge Functions no projeto novo (10 do repo + `r2-upload` do PR #4 + 4 a recuperar).
2. Segredos (somente Thiago, no painel do Supabase): `MP_CLIENT_ID`, `MP_CLIENT_SECRET`, `ASAAS_API_KEY`, `ASAAS_AMBIENTE`, `ASAAS_WEBHOOK_TOKEN`, `RESEND_API_KEY`, `EMAIL_FROM`, `ALERTA_EMAIL`, `META_*` (opcional), `VERCEL_TOKEN/PROJECT_ID/TEAM_ID` (domínios), `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`. Nunca no chat, commit ou relatório.
3. `sync_config.r2_public_url` = `https://fotos.katalogohub.com` (a tabela não foi recriada; confirmar se `r2-upload` ainda lê dela).
4. Trocar URL/chave pública do Supabase no código (10 ocorrências) e nas variáveis da Vercel; conferir domínios.
5. Prova ponta a ponta (loja de teste, foto no R2, catálogo, pedido WhatsApp, checkout em teste, Storage do Supabase = 0).
6. PR #4 (R2): revisão e merge são do Thiago.
