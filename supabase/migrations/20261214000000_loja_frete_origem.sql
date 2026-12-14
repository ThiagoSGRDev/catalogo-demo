-- CEP de origem do frete, por loja (usado por calcular-frete).
-- Tabela própria, e não coluna em store_settings: store_settings tem leitura pública (anon),
-- e o CEP de origem pode ser o do endereço do lojista. Aqui só o dono lê/grava; a Edge Function lê com service role.
-- Sem CEP cadastrado, calcular-frete usa o segredo SUPERFRETE_CEP_ORIGEM como reserva.
create table if not exists public.loja_frete_origem (
  loja_id uuid primary key references public.lojas(id) on delete cascade,
  cep_origem text not null check (cep_origem ~ '^[0-9]{8}$'),
  updated_at timestamptz not null default now()
);
alter table public.loja_frete_origem enable row level security;
revoke all on public.loja_frete_origem from anon;
create policy loja_frete_origem_owner_select on public.loja_frete_origem for select to authenticated
  using (exists (select 1 from public.lojas l where l.id = loja_frete_origem.loja_id and l.user_id = (select auth.uid())));
create policy loja_frete_origem_owner_insert on public.loja_frete_origem for insert to authenticated
  with check (exists (select 1 from public.lojas l where l.id = loja_frete_origem.loja_id and l.user_id = (select auth.uid())));
create policy loja_frete_origem_owner_update on public.loja_frete_origem for update to authenticated
  using (exists (select 1 from public.lojas l where l.id = loja_frete_origem.loja_id and l.user_id = (select auth.uid())))
  with check (exists (select 1 from public.lojas l where l.id = loja_frete_origem.loja_id and l.user_id = (select auth.uid())));
create policy loja_frete_origem_owner_delete on public.loja_frete_origem for delete to authenticated
  using (exists (select 1 from public.lojas l where l.id = loja_frete_origem.loja_id and l.user_id = (select auth.uid())));
