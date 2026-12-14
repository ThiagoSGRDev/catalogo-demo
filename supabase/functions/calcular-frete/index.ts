import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// calcular-frete: frete real via SuperFrete, escondendo o token.
// Código recuperado do projeto Supabase antigo (só o código), tarefa 002.
// Devolve todas as transportadoras do SuperFrete. Sem segredos, responde { disponivel:false }
// e o site usa os preços fixos de store_settings.
// CEP de origem: o CADASTRADO PELA LOJA (tabela loja_frete_origem, painel > Preços > "CEP de origem do frete"),
// identificada por `lojaSlug` no corpo. Sem slug, loja sem CEP ou erro na consulta: usa o segredo SUPERFRETE_CEP_ORIGEM como reserva.
// Segredos: SUPERFRETE_TOKEN, SUPERFRETE_CEP_ORIGEM (só números; reserva).

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function semFrete(motivo?: string) {
  return new Response(JSON.stringify({ disponivel: false, motivo: motivo || null }), {
    headers: { ...CORS, 'Content-Type': 'application/json' },
  });
}

function slugify(nome: string): string {
  return String(nome || 'opcao')
    .normalize('NFD').replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '') || 'opcao';
}

// CEP de origem cadastrado pela loja (8 dígitos) ou null. Nunca lança erro: qualquer falha cai na reserva.
async function cepDaLoja(lojaSlug: unknown): Promise<string | null> {
  const slug = String(lojaSlug ?? '').trim().toLowerCase().slice(0, 80);
  if (!slug) return null;
  try {
    const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
    const { data: loja } = await db.from('lojas').select('id').eq('slug', slug).maybeSingle();
    if (!loja) return null;
    const { data } = await db.from('loja_frete_origem').select('cep_origem').eq('loja_id', loja.id).maybeSingle();
    const cep = String(data?.cep_origem ?? '').replace(/\D/g, '');
    return cep.length === 8 ? cep : null;
  } catch (e) {
    console.error('Falha ao ler o CEP de origem da loja (usando a reserva)', e);
    return null;
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS });
  }

  try {
    const { cepDestino, quantidade, lojaSlug } = await req.json();

    const destino = String(cepDestino || '').replace(/\D/g, '');
    if (destino.length !== 8) {
      return new Response(JSON.stringify({ disponivel: false, erro: 'CEP de destino invalido' }), {
        status: 400, headers: { ...CORS, 'Content-Type': 'application/json' },
      });
    }

    const token = Deno.env.get('SUPERFRETE_TOKEN');
    const cepLoja = await cepDaLoja(lojaSlug);
    const cepOrigem = cepLoja || (Deno.env.get('SUPERFRETE_CEP_ORIGEM') || '').replace(/\D/g, '');

    if (!token || cepOrigem.length !== 8) {
      return semFrete('SUPERFRETE_TOKEN nao configurado, ou a loja nao tem CEP de origem e SUPERFRETE_CEP_ORIGEM (reserva) tambem nao');
    }

    const qtd = Math.max(1, Number(quantidade) || 1);
    const pacote = {
      height: Math.min(4 + (qtd - 1) * 2, 20),
      width: 25,
      length: 20,
      weight: Number((0.3 * qtd).toFixed(2)),
    };

    const resp = await fetch('https://api.superfrete.com/api/v0/calculator', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': `Bearer ${token}`,
        'User-Agent': 'Katalogo Hub (contato@katalogohub.com)',
      },
      body: JSON.stringify({
        from: { postal_code: cepOrigem },
        to: { postal_code: destino },
        package: pacote,
      }),
    });

    if (!resp.ok) {
      const textoErro = await resp.text().catch(() => '');
      console.error('SuperFrete respondeu erro', resp.status, textoErro);
      return semFrete(`SuperFrete respondeu ${resp.status}`);
    }

    const data = await resp.json();
    const bruto = Array.isArray(data) ? data.filter((o: any) => !o?.error) : [];

    const opcoes = bruto
      .map((o: any) => {
        const nome = o?.name ?? o?.service ?? 'Frete';
        const preco = Number(o?.price ?? o?.preco);
        if (!preco || isNaN(preco)) return null;
        return {
          id: slugify(o?.company?.name ? `${o.company.name}_${nome}` : nome),
          nome: o?.company?.name ? `${o.company.name} ${nome}` : nome,
          preco,
          prazo: o?.delivery_time ?? o?.prazo ?? null,
        };
      })
      .filter((o: any) => o !== null)
      .sort((a: any, b: any) => a.preco - b.preco);

    if (!opcoes.length) {
      console.error('Resposta do SuperFrete sem nenhuma opção válida:', JSON.stringify(data));
      return semFrete('Nenhuma opção de frete válida na resposta');
    }

    return new Response(JSON.stringify({
      disponivel: true,
      origemCep: cepLoja ? 'loja' : 'reserva',
      opcoes,
    }), {
      headers: { ...CORS, 'Content-Type': 'application/json' },
    });

  } catch (e) {
    console.error('Erro ao calcular frete via SuperFrete', e);
    return semFrete('Excecao interna');
  }
});
