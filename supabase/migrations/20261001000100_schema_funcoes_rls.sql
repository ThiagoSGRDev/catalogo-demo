-- Reconstrução do projeto novo (tarefa 002): funções/RPCs, triggers, RLS e policies.
-- Origem: catálogo (somente DDL) do projeto antigo. Nenhum dado foi lido.
-- Fora de propósito: sync_*, migracao_r2_*, reimport_claim, orfaos_importado
-- (maquinário de sincronização/migração do projeto travado; não entra no projeto novo).
-- expirar_acessos_cancelados() já está em 20261019120000_cancelamento_assinatura.sql.

-- ============ FUNÇÕES ============

create or replace function public.minha_loja_id()
returns uuid language sql stable security definer set search_path to 'public' as $$
  select loja_id from public.loja_usuarios where user_id = auth.uid() limit 1;
$$;

create or replace function public._cpf_valido(p text)
returns boolean language plpgsql immutable set search_path to 'public' as $$
declare s int; i int; r int;
begin
  if p is null or p !~ '^[0-9]{11}$' then return false; end if;
  if p ~ '^(.)\1{10}$' then return false; end if;
  s := 0;
  for i in 1..9 loop s := s + substr(p,i,1)::int * (11 - i); end loop;
  r := (s * 10) % 11; if r = 10 then r := 0; end if;
  if r <> substr(p,10,1)::int then return false; end if;
  s := 0;
  for i in 1..10 loop s := s + substr(p,i,1)::int * (12 - i); end loop;
  r := (s * 10) % 11; if r = 10 then r := 0; end if;
  return r = substr(p,11,1)::int;
end $$;

create or replace function public._validar_cadastro(p_nome text, p_cpf text)
returns text language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare
  v_cpf text := regexp_replace(coalesce(p_cpf,''), '\D', '', 'g');
  v_slug text := lower(btrim(coalesce(p_nome,'')));
  v_norm text;
begin
  if not public._cpf_valido(v_cpf) then return 'cpf_invalido'; end if;
  if v_slug !~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$' then return 'nome_invalido'; end if;
  v_norm := regexp_replace(v_slug, '[^a-z0-9]', '', 'g');
  if v_norm = any(array['admin','api','www','loja','lojas','login','register','upgrade','painel','suporte','katalogo','katalogohub','catalogo','app','dashboard','static','assets']) then
    return 'nome_reservado';
  end if;
  if exists (select 1 from public.trial_registros where cpf_hash = encode(digest(v_cpf || ':katalogo-trial-v1', 'sha256'), 'hex')) then
    return 'cpf_em_uso';
  end if;
  if exists (select 1 from public.trial_registros where nome_norm = v_norm)
     or exists (select 1 from public.lojas where regexp_replace(lower(coalesce(slug,'')), '[^a-z0-9]', '', 'g') = v_norm) then
    return 'nome_em_uso';
  end if;
  return 'ok';
end $$;

create or replace function public.verificar_cadastro(p_nome text, p_cpf text)
returns text language sql security definer set search_path to 'public' as $$
  select public._validar_cadastro(p_nome, p_cpf)
$$;

create or replace function public.criar_minha_loja(p_nome text, p_cpf text)
returns uuid language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare
  v_uid uuid := auth.uid();
  v_nome text := btrim(coalesce(p_nome,''));
  v_cpf text := regexp_replace(coalesce(p_cpf,''), '\D', '', 'g');
  v_slug text := lower(btrim(coalesce(p_nome,'')));
  v_norm text;
  v_res text;
  v_loja uuid;
begin
  if v_uid is null then raise exception 'nao_autenticado' using errcode = 'P0001'; end if;
  if exists (select 1 from public.loja_usuarios where user_id = v_uid)
     or exists (select 1 from public.lojas where user_id = v_uid) then
    raise exception 'ja_tem_loja' using errcode = 'P0001';
  end if;

  v_res := public._validar_cadastro(v_nome, v_cpf);
  if v_res <> 'ok' then raise exception '%', v_res using errcode = 'P0001'; end if;

  v_norm := regexp_replace(v_slug, '[^a-z0-9]', '', 'g');
  begin
    insert into public.trial_registros (cpf_hash, nome_norm, user_id)
    values (encode(digest(v_cpf || ':katalogo-trial-v1', 'sha256'), 'hex'), v_norm, v_uid);
  exception when unique_violation then
    v_res := public._validar_cadastro(v_nome, v_cpf);
    raise exception '%', case when v_res = 'ok' then 'nome_em_uso' else v_res end using errcode = 'P0001';
  end;

  insert into public.lojas (user_id, nome, slug, status, trial_expira_em, ativa)
  values (v_uid, v_nome, v_slug, 'trial', now() + interval '3 days', true)
  returning id into v_loja;

  insert into public.loja_usuarios (user_id, loja_id, papel) values (v_uid, v_loja, 'admin');

  insert into public.store_settings (loja_id, modo, cor_primaria, cor_primaria_clara, cor_painel)
  values (v_loja, 'dark', '#35FFC0', '#22D3A8', '#35FFC0');

  update public.trial_registros set loja_id = v_loja where user_id = v_uid;
  return v_loja;
