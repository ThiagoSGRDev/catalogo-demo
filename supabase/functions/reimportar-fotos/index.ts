// Edge Function: reimportar-fotos
// Pega SOMENTE as fotos da galeria do produto (tudo que vem ANTES da seção "Relacionados"
// da página do fornecedor), sem duplicar a mesma foto em tamanhos diferentes, e sobe pro
// Cloudflare R2 na pasta da loja. Não mexe em produtos nem em product_images: só devolve as URLs novas.
//
// Tarefa 002: as fotos vão para o R2 (r2.ts), não mais para o Storage do Supabase.
// Segredos: R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET; sync_config.r2_public_url.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { Image } from "https://deno.land/x/imagescript@1.2.17/mod.ts";
import { clarearFundoImagem } from "./imagem.ts";
import { abrirR2 } from "./r2.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (o: unknown, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { ...cors, "Content-Type": "application/json" } });

const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36";
const LARGURA_MAX = 1400;
const MAX_FOTOS = 10;

function slugify(t: string): string {
  return ((t || "").normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-zA-Z0-9]+/g, "-").replace(/^-+|-+$/g, "").toLowerCase()) || "produto";
}

function absolutize(src: string, base: string): string {
  try { return new URL(src, base).toString(); } catch { return src; }
}

// Acha as fotos do produto: agrupa por arquivo original (a mesma foto aparece em
// vários tamanhos) e guarda as variantes, da maior pra menor.
function fotosDaGaleria(html: string, baseUrl: string) {
  const corte = html.search(/<!--\s*Relacionados|id=["']relacionados/i);
  const zona = corte > 0 ? html.slice(0, corte) : html;
  const re = /([^"'\s()<>]*)(https?:\/\/app\.lpqv\.com\.br\/uploads\/[^"'\s()<>]*\/products\/[^"'\s()<>?]+\.(?:jpe?g|png|webp))/gi;
  const grupos = new Map<string, { origem: string; variantes: { url: string; largura: number }[]; pos: number }>();
  let m;
  while ((m = re.exec(zona))) {
    const prefixo = m[1] || "";
    const origem = m[2];
    const g = grupos.get(origem) || { origem, variantes: [], pos: m.index };
    if (prefixo.length > 3) {
      const w = parseInt((prefixo.match(/(\d+)x\d+/) || [])[1] || "0", 10);
      g.variantes.push({ url: absolutize(prefixo + origem, baseUrl), largura: w });
    }
    grupos.set(origem, g);
  }
  const lista = [...grupos.values()].sort((a, b) => a.pos - b.pos);
  for (const g of lista) g.variantes.sort((a, b) => b.largura - a.largura);
  return { lista, corteEm: corte, tamanhoZona: zona.length };
}

async function baixar(url: string, referer: string): Promise<Uint8Array | null> {
  try {
    const r = await fetch(url, { headers: { "User-Agent": UA, Referer: referer } });
    if (!r.ok) return null;
    const ct = r.headers.get("content-type") || "";
    if (!ct.startsWith("image/")) return null;
    const b = new Uint8Array(await r.arrayBuffer());
    return b.length < 500 ? null : b;
  } catch { return null; }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Nao autenticado." }, 401);

    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userData, error: userError } = await supabase.auth.getUser();
    if (userError || !userData?.user) return json({ error: "Sessao invalida." }, 401);
    const { data: lojaId, error: lojaErr } = await supabase.rpc("minha_loja_id");
    if (lojaErr || !lojaId) return json({ error: "Nao consegui identificar sua loja." });

    const r2 = await abrirR2();
    if (!r2) return json({ error: "Armazenamento de fotos nao configurado. Fale com o suporte." });

    const body = await req.json();
    const url: string = body.url;
    const titulo: string = body.titulo || "produto";
    if (!url) return json({ error: "Envie 'url'." }, 400);

    const resp = await fetch(url, { headers: { "User-Agent": UA } });
    if (!resp.ok) return json({ error: `Fornecedor recusou (HTTP ${resp.status}).` });
    const html = await resp.text();

    const { lista, corteEm } = fotosDaGaleria(html, url);
    if (!lista.length) return json({ error: "Nenhuma foto de galeria encontrada.", corteEm });

    const urls: string[] = [];
    const falhas: string[] = [];
    const slug = slugify(titulo);
    let i = 0;
    for (const g of lista.slice(0, MAX_FOTOS)) {
      // tenta o arquivo original; se nao der, as variantes da pagina, da maior pra menor
      const tentativas = [g.origem, ...g.variantes.map((v) => v.url)];
      let bytes: Uint8Array | null = null;
      for (const t of tentativas) { bytes = await baixar(t, url); if (bytes) break; }
      if (!bytes) { falhas.push(g.origem); continue; }

      let contentType = "image/jpeg";
      let ext = "jpg";
      try {
        const img = await Image.decode(bytes);
        const out = img.width > LARGURA_MAX ? img.resize(LARGURA_MAX, Image.RESIZE_AUTO) : img;
        bytes = await out.encodeJPEG(90);
      } catch { /* mantem os bytes originais */ }
      const clareado = await clarearFundoImagem(bytes);
      if (clareado) { bytes = clareado.bytes; contentType = clareado.contentType; ext = clareado.ext; }

      const path = `${lojaId}/foto-${slug}-${Date.now()}-${i}.${ext}`;
      try {
        urls.push(await r2.enviar(path, bytes, contentType));
      } catch (e) {
        falhas.push(`${g.origem} (upload: ${(e as Error)?.message || e})`);
        continue;
      }
      i++;
    }
    return json({ imagens: urls, imagensEncontradas: lista.length, imagensEnviadas: urls.length, imagensFalhas: falhas, corteEm });
  } catch (e) {
    return json({ error: "Erro inesperado: " + ((e as Error)?.message || String(e)) });
  }
});
