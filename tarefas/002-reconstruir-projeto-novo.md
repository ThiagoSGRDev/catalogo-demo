# Tarefa 002 — Reconstruir o Katalogo do zero em projeto novo (substitui o resgate da tarefa 001)

## Decisão do Thiago (2026-12-13)
- As fotos podem ser pegas de novo no site do fornecedor.
- O cadastro da Manto Dez não é importante: ele refaz.
- Logo, **não vale resgatar nada do projeto travado**: nem fotos, nem banco. Sem ticket, sem esperar, sem pagar Supabase.

## Contexto
- Projeto Supabase atual (`qqoepslbisxpswabrkqe`) travado há quase 2 meses: storage 2.127 MB contra cota de 1.024 MB, tudo responde HTTP 402 `exceed_storage_size_quota`, inclusive REST/Auth/Edge Functions. Inventário completo em `relatorios/001-fotos-r2.md` (PR #4).
- O código já tem tudo para reconstruir: migrations em `supabase/migrations/`, 10 Edge Functions em `supabase/functions/`, e o upload novo para R2 no PR #4 (branch `claude/tarefa-001-fotos-r2`, reaproveitado de `fotos-painel-r2`, com validação reforçada).
- Bucket R2 `katalogo-fotos` já existe (vazio) e `fotos.katalogohub.com` já resolve.

## Objetivo
Katalogo no ar de novo, em projeto Supabase gratuito novo, com fotos morando no R2 desde o primeiro upload — para nunca mais travar por storage.

## O que fazer
1. **Projeto novo**: criar projeto Supabase gratuito novo (Thiago cria na conta dele se o conector não permitir; guiar passo a passo). Aplicar todas as migrations do repo e conferir tabelas, RLS e RPCs.
2. **Edge Functions**: implantar as funções do repo no projeto novo, com os segredos configurados (Mercado Pago/InfinitePay/Asaas, R2 `R2_ACCOUNT_ID`/`R2_ACCESS_KEY_ID`/`R2_SECRET_ACCESS_KEY`/`R2_BUCKET`, e-mail). Segredos só em ambiente/painel, nunca em chat ou commit. A chave que estava dentro da URL do cron `reimport-fotos` do projeto velho **não** deve ser reutilizada.
3. **Fotos só no R2**: mergear o PR #4 (após revisão) e garantir que nenhum caminho de upload grave no storage do Supabase. Upload com compressão/WebP e limite de tamanho já reforçados no PR. Configurar `sync_config.r2_public_url` para `https://fotos.katalogohub.com`.
4. **Apontar o site**: trocar URL/chave pública do Supabase no código e nas variáveis da Vercel para o projeto novo; conferir domínios `katalogohub.com`, `www` e subdomínios de loja.
5. **Prova ponta a ponta**: cadastrar loja de teste, subir foto de produto (cai no R2 e carrega pelo domínio de fotos), catálogo público abrindo, pedido pelo WhatsApp montado, e checkout de assinatura em modo teste. Storage do Supabase novo em zero.
6. **Projeto velho**: deixar travado como está; não apagar ainda (se um dia destravar, é bônus). Registrar no relatório o que se perdeu de propósito: fotos antigas e cadastros antigos.

## Regras
- Nenhuma mensalidade nova. Se algo exigir plano pago, parar e reportar.
- Não tentar resgatar dados do projeto travado — decisão fechada.
- Segredos nunca em chat, commit ou relatório.

## Entrega
Relatório em `relatorios/002-reconstruir-projeto-novo.md`: projeto novo criado, migrations/funções aplicadas, PR #4 mergeado ou não, prova ponta a ponta com links, e o que falta para o Thiago recadastrar a Manto Dez e começar a vender.