end $$;

create or replace function public.criar_minha_loja_fornecedor(p_nome text, p_cpf text, p_fornecedor text)
returns uuid language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare
  v_mestre uuid;
  v_dias int;
  v_loja uuid;
begin
  select id, oferta_trial_dias into v_mestre, v_dias from public.lojas
   where slug = case lower(btrim(coalesce(p_fornecedor, '')))
                  when 'mic' then 'mic-camisas-de-time'
                  else null end;
  if v_mestre is null then raise exception 'fornecedor_invalido' using errcode = 'P0001'; end if;

  v_loja := public.criar_minha_loja(p_nome, p_cpf);

  perform set_config('katalogo.liberar_catalogo', 'on', true);
  update public.lojas
     set catalogo_mestre_id = v_mestre,
         usa_catalogo_mestre = true,
         trial_expira_em = case when coalesce(v_dias, 0) > 0 then now() + make_interval(days => v_dias) else trial_expira_em end
   where id = v_loja;
  perform set_config('katalogo.liberar_catalogo', 'off', true);
  return v_loja;
end $$;

create or replace function public.carrinho_convertido(p_slug text, p_sessao text)
returns boolean language plpgsql security definer set search_path to 'public' as $$
begin
  update public.carrinhos_abandonados c set status = 'convertido', atualizado_em = now()
   from public.lojas l where l.slug = lower(left(p_slug, 80)) and c.loja_id = l.id and c.sessao = p_sessao;
  return found;
end $$;

create or replace function public.check_trial_expired()
returns trigger language plpgsql set search_path to 'public' as $$
begin
  if new.status = 'trial' and new.trial_expira_em < now() then
    new.status := 'bloqueado';
  end if;
  return new;
end $$;

create or replace function public.checkout_reservar_isencao(p_loja uuid)
returns boolean language plpgsql security definer set search_path to 'public' as $$
declare ja boolean; usadas int;
begin
  perform pg_advisory_xact_lock(424242);
  select isento_taxa into ja from public.loja_checkout where loja_id = p_loja;
  if coalesce(ja, false) then return true; end if;
  select count(*) into usadas from public.loja_checkout where isento_motivo = 'fundador';
  if usadas >= 10 then return false; end if;
  update public.loja_checkout set isento_taxa = true, isento_motivo = 'fundador' where loja_id = p_loja;
  return found;
end $$;

create or replace function public.estoque_publico(p_loja uuid)
returns table(product_id text, tamanho text, esgotado boolean, restantes integer)
language sql stable security definer set search_path to 'public' as $$
  -- "restantes" só é revelado dentro do limite de alerta da loja;
  -- acima disso volta nulo, então a quantidade real nunca fica pública.
  select e.product_id,
         e.tamanho,
         (e.quantidade = 0) as esgotado,
         case when e.quantidade between 1 and s.estoque_alerta_limite
              then e.quantidade end as restantes
  from public.loja_produtos_estoque e
  join public.store_settings s on s.loja_id = e.loja_id
  where e.loja_id = p_loja
    and s.usa_estoque = true;
$$;

create or replace function public.limpar_tentativas_cadastro_antigas()
returns trigger language plpgsql as $$
begin
  delete from public.tentativas_cadastro where criado_em < now() - interval '1 day';
  return new;
end $$;

create or replace function public.loja_slug_por_dominio(p_host text)
returns text language sql stable security definer set search_path to 'public' as $$
  select l.slug
  from public.lojas l
  where l.dominio_status = 'ativo'
    and l.ativa
    and l.status = 'ativo'
    and regexp_replace(l.dominio_proprio, '^www\.', '') = regexp_replace(lower(coalesce(p_host,'')), '^www\.', '')
  limit 1;
$$;

create or replace function public.planos_da_loja(p_loja uuid)
returns jsonb language sql stable security definer set search_path to 'public' as $$
  select jsonb_build_object(
    'mensal',     coalesce(f.oferta_preco_mensal, 49.90),
    'trimestral', coalesce(f.oferta_preco_trimestral, 134.90),
    'anual',      coalesce(f.oferta_preco_anual, 297.00),
    'fornecedor', case when f.oferta_preco_mensal is not null or f.oferta_preco_trimestral is not null or f.oferta_preco_anual is not null then f.nome end)
  from (select 1) x
  left join public.lojas l on l.id = p_loja
  left join public.lojas f on f.id = l.catalogo_mestre_id and f.id <> l.id
