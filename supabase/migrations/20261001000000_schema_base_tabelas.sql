-- Schema base do Katalogo Hub (estrutura apenas; nenhuma linha de dados).
-- Reconstruído em 14/12/2026 a partir do catálogo do Postgres do projeto antigo (somente DDL), conforme tarefa 002.
-- Fora desta migration: RLS/policies/funções/triggers (20261001000100), cron (20261019120000) e demais objetos.
-- Os defaults de loja_id que apontavam para a loja-mestre antiga (Manto Dez, 6313e64a-...) foram REMOVIDOS: no projeto novo essa linha não existe e o default quebraria a FK em silêncio. Todo insert deve informar loja_id.

create extension if not exists pgcrypto;
create extension if not exists "uuid-ossp";

create sequence if not exists public.eventos_id_seq;
create sequence if not exists public.store_settings_id_seq;

create table if not exists public.lojas (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  nome text not null,
  ativa boolean default true not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  eh_catalogo_mestre boolean default false not null,
  usa_catalogo_mestre boolean default true not null,
  user_id uuid,
  trial_expira_em timestamp with time zone default (now() + '3 days'::interval),
  status text default 'trial'::text,
  data_criacao timestamp with time zone default now(),
  marquee_liberado boolean default false not null,
  dominio_proprio text,
  dominio_status text,
  catalogo_mestre_id uuid,
  oferta_trial_dias integer,
  oferta_preco_mensal numeric(10,2),
  oferta_preco_trimestral numeric(10,2),
  oferta_preco_anual numeric(10,2)
);
create table if not exists public.assinaturas (
  id uuid default gen_random_uuid() not null,
  loja_id uuid not null,
  asaas_customer_id text,
  asaas_subscription_id text,
  status text default 'pending'::text not null,
  valor numeric default 30.00 not null,
  proximo_vencimento date,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  primeiro_pagamento_em timestamp with time zone,
  asaas_payment_id text,
  acesso_ate date,
  cancelamento_em timestamp with time zone,
  reembolsada_em timestamp with time zone
);
create table if not exists public.carrinhos_abandonados (
  id uuid default gen_random_uuid() not null,
  loja_id uuid not null,
  sessao text not null,
  cliente_nome text,
  cliente_whats text not null,
  itens jsonb default '[]'::jsonb not null,
  total numeric default 0 not null,
  status text default 'aberto'::text not null,
  contatado_em timestamp with time zone,
  criado_em timestamp with time zone default now() not null,
  atualizado_em timestamp with time zone default now() not null
);
create table if not exists public.categories (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  nome text not null,
  parent_id uuid,
  ordem integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  loja_id uuid
);
create table if not exists public.teams (
  id uuid default gen_random_uuid() not null,
  nome text not null,
  sigla text,
  cor text,
  imagem_url text,
  escudo_url text,
  category_id uuid,
  liga text,
  subliga text,
  continente text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  loja_id uuid
);
create table if not exists public.products (
  id text not null,
  team_id uuid not null,
  tipo text not null,
  titulo text not null,
  subtitulo text,
  preco numeric not null,
  tamanhos text[],
  descricao text,
  tags text[] default '{}'::text[] not null,
  disponivel boolean default true not null,
  destaque boolean default false not null,
  lancamento boolean default false not null,
  ordem_exibicao integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  loja_id uuid,
  preco_manual boolean default false not null,
  ja_personalizada boolean default false not null,
  preco_de numeric(10,2)
);
create table if not exists public.eventos (
  id bigint default nextval('public.eventos_id_seq'::regclass) not null,
  loja_id uuid not null,
  tipo text not null,
  produto_id text,
  criado_em timestamp with time zone default now() not null,
  origem text
);
create table if not exists public.hero_banners (
  id uuid default gen_random_uuid() not null,
  url text not null,
  ordem integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  loja_id uuid,
  dispositivo text default 'ambos'::text not null
);
create table if not exists public.ligas (
  id uuid default gen_random_uuid() not null,
  nome text not null,
  icone_url text,
  ordem integer default 99,
  created_at timestamp with time zone default now(),
  foto_atleta_url text,
  loja_id uuid
);
create table if not exists public.subligas (
  id uuid default gen_random_uuid() not null,
  liga_nome text not null,
  nome text not null,
  icone_url text,
  ordem integer default 99,
  created_at timestamp with time zone default now(),
  loja_id uuid
);
create table if not exists public.loja_checkout (
  loja_id uuid not null,
  ativo boolean default false not null,
  conectado boolean default false not null,
  mp_conta_nome text,
  aceita_pix boolean default true not null,
  aceita_cartao boolean default true not null,
  atualizado_em timestamp with time zone default now() not null,
  taxa_percentual numeric(5,4) default 0.01 not null,
  taxa_teto numeric(10,2) default 10 not null,
  isento_taxa boolean default false not null,
  isento_motivo text
);
create table if not exists public.loja_custos (
  loja_id uuid not null,
  chave text not null,
  custo numeric not null,
  atualizado_em timestamp with time zone default now() not null
);
create table if not exists public.loja_infinitepay (
  loja_id uuid not null,
  handle text not null,
  ativo boolean default true not null,
  atualizado_em timestamp with time zone default now() not null
);
create table if not exists public.loja_precos_customizados (
  loja_id uuid not null,
  product_id text not null,
  preco numeric,
  updated_at timestamp with time zone default now() not null,
  preco_de numeric(10,2)
);
create table if not exists public.loja_precos_por_tipo (
  loja_id uuid not null,
  tipo text not null,
  preco numeric not null,
  updated_at timestamp with time zone default now() not null,
  preco_de numeric(10,2)
);
create table if not exists public.loja_produtos_estoque (
  loja_id uuid not null,
  product_id text not null,
  tamanho text not null,
  quantidade integer default 0 not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.loja_produtos_imagens (
  id uuid default gen_random_uuid() not null,
  loja_id uuid not null,
  product_id text not null,
  url text not null,
  ordem integer default 0 not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.loja_produtos_ocultos (
  loja_id uuid not null,
  product_id text not null,
  criado_em timestamp with time zone default now() not null
);
create table if not exists public.loja_produtos_override (
  loja_id uuid not null,
  product_id text not null,
  titulo text,
  subtitulo text,
  descricao text,
  tamanhos text[],
  tags text[],
  destaque boolean,
  lancamento boolean,
  ordem_exibicao integer,
  ocultar_fotos_mestre boolean default false not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.loja_usuarios (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  loja_id uuid not null,
  papel text default 'admin'::text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.mp_contas (
  loja_id uuid not null,
  mp_user_id text,
  access_token text not null,
  refresh_token text,
  public_key text,
  expira_em timestamp with time zone,
  conectado_em timestamp with time zone default now() not null,
  atualizado_em timestamp with time zone default now() not null
);
create table if not exists public.mp_oauth_states (
  state text not null,
  loja_id uuid not null,
  criado_em timestamp with time zone default now() not null,
  code_verifier text
);
create table if not exists public.pedidos (
  id uuid default gen_random_uuid() not null,
  numero bigint not null,
  loja_id uuid not null,
  token_publico text default replace(((gen_random_uuid())::text || (gen_random_uuid())::text), '-'::text, ''::text) not null,
  origem text default 'checkout'::text not null,
  metodo text not null,
  status text default 'aguardando_pagamento'::text not null,
  status_entrega text default 'novo'::text not null,
  cliente_nome text not null,
  cliente_whats text,
  cliente_email text,
  endereco jsonb,
  itens jsonb not null,
  subtotal numeric(10,2) not null,
  frete_nome text,
  frete_valor numeric(10,2) default 0 not null,
  total numeric(10,2) not null,
  taxa_plataforma numeric(10,2) default 0 not null,
  mp_payment_id text,
  mp_preference_id text,
  mp_status_detalhe text,
  pix_copia_cola text,
  pix_qr_base64 text,
  pix_expira_em timestamp with time zone,
  link_pagamento text,
  estoque_baixado boolean default false not null,
  pago_em timestamp with time zone,
  criado_em timestamp with time zone default now() not null,
  atualizado_em timestamp with time zone default now() not null,
  desconto numeric(10,2) default 0 not null,
  desconto_detalhe jsonb,
  codigo_rastreio text,
  observacao text,
  acrescimo numeric default 0 not null,
  ip_slug text,
  ip_transaction_nsu text,
  ip_recibo text
);
create table if not exists public.product_images (
  id uuid default gen_random_uuid() not null,
  product_id text not null,
  url text not null,
  ordem integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  loja_id uuid
);
create table if not exists public.store_settings (
  id integer default nextval('public.store_settings_id_seq'::regclass) not null,
  modo text default 'dark'::text not null,
  cor_primaria text default '#00E5FF'::text not null,
  cor_primaria_clara text default '#7DF9FF'::text not null,
  updated_at timestamp with time zone default now() not null,
  preco_personalizacao numeric default 60 not null,
  preco_frete numeric default 15 not null,
  logo_url text,
  horario_atendimento text default 'Seg. à Sex. 09:00h às 18:00h'::text,
  telefone_contato text,
  email_contato text,
  payment_icons jsonb default '[]'::jsonb not null,
  preco_frete_outros_estados numeric default 24.90,
  uf_local text default 'SP'::text,
  frete_motoboy_descricao text default 'SP e região · 5-6 dias úteis'::text,
  preco_frete_sedex numeric default 39.90,
  loja_id uuid,
  texto_barra_superior text,
  texto_rodape_loop text,
  cep_motoboy_inicio text,
  cep_motoboy_fim text,
  instagram text,
  cor_painel text,
  usa_estoque boolean default false not null,
  estoque_alerta_limite integer default 2 not null,
  descricoes_por_tipo jsonb default '{}'::jsonb not null,
  texto_entrega text,
  imagem_barra_superior text,
  imagem_barra_rodape text,
  posicao_texto_barra_superior text default 'middle'::text,
  alinhamento_texto_barra_superior text default 'center'::text,
  imagem_texto_barra_superior text,
  texto_barra_x numeric,
  texto_barra_y numeric,
  texto_barra_escala numeric,
  desconto_quantidade jsonb default '[]'::jsonb not null,
  pague_leve jsonb,
  frete_gratis_acima numeric,
  pedido_minimo numeric,
  desconto_pix_pct numeric,
  acrescimo_cartao_pct numeric,
  acrescimo_tamanho jsonb default '{}'::jsonb not null,
  prazo_encomenda text,
  pagamentos_manuais jsonb default '[]'::jsonb not null,
  ordem_ligas jsonb default '[]'::jsonb not null,
  mostrar_novidades boolean default true not null,
  meta_pixel_id text,
  selos_confianca jsonb default '[]'::jsonb not null,
  mostrar_vendo_agora boolean default false not null,
  idioma text default 'pt'::text not null,
  moeda text default 'BRL'::text not null,
  bandeiras_padrao jsonb default '["mercadopago", "pix", "visa", "mastercard", "elo", "infinitepay"]'::jsonb not null,
  mostrar_destaques boolean default true not null
);
create table if not exists public.tentativas_cadastro (
  id bigint not null,
  chave text not null,
  criado_em timestamp with time zone default now() not null
);
create table if not exists public.trial_registros (
  id uuid default gen_random_uuid() not null,
  cpf_hash text not null,
  nome_norm text not null,
  user_id uuid not null,
  loja_id uuid,
  created_at timestamp with time zone default now() not null
);

alter table public.tentativas_cadastro alter column id add generated always as identity;
alter table public.pedidos alter column numero add generated always as identity;

-- Chaves primárias, únicas e checks
alter table public.assinaturas add constraint assinaturas_pkey PRIMARY KEY (id);
alter table public.carrinhos_abandonados add constraint carrinhos_abandonados_loja_id_sessao_key UNIQUE (loja_id, sessao);
alter table public.carrinhos_abandonados add constraint carrinhos_abandonados_pkey PRIMARY KEY (id);
alter table public.carrinhos_abandonados add constraint carrinhos_abandonados_status_check CHECK ((status = ANY (ARRAY['aberto'::text, 'contatado'::text, 'convertido'::text, 'descartado'::text])));
alter table public.categories add constraint categories_loja_slug_key UNIQUE (loja_id, slug);
alter table public.categories add constraint categories_pkey PRIMARY KEY (id);
alter table public.eventos add constraint eventos_origem_check CHECK (((origem IS NULL) OR (origem ~ '^[a-z0-9_-]{1,40}$'::text)));
alter table public.eventos add constraint eventos_pkey PRIMARY KEY (id);
alter table public.eventos add constraint eventos_tipo_check CHECK ((tipo = ANY (ARRAY['visita'::text, 'clique_whatsapp'::text, 'ver_produto'::text, 'site_visita'::text, 'site_teste'::text, 'site_whatsapp'::text, 'site_checkout'::text])));
alter table public.hero_banners add constraint hero_banners_dispositivo_check CHECK ((dispositivo = ANY (ARRAY['ambos'::text, 'mobile'::text, 'desktop'::text])));
alter table public.hero_banners add constraint hero_banners_pkey PRIMARY KEY (id);
alter table public.ligas add constraint ligas_loja_nome_key UNIQUE (loja_id, nome);
alter table public.ligas add constraint ligas_pkey PRIMARY KEY (id);
alter table public.loja_checkout add constraint loja_checkout_pkey PRIMARY KEY (loja_id);
alter table public.loja_custos add constraint loja_custos_chave_check CHECK ((chave ~ '^(tipo|produto):.{1,140}$'::text));
alter table public.loja_custos add constraint loja_custos_custo_check CHECK (((custo >= (0)::numeric) AND (custo < (100000)::numeric)));
alter table public.loja_custos add constraint loja_custos_pkey PRIMARY KEY (loja_id, chave);
alter table public.loja_infinitepay add constraint loja_infinitepay_handle_check CHECK ((handle ~ '^[a-z0-9_.-]{2,40}$'::text));
alter table public.loja_infinitepay add constraint loja_infinitepay_pkey PRIMARY KEY (loja_id);
alter table public.loja_precos_customizados add constraint loja_precos_customizados_pkey PRIMARY KEY (loja_id, product_id);
alter table public.loja_precos_por_tipo add constraint loja_precos_por_tipo_pkey PRIMARY KEY (loja_id, tipo);
alter table public.loja_produtos_estoque add constraint loja_produtos_estoque_pkey PRIMARY KEY (loja_id, product_id, tamanho);
alter table public.loja_produtos_estoque add constraint loja_produtos_estoque_quantidade_check CHECK ((quantidade >= 0));
alter table public.loja_produtos_imagens add constraint loja_produtos_imagens_pkey PRIMARY KEY (id);
alter table public.loja_produtos_ocultos add constraint loja_produtos_ocultos_pkey PRIMARY KEY (loja_id, product_id);
alter table public.loja_produtos_override add constraint loja_produtos_override_pkey PRIMARY KEY (loja_id, product_id);
alter table public.loja_usuarios add constraint loja_usuarios_pkey PRIMARY KEY (id);
alter table public.loja_usuarios add constraint loja_usuarios_user_id_loja_id_key UNIQUE (user_id, loja_id);
alter table public.lojas add constraint lojas_dominio_fmt_chk CHECK (((dominio_proprio IS NULL) OR (dominio_proprio ~ '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$'::text)));
alter table public.lojas add constraint lojas_dominio_status_chk CHECK (((dominio_status IS NULL) OR (dominio_status = ANY (ARRAY['pendente'::text, 'ativo'::text]))));
alter table public.lojas add constraint lojas_pkey PRIMARY KEY (id);
alter table public.lojas add constraint lojas_slug_key UNIQUE (slug);
alter table public.lojas add constraint lojas_status_check CHECK ((status = ANY (ARRAY['trial'::text, 'ativo'::text, 'cancelado'::text, 'bloqueado'::text])));
alter table public.mp_contas add constraint mp_contas_pkey PRIMARY KEY (loja_id);
alter table public.mp_oauth_states add constraint mp_oauth_states_pkey PRIMARY KEY (state);
alter table public.pedidos add constraint pedidos_metodo_check CHECK ((metodo = ANY (ARRAY['pix'::text, 'cartao'::text, 'whatsapp'::text, 'dinheiro'::text, 'outro'::text, 'infinitepay'::text])));
alter table public.pedidos add constraint pedidos_pkey PRIMARY KEY (id);
alter table public.pedidos add constraint pedidos_status_check CHECK ((status = ANY (ARRAY['aguardando_pagamento'::text, 'pago'::text, 'cancelado'::text, 'expirado'::text, 'estornado'::text, 'novo'::text, 'respondido'::text, 'vendido'::text, 'perdido'::text])));
alter table public.pedidos add constraint pedidos_status_entrega_check CHECK ((status_entrega = ANY (ARRAY['novo'::text, 'separando'::text, 'enviado'::text, 'entregue'::text, 'cancelado'::text])));
alter table public.product_images add constraint product_images_pkey PRIMARY KEY (id);
alter table public.products add constraint products_pkey PRIMARY KEY (id);
alter table public.products add constraint products_preco_check CHECK ((preco > (0)::numeric));
alter table public.products add constraint products_tipo_check CHECK ((tipo = ANY (ARRAY['Torcedor'::text, 'Jogador'::text, 'Retrô'::text, 'Kit Infantil'::text, 'Feminina'::text, 'Long Sleeve'::text, 'Kit Treino'::text, 'Conjunto de Treino'::text, 'Tênis'::text, 'Chuteira'::text])));
alter table public.store_settings add constraint desconto_quantidade_array CHECK ((jsonb_typeof(desconto_quantidade) = 'array'::text));
alter table public.store_settings add constraint descricoes_por_tipo_objeto CHECK ((jsonb_typeof(descricoes_por_tipo) = 'object'::text));
alter table public.store_settings add constraint store_settings_acrescimo_cartao_pct_check CHECK (((acrescimo_cartao_pct IS NULL) OR ((acrescimo_cartao_pct > (0)::numeric) AND (acrescimo_cartao_pct < (50)::numeric))));
alter table public.store_settings add constraint store_settings_acrescimo_tamanho_check CHECK ((jsonb_typeof(acrescimo_tamanho) = 'object'::text));
alter table public.store_settings add constraint store_settings_bandeiras_padrao_check CHECK ((jsonb_typeof(bandeiras_padrao) = 'array'::text));
alter table public.store_settings add constraint store_settings_desconto_pix_pct_check CHECK (((desconto_pix_pct IS NULL) OR ((desconto_pix_pct > (0)::numeric) AND (desconto_pix_pct < (50)::numeric))));
alter table public.store_settings add constraint store_settings_estoque_alerta_limite_check CHECK (((estoque_alerta_limite >= 0) AND (estoque_alerta_limite <= 10)));
alter table public.store_settings add constraint store_settings_frete_gratis_acima_check CHECK (((frete_gratis_acima IS NULL) OR (frete_gratis_acima > (0)::numeric)));
alter table public.store_settings add constraint store_settings_idioma_check CHECK ((idioma = ANY (ARRAY['pt'::text, 'en'::text, 'es'::text])));
alter table public.store_settings add constraint store_settings_loja_id_unique UNIQUE (loja_id);
alter table public.store_settings add constraint store_settings_meta_pixel_id_check CHECK (((meta_pixel_id IS NULL) OR (meta_pixel_id ~ '^[0-9]{8,20}$'::text)));
alter table public.store_settings add constraint store_settings_modo_check CHECK ((modo = ANY (ARRAY['dark'::text, 'light'::text])));
alter table public.store_settings add constraint store_settings_moeda_check CHECK ((moeda = ANY (ARRAY['BRL'::text, 'USD'::text, 'EUR'::text])));
alter table public.store_settings add constraint store_settings_ordem_ligas_check CHECK ((jsonb_typeof(ordem_ligas) = 'array'::text));
alter table public.store_settings add constraint store_settings_pagamentos_manuais_check CHECK ((jsonb_typeof(pagamentos_manuais) = 'array'::text));
alter table public.store_settings add constraint store_settings_pedido_minimo_check CHECK (((pedido_minimo IS NULL) OR (pedido_minimo > (0)::numeric)));
alter table public.store_settings add constraint store_settings_pkey PRIMARY KEY (id);
alter table public.store_settings add constraint store_settings_prazo_encomenda_check CHECK (((prazo_encomenda IS NULL) OR (length(prazo_encomenda) <= 60)));
alter table public.store_settings add constraint store_settings_selos_confianca_check CHECK ((jsonb_typeof(selos_confianca) = 'array'::text));
alter table public.store_settings add constraint texto_entrega_tamanho CHECK (((texto_entrega IS NULL) OR (char_length(texto_entrega) <= 160)));
alter table public.subligas add constraint subligas_pkey PRIMARY KEY (id);
alter table public.teams add constraint teams_loja_nome_key UNIQUE (loja_id, nome);
alter table public.teams add constraint teams_pkey PRIMARY KEY (id);
alter table public.tentativas_cadastro add constraint tentativas_cadastro_pkey PRIMARY KEY (id);
alter table public.trial_registros add constraint trial_registros_cpf_hash_key UNIQUE (cpf_hash);
alter table public.trial_registros add constraint trial_registros_nome_norm_key UNIQUE (nome_norm);
alter table public.trial_registros add constraint trial_registros_pkey PRIMARY KEY (id);

-- Chaves estrangeiras
alter table public.assinaturas add constraint assinaturas_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.carrinhos_abandonados add constraint carrinhos_abandonados_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.categories add constraint categories_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.categories add constraint categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES public.categories(id);
alter table public.eventos add constraint eventos_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.eventos add constraint eventos_produto_id_fkey FOREIGN KEY (produto_id) REFERENCES public.products(id) ON DELETE SET NULL;
alter table public.hero_banners add constraint hero_banners_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.ligas add constraint ligas_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.loja_checkout add constraint loja_checkout_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_custos add constraint loja_custos_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_infinitepay add constraint loja_infinitepay_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_precos_customizados add constraint loja_precos_customizados_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_precos_customizados add constraint loja_precos_customizados_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.loja_precos_por_tipo add constraint loja_precos_por_tipo_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_produtos_estoque add constraint loja_produtos_estoque_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_produtos_estoque add constraint loja_produtos_estoque_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.loja_produtos_imagens add constraint loja_produtos_imagens_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_produtos_imagens add constraint loja_produtos_imagens_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.loja_produtos_ocultos add constraint loja_produtos_ocultos_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_produtos_ocultos add constraint loja_produtos_ocultos_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.loja_produtos_override add constraint loja_produtos_override_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_produtos_override add constraint loja_produtos_override_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.loja_usuarios add constraint loja_usuarios_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.loja_usuarios add constraint loja_usuarios_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.lojas add constraint lojas_catalogo_mestre_id_fkey FOREIGN KEY (catalogo_mestre_id) REFERENCES public.lojas(id) ON DELETE RESTRICT;
alter table public.lojas add constraint lojas_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id);
alter table public.mp_contas add constraint mp_contas_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.mp_oauth_states add constraint mp_oauth_states_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.pedidos add constraint pedidos_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id) ON DELETE CASCADE;
alter table public.product_images add constraint product_images_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.product_images add constraint product_images_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;
alter table public.products add constraint products_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.products add constraint products_team_id_fkey FOREIGN KEY (team_id) REFERENCES public.teams(id);
alter table public.store_settings add constraint store_settings_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.subligas add constraint subligas_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);
alter table public.teams add constraint teams_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id);
alter table public.teams add constraint teams_loja_id_fkey FOREIGN KEY (loja_id) REFERENCES public.lojas(id);

