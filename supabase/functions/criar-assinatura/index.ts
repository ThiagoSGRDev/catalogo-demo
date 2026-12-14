import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// criar-assinatura: cadastro de loja nova + assinatura Asaas (Pix). Única função sem login.
// Código recuperado do projeto Supabase antigo (só o código), tarefa 002.
// Rate limit: 3 tentativas/hora por IP e por CPF/CNPJ (tabela tentativas_cadastro).
// 14/10/2026 -- anual passou de 499,00 para 297,00.
// Segredos: ASAAS_API_KEY, ASAAS_AMBIENTE.

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const PLANOS: Record<string, { valor: number; cycle: string }> = {
  mensal:     { valor: 49.90,  cycle: 'MONTHLY' },
  trimestral: { valor: 134.90, cycle: 'QUARTERLY' },
  anual:      { valor: 297.00, cycle: 'YEARLY' },
};

const JANELA_MINUTOS = 60;
const LIMITE_TENTATIVAS = 3;

const ASAAS_BASE_URL = Deno.env.get('ASAAS_AMBIENTE') === 'producao'
  ? 'https://api.asaas.com/v3'
  : 'https://sandbox.asaas.com/api/v3';

function erro(mensagem: string, status = 400) {
  return new Response(JSON.stringify({ erro: mensagem }), {
    status, headers: { ...CORS, 'Content-Type': 'application/json' },
  });
}

function slugify(texto: string): string {
  return String(texto || '')
    .normalize('NFD').replace(/[̀-ͯ]/g, '')
    .toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'loja';
}

function amanha(): string {
  const d = new Date();
  d.setDate(d.getDate() + 1);
  return d.toISOString().split('T')[0];
}

function dormir(ms: number){ return new Promise(resolve => setTimeout(resolve, ms)); }

function pegarIp(req: Request): string {
  const xff = req.headers.get('x-forwarded-for');
  if (xff) return xff.split(',')[0].trim();
  return req.headers.get('cf-connecting-ip') || 'desconhecido';
}