$$;

create or replace function public.meus_planos()
returns jsonb language sql stable security definer set search_path to 'public' as $$
  select public.planos_da_loja(public.minha_loja_id())
$$;

create or replace function public.pedido_itens_limpos(p_itens jsonb)
returns jsonb language sql immutable set search_path to 'public' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'produtoId', left(coalesce(e->>'produtoId', ''), 120),
    'titulo', left(coalesce(nullif(trim(e->>'titulo'), ''), 'Produto'), 120),
    'subtitulo', left(coalesce(e->>'subtitulo', ''), 80),
    'tamanho', left(coalesce(e->>'tamanho', ''), 10),
    'qty', least(greatest(coalesce((e->>'qty')::int, 1), 1), 50),
    'nome', left(coalesce(e->>'nome', ''), 20),
    'numero', left(coalesce(e->>'numero', ''), 3),
    'preco', round(least(greatest(coalesce((e->>'preco')::numeric, 0), 0), 100000), 2),
    'subtotal', round(least(greatest(coalesce((e->>'preco')::numeric, 0), 0), 100000) * least(greatest(coalesce((e->>'qty')::int, 1), 1), 50), 2)
  )), '[]'::jsonb)
  from (select e from jsonb_array_elements(case when jsonb_typeof(p_itens) = 'array' then p_itens else '[]'::jsonb end) e limit 30) x;
$$;

create or replace function public.pedido_confirmar_pago(p_pedido uuid, p_payment_id text, p_detalhe text)
returns boolean language plpgsql security definer set search_path to 'public' as $$
declare ped public.pedidos; it jsonb; usa boolean;
begin
  select * into ped from public.pedidos where id = p_pedido for update;
  if not found then return false; end if;
  if ped.status = 'pago' then return true; end if;
  update public.pedidos set status = 'pago', pago_em = now(), mp_payment_id = coalesce(p_payment_id, mp_payment_id),
         mp_status_detalhe = p_detalhe where id = p_pedido;
  select coalesce(s.usa_estoque, false) into usa from public.store_settings s where s.loja_id = ped.loja_id limit 1;
  if coalesce(usa, false) and not ped.estoque_baixado then
    for it in select * from jsonb_array_elements(ped.itens) loop
      update public.loja_produtos_estoque
         set quantidade = greatest(0, quantidade - coalesce((it->>'qty')::int, 0)), updated_at = now()
       where loja_id = ped.loja_id and product_id = it->>'produtoId' and tamanho = it->>'tamanho';
    end loop;
    update public.pedidos set estoque_baixado = true where id = p_pedido;
  end if;
  return true;
end $$;

create or replace function public.slug_produto(p_texto text)
returns text language sql immutable set search_path to 'public' as $$
  select trim(both '-' from regexp_replace(
    lower(translate(coalesce(p_texto, ''),
      'áàâãäåÁÀÂÃÄÅéèêëÉÈÊËíìîïÍÌÎÏóòôõöÓÒÔÕÖúùûüÚÙÛÜçÇñÑşŞšŠžŽýÿÝ',
      'aaaaaaAAAAAAeeeeEEEEiiiiIIIIoooooOOOOOuuuuUUUUcCnNsSsSzZyyY')),
    '[^a-z0-9]+', '-', 'g'));
$$;

create or replace function public.produto_id_por_slug(p_slug text, p_lojas uuid[])
returns text language sql stable set search_path to 'public' as $$
  select id from public.products
  where loja_id = any(p_lojas) and disponivel and public.slug_produto(id) = p_slug
  order by id limit 1;
$$;

create or replace function public.proteger_catalogo_mestre()
returns trigger language plpgsql set search_path to 'public' as $$
begin
  if coalesce(auth.role(), '') in ('authenticated', 'anon')
     and coalesce(current_setting('katalogo.liberar_catalogo', true), '') <> 'on' then
    if new.catalogo_mestre_id is distinct from old.catalogo_mestre_id
       or new.eh_catalogo_mestre is distinct from old.eh_catalogo_mestre then
      raise exception 'catalogo_mestre_protegido' using errcode = 'P0001';
    end if;
  end if;
  return new;
end $$;

create or replace function public.proteger_loja_checkout()
returns trigger language plpgsql set search_path to 'public' as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    new.conectado := old.conectado;
    new.mp_conta_nome := old.mp_conta_nome;
    new.loja_id := old.loja_id;
    new.taxa_percentual := old.taxa_percentual;
    new.taxa_teto := old.taxa_teto;
    new.isento_taxa := old.isento_taxa;
    new.isento_motivo := old.isento_motivo;
    if not old.conectado then new.ativo := false; end if;
  end if;
  new.atualizado_em := now();
  return new;
