-- sync_config mínima: guarda só a URL pública das fotos no R2, lida pela Edge Function r2-upload.
-- Só service_role acessa (RLS ligada, sem policy, sem grant para anon/authenticated).
create table if not exists public.sync_config (
  chave text primary key,
  valor text not null,
  atualizado_em timestamptz not null default now()
);
alter table public.sync_config enable row level security;
revoke all on public.sync_config from anon, authenticated;
insert into public.sync_config (chave, valor) values ('r2_public_url', 'https://fotos.katalogohub.com')
on conflict (chave) do update set valor = excluded.valor, atualizado_em = now();
