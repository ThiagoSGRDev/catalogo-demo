# Tarefa 001 — Fotos fora do Supabase: migrar storage para Cloudflare R2 e destravar o projeto

## Contexto
- O Katalogo Hub (www.katalogohub.com) está fora do ar há quase 2 meses porque o **storage do Supabase estourou a cota do plano gratuito por causa das fotos** dos produtos. Esperar o ciclo virar não restabeleceu.
- Thiago decidiu: **pagar o Supabase sem ter assinantes está fora de cogitação.** A solução não pode depender de mensalidade.
- Auditoria da Muse em 2026-12-13: o Supabase é usado para banco (migrations + RPCs), Auth e 10 Edge Functions (checkout, webhooks Mercado Pago/InfinitePay/Asaas, assinatura, domínio, boas-vindas). **Isso fica como está** — migrar banco/login/pagamento está fora do escopo.
- A mesma auditoria **não encontrou nenhuma linha de R2 no repositório**: uma tentativa anterior de migrar as fotos para o R2 nunca chegou à main. As fotos seguem no storage do Supabase ocupando a cota.

## Objetivo
Tirar as fotos do Supabase de vez, liberar a cota de storage e voltar o Katalogo ao ar no plano gratuito.

## O que fazer
1. **Inventário**: listar buckets/objetos do storage do Supabase, tamanho total e onde os endereços das fotos são referenciados (tabelas/colunas e código). Reportar antes de mover qualquer coisa.
2. **Destino R2**: bucket no Cloudflare R2 (10 GB gratuitos, egress gratuito), com domínio público próprio para as fotos (ex.: fotos.katalogohub.com) e cache longo. Credenciais só em secrets/variáveis de ambiente — nunca no código nem em chat.
3. **Migração**: copiar todas as fotos para o R2 preservando o caminho/nome, conferir contagem e tamanho (e amostragem de abertura) dos dois lados.
4. **Troca de endereços**: atualizar as referências no banco e no código para os novos links do R2. Upload de foto nova (painel do lojista e scripts de lote) passa a gravar direto no R2 — nenhum caminho novo pode voltar a gravar no storage do Supabase.
5. **Compressão na entrada**: foto nova é convertida/comprimida (WebP, largura máxima adequada ao catálogo) antes de subir. Foto de celular de 3–5 MB não pode entrar crua.
6. **Liberação da cota**: só depois de 3 e 4 conferidos, apagar os objetos do storage do Supabase e confirmar no painel que o uso caiu abaixo da cota e o projeto destravou. Se o projeto não destravar mesmo com a cota liberada, reportar o status exato em vez de insistir.
7. **Prova**: catálogo da Manto Dez no ar com fotos carregando do R2, upload de uma foto de teste pelo painel funcionando e caindo no R2, e uso de storage do Supabase próximo de zero.

## Regras
- Não apagar nada do Supabase antes da cópia conferida e dos endereços trocados.
- Não mexer em banco (além das colunas de endereço de foto), Auth, Edge Functions ou pagamento.
- Nenhuma mensalidade nova pode ser contratada. Se algo exigir cartão/plano pago, parar e reportar.
- Chaves e segredos nunca em chat, commit ou relatório.

## Entrega
Relatório em `relatorios/001-fotos-r2.md`: inventário, o que foi movido (contagem/tamanho), onde os endereços mudaram, prova do catálogo no ar e do storage liberado, e o que ficou pendente.