end $$;

create or replace function public.proteger_marquee()
returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  -- Só vale para quem edita pelo painel (login de lojista). Service role, migrações e funções internas passam.
  if coalesce(auth.role(), '') in ('authenticated', 'anon') then
    if not exists (
      select 1 from public.lojas l
      where l.id = new.loja_id and (l.eh_catalogo_mestre or l.marquee_liberado)
    ) then
      new.texto_barra_superior             := old.texto_barra_superior;
      new.imagem_barra_superior            := old.imagem_barra_superior;
      new.imagem_texto_barra_superior      := old.imagem_texto_barra_superior;
      new.texto_barra_x                    := old.texto_barra_x;
      new.texto_barra_y                    := old.texto_barra_y;
      new.texto_barra_escala               := old.texto_barra_escala;
      new.posicao_texto_barra_superior     := old.posicao_texto_barra_superior;
      new.alinhamento_texto_barra_superior := old.alinhamento_texto_barra_superior;
      new.texto_rodape_loop                := old.texto_rodape_loop;
      new.imagem_barra_rodape              := old.imagem_barra_rodape;
    end if;
  end if;
  return new;
end $$;

create or replace function public.proteger_pedido()
returns trigger language plpgsql set search_path to 'public' as $$
declare o public.pedidos;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    o := old;
    o.status_entrega := new.status_entrega;
    o.codigo_rastreio := left(nullif(trim(coalesce(new.codigo_rastreio, '')), ''), 40);
    o.observacao := left(new.observacao, 500);
    -- Pedidos do WhatsApp e vendas manuais: o lojista controla o status.
    -- Pedidos do checkout (Mercado Pago): status só muda pelo servidor.
    if old.origem in ('whatsapp', 'manual') and new.status in ('novo', 'respondido', 'vendido', 'perdido') then
      o.status := new.status;
      if new.status = 'vendido' then o.pago_em := coalesce(old.pago_em, now()); end if;
    end if;
    new := o;
  end if;
  new.atualizado_em := now();
  return new;
end $$;

create or replace function public.registrar_pedido_whatsapp(p_slug text, p_nome text, p_whats text, p_endereco jsonb, p_itens jsonb, p_desconto numeric, p_frete_nome text, p_frete_valor numeric)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare l public.lojas; it jsonb; sub numeric; desc_ numeric; fr numeric; nome text; whats text; num bigint;
begin
  select * into l from public.lojas where slug = lower(left(p_slug, 80));
  if not found or not l.ativa or not (l.status = 'ativo' or (l.status = 'trial' and l.trial_expira_em > now())) then return null; end if;
  it := public.pedido_itens_limpos(p_itens);
  if jsonb_array_length(it) = 0 then return null; end if;
  if (select count(*) from public.pedidos where loja_id = l.id and origem = 'whatsapp' and criado_em > now() - interval '10 minutes') >= 60 then return null; end if;
  nome := coalesce(nullif(left(trim(coalesce(p_nome, '')), 80), ''), 'Cliente do WhatsApp');
  whats := nullif(regexp_replace(left(coalesce(p_whats, ''), 30), '[^0-9+() -]', '', 'g'), '');
  select numero into num from public.pedidos
   where loja_id = l.id and origem = 'whatsapp' and status = 'novo' and criado_em > now() - interval '30 minutes'
     and cliente_nome = nome and coalesce(cliente_whats, '') = coalesce(whats, '') and itens = it
   order by criado_em desc limit 1;
  if num is not null then return num; end if;
  sub := (select coalesce(sum((e->>'subtotal')::numeric), 0) from jsonb_array_elements(it) e);
  desc_ := round(least(greatest(coalesce(p_desconto, 0), 0), sub), 2);
  fr := round(least(greatest(coalesce(p_frete_valor, 0), 0), 10000), 2);
  insert into public.pedidos (loja_id, origem, metodo, status, cliente_nome, cliente_whats, endereco, itens, subtotal, desconto, frete_nome, frete_valor, total)
  values (l.id, 'whatsapp', 'whatsapp', 'novo', nome, whats,
          case when jsonb_typeof(p_endereco) = 'object' then jsonb_strip_nulls(jsonb_build_object(
            'cep', left(p_endereco->>'cep', 9), 'rua', left(p_endereco->>'rua', 120), 'numero', left(p_endereco->>'numero', 20),
            'complemento', left(p_endereco->>'complemento', 60), 'bairro', left(p_endereco->>'bairro', 60),
            'cidade', left(p_endereco->>'cidade', 60), 'uf', left(p_endereco->>'uf', 2), 'obs', left(p_endereco->>'obs', 300),
            'pagamento', left(p_endereco->>'pagamento', 40))) else null end,
          it, sub, desc_, left(coalesce(p_frete_nome, 'Retirar no local'), 60), fr, round(sub - desc_ + fr, 2))
  returning numero into num;
  return num;
