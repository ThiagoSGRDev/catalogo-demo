-- Loja de demonstração (slug "katalogohub"), usada pela landing-vendas.html.
-- Seed manual: NÃO roda sozinho. Já aplicado no projeto uxwmcmovsgtghqhqdalq.
-- Pré-requisito: um usuário dono em auth.users (sem login humano; senha aleatória descartada).
-- Fotos: supabase/seeds/demo-fotos/p1..p6.webp, enviadas via Edge Function r2-upload
--   (?bucket=produtos&path={loja_id}/demo-N.webp) e servidas por fotos.katalogohub.com.
-- Nomes de times/produtos são fictícios (sem marcas reais).
do $$
declare
  v_uid  uuid := '<UUID_DO_USUARIO_DONO>';
  v_loja uuid := gen_random_uuid();
  v_t1 uuid := gen_random_uuid(); v_t2 uuid := gen_random_uuid(); v_t3 uuid := gen_random_uuid();
begin
  insert into lojas (id, user_id, nome, slug, status, ativa, usa_catalogo_mestre, trial_expira_em)
  values (v_loja, v_uid, 'Katalogo Hub Demo', 'katalogohub', 'ativo', true, false, null);
  insert into loja_usuarios (user_id, loja_id, papel) values (v_uid, v_loja, 'admin');
  insert into store_settings (loja_id, modo, cor_primaria, cor_primaria_clara, cor_painel)
  values (v_loja, 'dark', '#35FFC0', '#22D3A8', '#35FFC0');
  insert into teams (id, nome, sigla, cor, liga, loja_id) values
    (v_t1,'Time Exemplo Verde','TEV','#14A06E','Demonstração',v_loja),
    (v_t2,'Time Exemplo Azul','TEA','#1E50C8','Demonstração',v_loja),
    (v_t3,'Time Exemplo Rosa','TER','#DC3C8C','Demonstração',v_loja);
  insert into products (id, team_id, loja_id, tipo, titulo, subtitulo, preco, tamanhos, disponivel, preco_manual, destaque, lancamento) values
    ('demo-verde-1', v_t1, v_loja, 'Torcedor', 'Camisa Verde 24/25', 'Modelo Torcedor', 149.90, array['P','M','G','GG'], true, true, true, true),
    ('demo-verde-2', v_t1, v_loja, 'Jogador',  'Camisa Verde Jogador', 'Modelo Jogador', 189.90, array['P','M','G','GG'], true, true, false, false),
    ('demo-azul-1',  v_t2, v_loja, 'Torcedor', 'Camisa Azul 24/25', 'Modelo Torcedor', 149.90, array['P','M','G','GG'], true, true, true, false),
    ('demo-azul-2',  v_t2, v_loja, 'Retrô',    'Camisa Azul Retrô', 'Edição Retrô', 169.90, array['M','G','GG'], true, true, false, false),
    ('demo-rosa-1',  v_t3, v_loja, 'Torcedor', 'Camisa Rosa 24/25', 'Modelo Torcedor', 149.90, array['P','M','G'], true, true, false, true),
    ('demo-rosa-2',  v_t3, v_loja, 'Retrô',    'Camisa Rosa Retrô', 'Edição Retrô', 169.90, array['P','M','G','GG'], true, true, false, false);
  insert into product_images (product_id, url, ordem, loja_id)
  select v.pid, 'https://fotos.katalogohub.com/produtos/'||v_loja||'/demo-'||v.n||'.webp', 0, v_loja
  from (values (1,'demo-verde-1'),(2,'demo-verde-2'),(3,'demo-azul-1'),(4,'demo-azul-2'),(5,'demo-rosa-1'),(6,'demo-rosa-2')) v(n,pid);
end $$;