-- Índices
CREATE INDEX IF NOT EXISTS carrinhos_loja_atual_idx ON public.carrinhos_abandonados USING btree (loja_id, atualizado_em DESC);
CREATE INDEX IF NOT EXISTS eventos_loja_data_idx ON public.eventos USING btree (loja_id, criado_em DESC);
CREATE INDEX IF NOT EXISTS eventos_origem_idx ON public.eventos USING btree (origem, criado_em DESC) WHERE (origem IS NOT NULL);
CREATE INDEX IF NOT EXISTS eventos_produto_idx ON public.eventos USING btree (produto_id);
CREATE INDEX IF NOT EXISTS idx_assinaturas_asaas_customer_id ON public.assinaturas USING btree (asaas_customer_id);
CREATE INDEX IF NOT EXISTS idx_assinaturas_asaas_subscription_id ON public.assinaturas USING btree (asaas_subscription_id);
CREATE INDEX IF NOT EXISTS idx_assinaturas_loja_id ON public.assinaturas USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_categories_parent_id ON public.categories USING btree (parent_id);
CREATE INDEX IF NOT EXISTS idx_hero_banners_loja_id ON public.hero_banners USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_loja_precos_customizados_product_id ON public.loja_precos_customizados USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_loja_produtos_estoque_product_id ON public.loja_produtos_estoque USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_loja_produtos_imagens_product_id ON public.loja_produtos_imagens USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_loja_produtos_ocultos_product_id ON public.loja_produtos_ocultos USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_loja_produtos_override_product_id ON public.loja_produtos_override USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_loja_usuarios_loja_id ON public.loja_usuarios USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_lojas_catalogo_mestre_id ON public.lojas USING btree (catalogo_mestre_id);
CREATE INDEX IF NOT EXISTS idx_lojas_status ON public.lojas USING btree (status);
CREATE INDEX IF NOT EXISTS idx_lojas_trial_expira ON public.lojas USING btree (trial_expira_em) WHERE (status = 'trial'::text);
CREATE INDEX IF NOT EXISTS idx_lojas_user_id ON public.lojas USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_mp_oauth_states_loja_id ON public.mp_oauth_states USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_product_images_loja_id ON public.product_images USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_product_images_product_id ON public.product_images USING btree (product_id);
CREATE INDEX IF NOT EXISTS idx_products_loja_id ON public.products USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_products_team_id ON public.products USING btree (team_id);
CREATE INDEX IF NOT EXISTS idx_subligas_loja_id ON public.subligas USING btree (loja_id);
CREATE INDEX IF NOT EXISTS idx_teams_category_id ON public.teams USING btree (category_id);
CREATE INDEX IF NOT EXISTS loja_produtos_imagens_idx ON public.loja_produtos_imagens USING btree (loja_id, product_id, ordem);
CREATE INDEX IF NOT EXISTS pedidos_loja_criado ON public.pedidos USING btree (loja_id, criado_em DESC);
CREATE INDEX IF NOT EXISTS pedidos_loja_criado_idx ON public.pedidos USING btree (loja_id, criado_em DESC);
CREATE INDEX IF NOT EXISTS pedidos_mp_payment ON public.pedidos USING btree (mp_payment_id);
CREATE INDEX IF NOT EXISTS tentativas_cadastro_chave_tempo ON public.tentativas_cadastro USING btree (chave, criado_em DESC);
CREATE UNIQUE INDEX IF NOT EXISTS lojas_dominio_proprio_uniq ON public.lojas USING btree (dominio_proprio) WHERE (dominio_proprio IS NOT NULL);