end $$;

create or replace function public.registrar_venda_manual(p_nome text, p_whats text, p_itens jsonb, p_desconto numeric, p_frete_valor numeric, p_metodo text, p_observacao text, p_data timestamp with time zone)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare lj uuid; it jsonb; sub numeric; desc_ numeric; fr numeric; num bigint;
begin
  lj := public.minha_loja_id();
  if lj is null then raise exception 'sem_loja'; end if;
  it := public.pedido_itens_limpos(p_itens);
  if jsonb_array_length(it) = 0 then raise exception 'sem_itens'; end if;
  sub := (select coalesce(sum((e->>'subtotal')::numeric), 0) from jsonb_array_elements(it) e);
  desc_ := round(least(greatest(coalesce(p_desconto, 0), 0), sub), 2);
  fr := round(least(greatest(coalesce(p_frete_valor, 0), 0), 10000), 2);
  insert into public.pedidos (loja_id, origem, metodo, status, status_entrega, cliente_nome, cliente_whats, itens, subtotal, desconto,
                              frete_nome, frete_valor, total, pago_em, criado_em, observacao)
  values (lj, 'manual', case when p_metodo in ('pix', 'cartao', 'dinheiro') then p_metodo else 'outro' end, 'vendido', 'novo',
          coalesce(nullif(left(trim(coalesce(p_nome, '')), 80), ''), 'Cliente'),
          nullif(regexp_replace(left(coalesce(p_whats, ''), 30), '[^0-9+() -]', '', 'g'), ''),
          it, sub, desc_, case when fr > 0 then 'Frete' else 'Entregue em mãos' end, fr, round(sub - desc_ + fr, 2),
          least(coalesce(p_data, now()), now()), least(coalesce(p_data, now()), now()), left(p_observacao, 500))
  returning numero into num;
  return num;
end $$;

create or replace function public.remover_dominio()
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v_loja uuid;
begin
  v_loja := public.minha_loja_id();
  if v_loja is null then return jsonb_build_object('erro','nao_autorizado'); end if;
  update public.lojas set dominio_proprio = null, dominio_status = null, updated_at = now() where id = v_loja;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.solicitar_dominio(p_dominio text)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  v_loja uuid;
  v_status text;
  v_slug text;
  d text;
  base text;
begin
  v_loja := public.minha_loja_id();
  if v_loja is null then return jsonb_build_object('erro','nao_autorizado'); end if;

  select status, slug into v_status, v_slug from public.lojas where id = v_loja;
  if v_status is distinct from 'ativo' then return jsonb_build_object('erro','plano_pago'); end if;

  d := lower(trim(coalesce(p_dominio,'')));
  d := regexp_replace(d, '^https?://', '');
  d := regexp_replace(d, '[/?#].*$', '');
  d := regexp_replace(d, ':[0-9]+$', '');
  d := regexp_replace(d, '\.+$', '');

  if length(d) > 120 or d !~ '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$' then
    return jsonb_build_object('erro','dominio_invalido');
  end if;
  if (d = 'katalogohub.com' or d like '%.katalogohub.com') and d <> v_slug || '.katalogohub.com' then
    return jsonb_build_object('erro','dominio_reservado');
  end if;
  if d like '%.vercel.app' or d like '%.vercel.com' or d like '%.supabase.co' then
    return jsonb_build_object('erro','dominio_reservado');
  end if;

  base := regexp_replace(d, '^www\.', '');
  if exists (
    select 1 from public.lojas
    where id <> v_loja and dominio_proprio is not null
      and regexp_replace(dominio_proprio, '^www\.', '') = base
  ) then
    return jsonb_build_object('erro','dominio_em_uso');
  end if;

  update public.lojas set dominio_proprio = d, dominio_status = 'pendente', updated_at = now() where id = v_loja;
  return jsonb_build_object('ok', true, 'dominio', d, 'status', 'pendente');
end $$;

create or replace function public.resultados_lojas(p_dias integer default 30)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  v_ini timestamptz;
  v_res jsonb;
