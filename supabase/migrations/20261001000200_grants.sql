-- Permissões (grants) espelhando o projeto antigo (somente ACL lida, nenhum dado).
-- Sem isto, as funções SECURITY DEFINER nascem executáveis por anon (ex.: pedido_confirmar_pago).

-- Funções internas: só service_role
revoke execute on function public._cpf_valido(text) from public, anon, authenticated;
revoke execute on function public._validar_cadastro(text, text) from public, anon, authenticated;
revoke execute on function public.checkout_reservar_isencao(uuid) from public, anon, authenticated;
revoke execute on function public.pedido_confirmar_pago(uuid, text, text) from public, anon, authenticated;
revoke execute on function public.planos_da_loja(uuid) from public, anon, authenticated;
revoke execute on function public.proteger_marquee() from public, anon, authenticated;

-- Funções do lojista logado: authenticated + service_role, nunca anon
revoke execute on function public.criar_minha_loja(text, text) from public, anon;
revoke execute on function public.criar_minha_loja_fornecedor(text, text, text) from public, anon;
revoke execute on function public.meus_planos() from public, anon;
revoke execute on function public.registrar_venda_manual(text, text, jsonb, numeric, numeric, text, text, timestamptz) from public, anon;
revoke execute on function public.remover_dominio() from public, anon;
revoke execute on function public.resultados_lojas(integer) from public, anon;
revoke execute on function public.solicitar_dominio(text) from public, anon;

-- Funções de trigger: search_path fixo
alter function public.limpar_tentativas_cadastro_antigas() set search_path to 'public';
alter function public.tg_set_updated_at() set search_path to 'public';

-- Tabelas com permissão mais estreita que o padrão
revoke all on public.lojas from anon, authenticated;
grant select on public.lojas to anon, authenticated;

revoke all on public.carrinhos_abandonados from anon, authenticated;
grant select on public.carrinhos_abandonados to authenticated;

revoke all on public.loja_infinitepay from anon, authenticated;
grant select on public.loja_infinitepay to anon;
grant select, insert, update, delete on public.loja_infinitepay to authenticated;

revoke all on public.loja_custos from anon;
