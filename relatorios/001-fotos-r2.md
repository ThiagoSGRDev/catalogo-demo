# Relatório 001 — Fotos no Cloudflare R2 e destravar o Supabase

**Status: BLOQUEADO nos passos 3 a 7.** Inventário e diagnóstico feitos; código do passo 4/5 pronto no branch local (não implantado); nada foi movido, trocado ou apagado.

## 1. Por que travou (fato, medido)
- Projeto do código: `qqoepslbisxpswabrkqe` (catalogo-demo). O painel do Supabase diz `ACTIVE_HEALTHY`, mas **qualquer foto pública responde HTTP 402**: `Service for this project is restricted ... exceed_storage_size_quota`.
- Consequência: **não dá para ler os arquivos do Storage** (nem pela URL pública), então a cópia para o R2 não roda. O banco (SQL) responde normalmente.
- Apagar para destravar não resolve e fere a regra da tarefa:
  | | MB |
  |---|---:|
  | Uso total hoje | 2.126,6 |
  | Cota do plano gratuito (1 GB) | 1.024 |
  | Referenciado pelo catálogo (produtos 1.240,1 + escudos/banners 165,9) | 1.406,0 |
  | Órfão em `produtos` (sem linha no banco) | 720,7 |
  Mesmo apagando **todos** os órfãos sobram ~1.406 MB, acima da cota. Só a migração real baixa o uso abaixo de 1 GB.
- Não tenho como gravar no R2: sem chave S3 na sessão; o conector da Cloudflare só gerencia buckets, não envia objetos.

## 2. Inventário
| Bucket | Objetos | MB |
|---|---:|---:|
| produtos | 11.685 | 1.960,7 |
| escudos | 578 | 132,6 |
| banners | 9 | 33,3 |
| **Total** | **12.272** | **2.126,6** |

Endereços de foto no banco (todos `.../storage/v1/object/public/...`; nenhum aponta para o R2):
| Tabela.coluna | Linhas | No Supabase |
|---|---:|---:|
| product_images.url | 6.283 | 6.283 |
| teams.escudo_url / imagem_url | 354 | 236 / 235 |
| ligas.icone_url | 27 | 27 |
| hero_banners.url | 2 | 2 |
| store_settings.logo_url | 7 | 5 |
| loja_produtos_imagens, subligas | 0 | 0 |

- Arquivos referenciados em `produtos`: 6.280 distintos (1.240,1 MB). Órfãos: 5.405 em produtos (720,7 MB) e 177 em escudos.
- Tabelas de backup/sincronização também guardam URLs (`_backup_*`, `sync_fotos*`, `migracao_r2`, `fila_migracao_imagens`, `sync_itens`): não são exibidas ao cliente; ficam para decidir depois.
- No código: todos os envios do painel estão em `dashboard/index.html`. Nenhuma outra página do repositório grava no Storage.
- **Fora do repositório, implantadas no Supabase e candidatas a gravar no Storage** (não li o código de todas): `reimportar-fotos`, `reimportar-fotos-job`, `fotos-storage`, `fotos-fundo-branco`, `importar-produto`, `sync-fornecedores`, `migrar-imagens`, `mic-sync-tmp`. A tarefa proíbe mexer em Edge Functions: ficam como pendência (ver §7).
- Política do Storage: `authenticated` ainda tem INSERT/UPDATE/DELETE em `produtos/banners/escudos`. Para garantir "nenhum caminho volta a gravar no Supabase" seria preciso remover o INSERT (mudança de banco, não aplicada).

## 3. R2 hoje
- Bucket `katalogo-fotos` existe (criado em 04/11/2026). `sync_config.r2_public_url = https://fotos.katalogohub.com`.
- A foto de exemplo `produtos/<loja>/sao-paulo-torcedor-2-....webp` em `fotos.katalogohub.com` dá **404**: nada foi copiado.
- Não verifiquei se as chaves `R2_*` estão nos segredos das Edge Functions (segredo não é legível).

## 4. A tentativa anterior (branch `fotos-painel-r2`)
**O que ela é:** 1 commit (`3d4c2b1`, 14/11/2026) em cima da `main` antiga; diverge da atual por 1 commit (o `4cc076e`, que só adiciona `tarefas/`). **Nunca teve PR.**

**O que existe no ar por causa dela (verificado):**
- Edge Function `r2-upload` v1 implantada, com o mesmo código do branch.
- Edge Function `migrar-r2` v2 + fila `migracao_r2` (6.702 itens: **6.699 pendentes, 3 em erro** "logo: aguardando CORS no R2") + cron `migracao-r2` ativo a cada minuto. Modo `teste`, trava de apagar `nao`. **Zero itens migrados** (`url_nova` nula em todos).

**Reaproveitado (estava certo):** a função `r2-upload` (login obrigatório, loja vem do token e não de parâmetro, caminho preso à pasta da loja, tipos permitidos, não sobrescreve sem `upsert`); a camada `fotosR2` no painel imitando a API do Storage (troca de 1 linha por chamada); o reconhecimento de links R2 e Storage antigo na remoção; o reforço de leitura da logo sem CORS. Foi aplicado sem conflito sobre a `main` atual.

**Corrigido por mim:** a função aceitava até 8 MB e confiava no `Content-Type` do cliente. Agora (`validar.ts`): produtos/escudos até 2 MB (foto crua de celular de 3–5 MB é recusada), confere os bytes iniciais contra o tipo declarado, vídeo só em banners.