begin
  if auth.uid() is null or not exists (
    select 1 from loja_usuarios lu join lojas l on l.id = lu.loja_id
    where lu.user_id = auth.uid() and l.eh_catalogo_mestre = true
  ) then
    raise exception 'acesso negado' using errcode = '42501';
  end if;

  p_dias := greatest(1, least(coalesce(p_dias, 30), 365));
  v_ini := now() - make_interval(days => p_dias);

  select coalesce(jsonb_agg(x order by (x->>'faturamento')::numeric desc, x->>'nome'), '[]'::jsonb)
  into v_res
  from (
    select jsonb_build_object(
      'slug', l.slug,
      'nome', l.nome,
      'status', l.status,
      'pedidos', coalesce(p.pedidos, 0),
      'pedidos_checkout', coalesce(p.pedidos_checkout, 0),
      'pedidos_whatsapp', coalesce(p.pedidos_whatsapp, 0),
      'vendas', coalesce(p.vendas, 0),
      'faturamento', coalesce(p.fat, 0),
      'faturamento_checkout', coalesce(p.fat_checkout, 0),
      'faturamento_whatsapp', coalesce(p.fat_whatsapp, 0),
      'valor_pedidos_feitos', coalesce(p.valor_feitos, 0),
      'visitas', coalesce(v.visitas, 0),
      'ultimo_pedido', p.ultimo
    ) as x
    from lojas l
    left join lateral (
      select
        count(*) pedidos,
        count(*) filter (where origem = 'checkout') pedidos_checkout,
        count(*) filter (where origem = 'whatsapp') pedidos_whatsapp,
        count(*) filter (where status in ('pago','vendido')) vendas,
        coalesce(sum(total) filter (where status in ('pago','vendido')), 0) fat,
        coalesce(sum(total) filter (where status in ('pago','vendido') and origem = 'checkout'), 0) fat_checkout,
        coalesce(sum(total) filter (where status in ('pago','vendido') and origem = 'whatsapp'), 0) fat_whatsapp,
        coalesce(sum(total) filter (where status not in ('expirado','estornado','perdido')), 0) valor_feitos,
        max(criado_em) ultimo
      from pedidos where loja_id = l.id and criado_em >= v_ini
    ) p on true
    left join lateral (
      select count(*) visitas from eventos
      where loja_id = l.id and tipo = 'visita' and criado_em >= v_ini
    ) v on true
    where l.eh_catalogo_mestre is not true
  ) t;

  return jsonb_build_object('dias', p_dias, 'lojas', v_res);
end;
$$;

create or replace function public.salvar_carrinho(p_slug text, p_sessao text, p_nome text, p_whats text, p_itens jsonb, p_total numeric)
returns boolean language plpgsql security definer set search_path to 'public' as $$
declare l public.lojas; it jsonb; w text;
begin
  if p_sessao is null or p_sessao !~ '^[a-z0-9]{16,40}$' then return false; end if;
  select * into l from public.lojas where slug = lower(left(p_slug, 80));
  if not found or not l.ativa then return false; end if;
  it := public.pedido_itens_limpos(p_itens);
  if jsonb_array_length(it) = 0 then
    delete from public.carrinhos_abandonados where loja_id = l.id and sessao = p_sessao and status = 'aberto';
    return true;
  end if;
  w := regexp_replace(left(coalesce(p_whats, ''), 30), '[^0-9]', '', 'g');
  if length(w) < 10 then return false; end if;
  if not exists (select 1 from public.carrinhos_abandonados where loja_id = l.id and sessao = p_sessao)
     and (select count(*) from public.carrinhos_abandonados where loja_id = l.id and criado_em > now() - interval '10 minutes') >= 100 then
    return false;
  end if;
  insert into public.carrinhos_abandonados as c (loja_id, sessao, cliente_nome, cliente_whats, itens, total)
  values (l.id, p_sessao, nullif(left(trim(coalesce(p_nome, '')), 80), ''), w, it, round(least(greatest(coalesce(p_total, 0), 0), 1000000), 2))
  on conflict (loja_id, sessao) do update set
    cliente_nome = excluded.cliente_nome, cliente_whats = excluded.cliente_whats, itens = excluded.itens, total = excluded.total,
    status = case when c.status = 'convertido' and c.itens = excluded.itens then 'convertido'
                  when c.status = 'contatado' then 'contatado' else 'aberto' end,
    atualizado_em = now();
  return true;
end $$;

create or replace function public.tamanhos_padrao_mestre()
returns trigger language plpgsql set search_path to 'public' as $$
declare padrao text[];
begin
  if not exists (select 1 from public.lojas l where l.id = new.loja_id and l.eh_catalogo_mestre) then return new; end if;
  padrao := case new.tipo
    when 'Torcedor' then array['P','M','G','GG','2XL','3XL','4XL']
    when 'Jogador' then array['P','M','G','GG','2XL']
    when 'Retrô' then array['P','M','G','GG','2XL']
    when 'Feminina' then array['P','M','G','GG']
    when 'Long Sleeve' then array['P','M','G','GG','2XL']
    when 'Kit Treino' then array['P','M','G','GG','2XL']
    when 'Kit Infantil' then array['16','18','20','22','24','26','28']
    else null end;
  if padrao is not null then new.tamanhos := padrao; end if;
  return new;
