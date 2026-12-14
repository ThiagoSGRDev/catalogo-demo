# Tarefa 002 — Reconstruir em projeto Supabase novo (parcial, 14/12/2026)

Estado: **em andamento**. Projeto novo `uxwmcmovsgtghqhqdalq` (organização `katalogohub`, sa-east-1, saudável): banco reaplicado e as 15 Edge Functions no ar (versão 1, ACTIVE, confirmado por `list_edge_functions`). Nenhuma função foi invocada (sem segredos). Faltam: segredos (Thiago), troca de URL/chave no site (aguarda OK do Thiago) e prova ponta a ponta. Vercel e código não foram tocados.

## 1. Premissa da tarefa que não se confirmou
- O repositório tinha **1 migration** (`cancelamento_assinatura`, 23 linhas), sem nenhum `CREATE TABLE`. O código usa 27 tabelas e ~20 RPCs.
- Com autorização do Thiago ("só a estrutura"), o esquema foi reconstruído a partir do **catálogo do projeto antigo** (somente DDL: tabelas, colunas, índices, RLS, funções, triggers, grants). **Nenhuma linha de dados, foto ou objeto de Storage foi lida.**
- 4 funções chamadas pelo código não existiam no repo: `criar-assinatura`, `calcular-frete`, `importar-produto`, `reimportar-fotos`. Só o **código** foi recuperado do projeto antigo e salvo em `supabase/functions/`. `importar-produto` e `reimportar-fotos` gravavam no Storage do Supabase; foram **adaptadas para o R2** (módulo `r2.ts`, mesma lógica do `r2-upload`).

## 2. Projeto novo
| Item | Valor |
|---|---|
| Organização | `katalogohub` (`mjjdpvqvigsjkgabcvmh`), criada pelo Thiago |
| Nome / ref | `katalogohub` / `uxwmcmovsgtghqhqdalq` |
| Região / status | sa-east-1, `ACTIVE_HEALTHY`, Postgres 17 |
| URL da API (a usar na troca) | `https://uxwmcmovsgtghqhqdalq.supabase.co` |
| Storage | 0 objetos |

**Abandonados (não usar, não excluir, nada alterado):**
- `qqoepslbisxpswabrkqe`: projeto original, travado (HTTP 402; restrição da organização antiga por média do período).
- `fggftrbtseydecnmywvo`: primeira tentativa de projeto novo, na mesma organização antiga e portanto sujeita à mesma restrição. Substituído pelo projeto acima.
- Organização antiga `jvcvniutghrugctrkynp`. Após a reautorização, o conector só enxerga a organização nova.

## 3. Migrations (ordem corrigida)
| Arquivo | Conteúdo |
|---|---|
| `20261001000000_schema_base_tabelas.sql` | 27 tabelas, PK/UNIQUE/CHECK, FKs, 31 índices, identity em `pedidos.numero` e `tentativas_cadastro.id` |
| `20261001000100_schema_funcoes_rls.sql` | 31 funções/RPCs, 9 triggers, RLS nas 27 tabelas, 58 policies |
| `20261001000200_grants.sql` | revoga execução de funções internas (ex.: `pedido_confirmar_pago`) para anon/authenticated e replica grants estreitos de `lojas`, `carrinhos_abandonados`, `loja_infinitepay`, `loja_custos` |
| `20261001000300_sync_config_r2.sql` | `sync_config` mínima (só service role) com `r2_public_url = https://fotos.katalogohub.com`, lida por `r2-upload`, `importar-produto` e `reimportar-fotos` |
| `20261019120000_cancelamento_assinatura.sql` | existente; agora roda depois das bases; cria o cron `expirar-acessos-cancelados` (no projeto novo foi aplicado com `create extension if not exists pg_cron` antes; o arquivo do repo não foi alterado) |

As 5 migrations foram reaplicadas, em ordem, no projeto novo (todas com sucesso; projeto vazio antes: 0 tabelas, sem `pg_cron`).

Verificado no projeto novo (SQL de contagem): 28 tabelas (27 + `sync_config`), 0 sem RLS, 58 policies, 32 funções, 9 triggers, 1 cron, `r2_public_url = https://fotos.katalogohub.com`, Storage 0 objetos. `anon` não lê `sync_config` e não executa `pedido_confirmar_pago`.

Advisors de segurança do projeto novo:
- INFO `rls_enabled_no_policy` em `mp_contas`, `mp_oauth_states`, `sync_config`: intencional (só service role).
- WARN de funções `SECURITY DEFINER` executáveis por `anon` (8) e `authenticated` (15): são os RPCs públicos da vitrine e do painel, iguais ao projeto antigo. Revisar um a um é recomendável, mas não bloqueia.
- Sem alerta de `search_path` mutável.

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
2. Reapontar webhooks e redirect OAuth para `https://uxwmcmovsgtghqhqdalq.supabase.co/functions/v1/<função>`: Asaas (`asaas-webhook`), Mercado Pago (`mp-webhook` e redirect OAuth `mp-conectar`) e InfinitePay (`infinitepay-webhook`; o link é gerado pelo `checkout`, então se atualiza sozinho).
3. Trocar URL/chave pública do Supabase no código (10 ocorrências) e nas variáveis da Vercel; conferir domínios `katalogohub.com`, `www` e subdomínios. **Só com OK do Thiago, depois dos segredos.**
4. Prova ponta a ponta (loja de teste, foto no R2, catálogo, pedido WhatsApp, checkout em teste, Storage do Supabase = 0).
5. PR #4 (R2) e este PR: revisão e merge são do Thiago.

## Correção: CEP de origem do frete por loja (calcular-frete)

- **Premissa corrigida:** não existia CEP de origem por loja no banco nem no painel (só `store_settings.cep_motoboy_inicio/fim` e `uf_local`, que são da entrega por motoboy). A função usava só o segredo global `SUPERFRETE_CEP_ORIGEM`.
- **Criado:** tabela `loja_frete_origem(loja_id, cep_origem 8 dígitos, updated_at)` com RLS só para o dono da loja e sem acesso anônimo (`store_settings` é de leitura pública; o CEP do lojista pode ser o do endereço dele). Migration `20261214000000_loja_frete_origem.sql`, aplicada no projeto novo.
- **calcular-frete:** recebe `lojaSlug`, lê o CEP da loja com service role; se a loja não tem CEP (ou falha a consulta), usa `SUPERFRETE_CEP_ORIGEM` como reserva; sem nenhum dos dois, responde `disponivel:false`. A resposta inclui `origemCep: 'loja' | 'reserva'`.
- **Quem envia `lojaSlug`:** `checkout` (cálculo no servidor), `catalogo-template.html`, `loja/katalogo-hub/index.html`.
- **Painel:** campo "CEP de origem do frete" em Preços (`dashboard/index.html`); em branco apaga o CEP da loja e volta a usar a reserva.
- **Implantado:** `calcular-frete` (v19) e `checkout` (v18) no projeto `uxwmcmovsgtghqhqdalq`. HTML do painel/catálogo só no PR (não publicado na Vercel).
- **Não testado:** nenhuma chamada real (sem `SUPERFRETE_TOKEN` configurado) e o campo do painel não foi exercitado no navegador.