async function excedeuLimite(supabaseAdmin: ReturnType<typeof createClient>, chave: string): Promise<boolean> {
  const desde = new Date(Date.now() - JANELA_MINUTOS * 60 * 1000).toISOString();
  const { count } = await supabaseAdmin
    .from('tentativas_cadastro')
    .select('id', { count: 'exact', head: true })
    .eq('chave', chave)
    .gte('criado_em', desde);
  return (count ?? 0) >= LIMITE_TENTATIVAS;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });

  const asaasKey = Deno.env.get('ASAAS_API_KEY');
  if (!asaasKey) return erro('Assinaturas ainda não configuradas (ASAAS_API_KEY ausente). Fale com o suporte.', 503);

  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  );

  let usuarioCriadoId: string | null = null;

  try {
    const { nomeCompleto, cpfCnpj, email, whatsapp, senha, nomeLoja, plano } = await req.json();

    if (!nomeCompleto || !cpfCnpj || !email || !whatsapp || !senha || !nomeLoja) {
      const faltando = Object.entries({ nomeCompleto, cpfCnpj, email, whatsapp, senha, nomeLoja })
        .filter(([_, valor]) => !valor)
        .map(([campo]) => campo);
      console.error('Validacao recusou a requisicao. Campos vazios: ' + faltando.join(', '));
      return erro('Preencha todos os campos.');
    }
    if (String(senha).length < 6) {
      console.error('Validacao recusou a requisicao: senha com menos de 6 caracteres.');
      return erro('A senha precisa ter pelo menos 6 caracteres.');
    }

    const cpfCnpjLimpo = String(cpfCnpj).replace(/\D/g, '');
    const chaveIp = 'ip:' + pegarIp(req);
    const chaveCpf = 'cpf:' + cpfCnpjLimpo;

    if (await excedeuLimite(supabaseAdmin, chaveIp) || await excedeuLimite(supabaseAdmin, chaveCpf)) {
      console.error('Rate limit atingido para ' + chaveIp + ' / ' + chaveCpf);
      return erro('Muitas tentativas de cadastro em pouco tempo. Aguarde um pouco e tente de novo, ou fale com o suporte.', 429);
    }
    await supabaseAdmin.from('tentativas_cadastro').insert([{ chave: chaveIp }, { chave: chaveCpf }]);

    const planoEscolhido = PLANOS[plano] ? plano : 'mensal';
    const { valor: valorPlano, cycle: cicloPlano } = PLANOS[planoEscolhido];

    const whatsappLimpo = String(whatsapp).replace(/\D/g, '');

    const slugBase = slugify(nomeLoja);
    let slugFinal = slugBase;
    let tentativa = 1;
    while (true) {
      const { data: existente } = await supabaseAdmin.from('lojas').select('id').eq('slug', slugFinal).maybeSingle();
      if (!existente) break;
      tentativa++;
      slugFinal = `${slugBase}-${tentativa}`;
    }

    const { data: novoUsuario, error: erroUsuario } = await supabaseAdmin.auth.admin.createUser({
      email, password: senha, email_confirm: true,
    });
    if (erroUsuario || !novoUsuario?.user) {
      console.error('createUser falhou: ' + (erroUsuario?.message || 'erro desconhecido'));
      return erro('Não consegui criar sua conta: ' + (erroUsuario?.message || 'erro desconhecido'));
    }
    usuarioCriadoId = novoUsuario.user.id;

    const { data: novaLoja, error: erroLoja } = await supabaseAdmin
      .from('lojas')
      .insert({ slug: slugFinal, nome: nomeLoja, ativa: false, usa_catalogo_mestre: true })
      .select('id').single();
    if (erroLoja || !novaLoja) throw new Error('Erro ao criar a loja: ' + erroLoja?.message);

    await supabaseAdmin.from('loja_usuarios').insert({ user_id: usuarioCriadoId, loja_id: novaLoja.id });
    await supabaseAdmin.from('store_settings').insert({
      loja_id: novaLoja.id, modo: 'dark', cor_primaria: '#00E5FF', cor_primaria_clara: '#66F0FF',
      preco_personalizacao: 60, preco_frete: 15, uf_local: 'SP', email_contato: email, telefone_contato: whatsappLimpo,
    });

    const buscaCliente = await fetch(`${ASAAS_BASE_URL}/customers?cpfCnpj=${cpfCnpjLimpo}`, {
      headers: { 'access_token': asaasKey },
    });
    const buscaClienteJson = await buscaCliente.json();
    let asaasCustomerId = buscaClienteJson?.data?.[0]?.id;

    if (!asaasCustomerId) {
      const criaCliente = await fetch(`${ASAAS_BASE_URL}/customers`, {
        method: 'POST',
        headers: { 'access_token': asaasKey, 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: nomeCompleto, cpfCnpj: cpfCnpjLimpo, email, mobilePhone: whatsappLimpo }),
      });
      const criaClienteJson = await criaCliente.json();
      if (!criaCliente.ok || !criaClienteJson.id) {
        throw new Error('Asaas recusou o cliente: ' + JSON.stringify(criaClienteJson.errors || criaClienteJson));
      }
      asaasCustomerId = criaClienteJson.id;
    }

    const criaAssinatura = await fetch(`${ASAAS_BASE_URL}/subscriptions`, {
      method: 'POST',
      headers: { 'access_token': asaasKey, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        customer: asaasCustomerId,
        billingType: 'PIX',
        cycle: cicloPlano,
        value: valorPlano,
        nextDueDate: amanha(),
        description: `Assinatura Katalogo Hub (${planoEscolhido}) - ${nomeLoja}`,
      }),
    });
    const assinaturaJson = await criaAssinatura.json();
    if (!criaAssinatura.ok || !assinaturaJson.id) {
      throw new Error('Asaas recusou a assinatura: ' + JSON.stringify(assinaturaJson.errors || assinaturaJson));
    }
    const asaasSubscriptionId = assinaturaJson.id;

    let primeiroPagamento: any = null;
    for (let i = 0; i < 4 && !primeiroPagamento; i++) {
      if (i > 0) await dormir(1200);
      const buscaPagamentos = await fetch(`${ASAAS_BASE_URL}/payments?subscription=${asaasSubscriptionId}`, {
        headers: { 'access_token': asaasKey },
      });
      const pagamentosJson = await buscaPagamentos.json();
      primeiroPagamento = pagamentosJson?.data?.[0] || null;
    }
    if (!primeiroPagamento?.id) {
      throw new Error('Assinatura criada, mas não encontrei a primeira cobrança pra gerar o Pix depois de várias tentativas.');
    }

    let qrCodeJson: any = null;
    for (let i = 0; i < 4; i++) {
      if (i > 0) await dormir(1200);
      const buscaQrCode = await fetch(`${ASAAS_BASE_URL}/payments/${primeiroPagamento.id}/pixQrCode`, {
        headers: { 'access_token': asaasKey },
      });
      const tentativaJson = await buscaQrCode.json();
      if (!buscaQrCode.ok) {
        console.error('Asaas recusou pixQrCode (tentativa ' + i + ')', JSON.stringify(tentativaJson));
        continue;
      }
      if (tentativaJson?.encodedImage && tentativaJson?.payload) {
        qrCodeJson = tentativaJson;
        break;
      }
      console.error('pixQrCode respondeu sem os campos esperados (tentativa ' + i + ')', JSON.stringify(tentativaJson));
    }

    if (!qrCodeJson) {
      throw new Error('A assinatura foi criada, mas o QR Code Pix ainda não ficou pronto a tempo. Atualize a página e tente pagar pelo link "Entrar no meu painel" em alguns instantes, ou fale com o suporte.');
    }

    await supabaseAdmin.from('assinaturas').insert({
      loja_id: novaLoja.id,
      asaas_customer_id: asaasCustomerId,
      asaas_subscription_id: asaasSubscriptionId,
      status: 'pending',
      valor: valorPlano,
      proximo_vencimento: amanha(),
    });

    return new Response(JSON.stringify({
      sucesso: true,
      lojaSlug: slugFinal,
      qrCodeBase64: qrCodeJson.encodedImage || null,
      pixCopiaECola: qrCodeJson.payload || null,
      expiracao: qrCodeJson.expirationDate || null,
    }), { headers: { ...CORS, 'Content-Type': 'application/json' } });

  } catch (e) {
    console.error('Erro em criar-assinatura', e);
    if (usuarioCriadoId) {
      try { await supabaseAdmin.auth.admin.deleteUser(usuarioCriadoId); } catch (_) { /* melhor esforço */ }
    }
    return erro('Não consegui concluir sua assinatura: ' + (e instanceof Error ? e.message : String(e)), 500);
  }
});