end $$;

create or replace function public.tg_set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.vagas_fundador_restantes()
returns integer language sql stable security definer set search_path to 'public' as $$
  select greatest(0, 20 - count(*)::int)
  from public.assinaturas
  where status = 'active';
$$;

-- ============ TRIGGERS ============

create trigger trg_proteger_loja_checkout before update on public.loja_checkout
  for each row execute function public.proteger_loja_checkout();
create trigger set_updated_at before update on public.loja_produtos_estoque
  for each row execute function public.tg_set_updated_at();
create trigger set_updated_at before update on public.loja_produtos_override
  for each row execute function public.tg_set_updated_at();
create trigger trg_proteger_catalogo_mestre before update on public.lojas
  for each row execute function public.proteger_catalogo_mestre();
create trigger trigger_check_trial_expired before update on public.lojas
  for each row execute function public.check_trial_expired();
create trigger trg_proteger_pedido before update on public.pedidos
  for each row execute function public.proteger_pedido();
create trigger trg_tamanhos_padrao_mestre before insert on public.products
  for each row execute function public.tamanhos_padrao_mestre();
create trigger trg_proteger_marquee before update on public.store_settings
  for each row execute function public.proteger_marquee();
create trigger trg_limpar_tentativas after insert on public.tentativas_cadastro
  for each statement execute function public.limpar_tentativas_cadastro_antigas();

-- ============ RLS ============

alter table public.assinaturas enable row level security;
alter table public.carrinhos_abandonados enable row level security;
alter table public.categories enable row level security;
alter table public.eventos enable row level security;
alter table public.hero_banners enable row level security;
alter table public.ligas enable row level security;
alter table public.loja_checkout enable row level security;
alter table public.loja_custos enable row level security;
alter table public.loja_infinitepay enable row level security;
alter table public.loja_precos_customizados enable row level security;
alter table public.loja_precos_por_tipo enable row level security;
alter table public.loja_produtos_estoque enable row level security;
alter table public.loja_produtos_imagens enable row level security;
alter table public.loja_produtos_ocultos enable row level security;
alter table public.loja_produtos_override enable row level security;
alter table public.loja_usuarios enable row level security;
alter table public.lojas enable row level security;
alter table public.mp_contas enable row level security;
alter table public.mp_oauth_states enable row level security;
alter table public.pedidos enable row level security;
alter table public.product_images enable row level security;
alter table public.products enable row level security;
alter table public.store_settings enable row level security;
alter table public.subligas enable row level security;
alter table public.teams enable row level security;
alter table public.tentativas_cadastro enable row level security;
alter table public.trial_registros enable row level security;

-- ============ POLICIES ============

create policy "Leitura pública das configurações" on public.store_settings as permissive for select to anon, authenticated using (true);
create policy "carrinhos dono atualiza" on public.carrinhos_abandonados as permissive for update to authenticated
  using (loja_id = minha_loja_id())
  with check (loja_id = minha_loja_id() and status = any (array['aberto'::text, 'contatado'::text, 'descartado'::text, 'convertido'::text]));
create policy "carrinhos dono le" on public.carrinhos_abandonados as permissive for select to authenticated using (loja_id = minha_loja_id());
create policy "checkout dono atualiza" on public.loja_checkout as permissive for update to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "checkout leitura publica" on public.loja_checkout as permissive for select to anon, authenticated using (true);
create policy "custos dono" on public.loja_custos as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "dono le seus eventos" on public.eventos as permissive for select to authenticated using (loja_id = minha_loja_id());
create policy "infinitepay dono escreve" on public.loja_infinitepay as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "infinitepay leitura publica" on public.loja_infinitepay as permissive for select to anon, authenticated using (true);
create policy "leitura publica das imagens da loja" on public.loja_produtos_imagens as permissive for select to anon, authenticated using (true);
create policy "leitura publica dos ocultos" on public.loja_produtos_ocultos as permissive for select to anon, authenticated using (true);
create policy "leitura publica dos overrides" on public.loja_produtos_override as permissive for select to anon, authenticated using (true);
create policy "lojista gerencia seu estoque" on public.loja_produtos_estoque as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "lojista gerencia seus ocultos" on public.loja_produtos_ocultos as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "lojista gerencia seus overrides" on public.loja_produtos_override as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "lojista gerencia suas imagens" on public.loja_produtos_imagens as permissive for all to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "pedidos dono atualiza entrega" on public.pedidos as permissive for update to authenticated using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy "pedidos dono le" on public.pedidos as permissive for select to authenticated using (loja_id = minha_loja_id());
create policy "somente servidor" on public.tentativas_cadastro as permissive for all to anon, authenticated using (false) with check (false);
create policy "somente servidor" on public.trial_registros as permissive for all to anon, authenticated using (false) with check (false);
create policy "visitante registra evento" on public.eventos as permissive for insert to anon, authenticated with check (true);
create policy assinaturas_select_dono on public.assinaturas as permissive for select to public using (loja_id = minha_loja_id());
create policy categories_select_public on public.categories as permissive for select to public using (true);
create policy categories_write_admin on public.categories as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy eventos_loja_read on public.eventos as permissive for select to public using (exists (
  select 1 from lojas where lojas.id = eventos.loja_id and lojas.user_id = (select auth.uid())));