**Por que não entrou (separando fato de hipótese):**
- Fato: o branch nunca virou PR. Ele cobre só o **upload novo**; não migra as 12.272 existentes nem troca endereços, então a cota não baixaria mesmo mergeado. O painel em produção (`main`) continua gravando no Supabase.
- Fato: o outro caminho (`migrar-r2`) depende de ler o Storage, que hoje devolve 402.
- Hipótese (não dá para provar pelo Git): ficou esperando o teste de CORS do R2, que é o erro registrado nos 3 itens da fila.

## 5. Entregue (local, branch `claude/tarefa-001-fotos-r2`, sem commit)
- `dashboard/index.html`, `catalogo-template.html`, `loja/katalogo-hub/index.html`: do branch antigo, reaplicados na `main`. Resta uma única chamada ao Storage antigo: a **remoção** de foto velha (não grava nada novo).
- `supabase/functions/r2-upload/{index.ts,validar.ts,validar.test.mjs}`.
- Testes: `node --experimental-strip-types --test supabase/functions/r2-upload/validar.test.mjs` → 3 passam. Scripts inline das 3 páginas passam em `node --check`.
- **Não implantei** a função nem publiquei o painel. Sem teste ponta a ponta: o projeto está restrito e eu não tenho chaves do R2.

## 6. Não feito (e por quê)
| Passo | Situação |
|---|---|
| 3 Migração | Bloqueado: Storage devolve 402 + sem credencial de escrita no R2 |
| 4 Trocar endereços no banco | Não feito (depende do 3). A função `migracao_r2_concluir` já troca por arquivo, depois de conferir o endereço público |
| 4 Scripts de lote | `publicar-lote.cjs` só lê/lista Storage; `reimportar-fotos.cjs` chama Edge Function fora do repo. Não alterados |
| 6 Apagar e destravar | Não feito (regra: só após cópia conferida) |
| 7 Prova | Não há: catálogo com fotos do R2 e uso do Storage perto de zero **não** foram demonstrados |

## 7. Decisões que dependem do Thiago
1. **Destravar leitura do Storage sem pagar.** Opções: (a) abrir ticket no suporte do Supabase pedindo liberação temporária para migrar (é o caminho mais limpo; não sei se aceitam); (b) autorizar um teste de apagar poucos órfãos pela API do Storage para ver se a restrição permite DELETE — só destrava se o total cair abaixo de 1 GB, o que os órfãos sozinhos não conseguem.
2. **Se a leitura não voltar:** só 2.880 dos 6.280 arquivos de produtos têm origem externa registrada (`sync_fotos_storage`), podendo ser rebaixados dos fornecedores. **3.400 arquivos (577,9 MB) não têm origem registrada** e se perderiam. Não recomendo seguir por esse caminho sem decisão explícita.
3. **Chaves R2** (ID e segredo S3) entregues por você só como segredo de ambiente, nunca no chat. Necessárias para uma cópia fora do Supabase, caso a leitura volte por outro meio.
4. **Autorizar** commit/push/PR do código e a implantação do `r2-upload` v2.
5. **Segurança:** o comando do cron `reimport-fotos` (inativo) guarda uma chave dentro da URL, legível por quem consulta `cron.job`. Recomendo trocar essa chave. Não a reproduzo aqui.

## 8. Sequência pronta para quando a leitura voltar
1. Implantar `r2-upload` v2; testar upload de foto de teste pelo painel (cai em `fotos.katalogohub.com`).
2. Rodar `migrar-r2` em modo `teste` (lote pequeno) e conferir contagem, tamanho e amostra de abertura dos dois lados.
3. Liberar o modo cheio; acompanhar `migracao_r2` até 0 pendentes.
4. Só então a trava `migracao_r2_apagar = sim` e confirmar no painel do Supabase que o uso caiu e o projeto destravou.
5. Remover o INSERT da política do Storage.

## 9. Testes de leitura/apagar (14/12/2026, pedidos pelo Thiago)
Chamadas só de leitura; **nada foi apagado nem copiado**.

| Caminho | Resultado |
|---|---|
| API REST, Auth, Storage (lista de buckets e objeto público) e Edge Functions, com a chave pública | **402** em todos, inclusive `rest/v1` e `auth/v1`: a trava está no portão do projeto, antes de olhar a chave |
| Edge Function lendo com service role (`migrar-r2`) | A função **nem inicia**: o cron do próprio projeto recebe 402 a cada minuto (últimas 8 respostas em `net._http_response`) |
| Service role direto no Storage | **Não testado com a chave** (não a tenho, e ela não deve vir pelo chat). Pelo padrão acima, o 402 independe da chave |
| Apagar órfãos pela API | Mesma trava (402): não funciona. **Nenhum órfão foi apagado** |
| Apagar/baixar pelo painel do Supabase (Studio) | **Não consegui testar** (sem sessão logada nem navegador aqui). Teste manual de 2 minutos abaixo |
| SQL (`execute_sql`, via API de gerenciamento) | Funciona, mas só enxerga metadados; não entrega o conteúdo dos arquivos |

Teste manual para o Thiago (painel do Supabase → Storage → `produtos`): (1) baixar uma foto; (2) apagar um arquivo órfão. Se **baixar** funcionar, dá para migrar pelo painel (sem Edge Function). Se **apagar** funcionar, vale conferir se o uso cai; lembre que só os 721 MB órfãos não bastam (restam ~1.406 MB).
Se nenhum dos dois funcionar: enviar o ticket em `relatorios/001-ticket-supabase.md`.