create policy hero_banners_select_public on public.hero_banners as permissive for select to public using (true);
create policy hero_banners_write_admin on public.hero_banners as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy ligas_select_public on public.ligas as permissive for select to public using (true);
create policy ligas_write_admin on public.ligas as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy loja_precos_select_publico on public.loja_precos_customizados as permissive for select to public using (true);
create policy loja_precos_tipo_select_publico on public.loja_precos_por_tipo as permissive for select to public using (true);
create policy loja_precos_tipo_write_dono on public.loja_precos_por_tipo as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy loja_precos_write_dono on public.loja_precos_customizados as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy loja_usuarios_select_proprio on public.loja_usuarios as permissive for select to public using (user_id = (select auth.uid()));
create policy lojas_owner_read on public.lojas as permissive for select to public using (auth.uid() = user_id);
create policy lojas_select_dono on public.lojas as permissive for select to public using (user_id = (select auth.uid()));
create policy lojas_select_publico on public.lojas as permissive for select to anon, authenticated using (
  ativa = true and (status = 'ativo'::text or (status = 'trial'::text and trial_expira_em > now())));
create policy lojas_update_dono on public.lojas as permissive for update to public using (id = minha_loja_id()) with check (id = minha_loja_id());
create policy product_images_delete_admin on public.product_images as permissive for delete to public using (loja_id = (select minha_loja_id()));
create policy product_images_select_admin on public.product_images as permissive for select to public using (loja_id = (select minha_loja_id()));
create policy product_images_select_catalogo_mestre on public.product_images as permissive for select to authenticated using (exists (
  select 1 from lojas minha
  join lojas mestre on mestre.id = coalesce(minha.catalogo_mestre_id, (select lojas.id from lojas where lojas.eh_catalogo_mestre limit 1))
  where minha.id = (select minha_loja_id()) and minha.usa_catalogo_mestre and mestre.id = product_images.loja_id));
create policy product_images_select_public on public.product_images as permissive for select to public using (exists (
  select 1 from products where products.id = product_images.product_id and products.disponivel = true));
create policy product_images_update_admin on public.product_images as permissive for update to public using (loja_id = (select minha_loja_id())) with check (loja_id = (select minha_loja_id()));
create policy product_images_write_admin on public.product_images as permissive for insert to public with check (loja_id = (select minha_loja_id()));
create policy products_delete_admin on public.products as permissive for delete to public using (loja_id = (select minha_loja_id()));
create policy products_owner_modify on public.products as permissive for update to public using (exists (
  select 1 from lojas where lojas.id = products.loja_id and lojas.user_id = (select auth.uid())));
create policy products_public_read on public.products as permissive for select to public using (true);
create policy products_select_admin on public.products as permissive for select to public using (loja_id = (select minha_loja_id()));
create policy products_select_public on public.products as permissive for select to public using (disponivel = true);
create policy products_update_admin on public.products as permissive for update to public using (loja_id = (select minha_loja_id())) with check (loja_id = (select minha_loja_id()));
create policy products_write_admin on public.products as permissive for insert to public with check (loja_id = (select minha_loja_id()));
create policy store_settings_owner_modify on public.store_settings as permissive for update to public using (exists (
  select 1 from lojas where lojas.id = store_settings.loja_id and lojas.user_id = (select auth.uid())));
create policy store_settings_read on public.store_settings as permissive for select to public using (true);
create policy store_settings_update_dono on public.store_settings as permissive for update to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy subligas_select_public on public.subligas as permissive for select to public using (true);
create policy subligas_write_admin on public.subligas as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
create policy teams_select_public on public.teams as permissive for select to public using (true);
create policy teams_write_admin on public.teams as permissive for all to public using (loja_id = minha_loja_id()) with check (loja_id = minha_loja_id());
