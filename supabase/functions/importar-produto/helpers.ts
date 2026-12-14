// Funções de apoio da importação de produtos: extrai título, preço, fotos
// e tamanhos de uma página de fornecedor. A lista de clubes mora em
// clubes.ts (é grande, fica separada pra facilitar o "colar").

import { detectarClubeConhecido } from "./clubes.ts";

function absolutize(src: string, baseUrl: string): string {
  try {
    return new URL(src, baseUrl).toString();
  } catch {
    return src;
  }
}

function extractJsonLd(html: string): any[] {
  const blocks: any[] = [];
  const re = /<script[^>]+type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  let m;
  while ((m = re.exec(html))) {
    try {
      const parsed = JSON.parse(m[1].trim());
      if (Array.isArray(parsed)) blocks.push(...parsed);
      else if (parsed["@graph"]) blocks.push(...parsed["@graph"]);
      else blocks.push(parsed);
    } catch {
      // bloco JSON-LD malformado — ignora e segue tentando os outros
    }
  }
  return blocks;
}

function findAllProducts(blocks: any[]): any[] {
  const out: any[] = [];
  for (const b of blocks) {
    const type = b?.["@type"];
    const types = Array.isArray(type) ? type : [type];
    if (types.includes("Product")) out.push(b);
  }
  return out;
}

function normalizeUrlForCompare(url: string): string {
  try {
    const u = new URL(url);
    return (u.hostname.replace(/^www\./, "") + u.pathname).replace(/\/+$/, "").toLowerCase();
  } catch {
    return (url || "").toLowerCase();
  }
}

function pickCorrectProduct(candidates: any[], baseUrl: string): any | null {
  if (candidates.length === 0) return null;
  if (candidates.length === 1) return candidates[0];

  const baseNorm = normalizeUrlForCompare(baseUrl);
  for (const c of candidates) {
    const productUrl = c.url || c.offers?.url || c.offers?.[0]?.url;
    if (productUrl && normalizeUrlForCompare(String(productUrl)) === baseNorm) {
      return c;
    }
  }
  return null;
}

function metaContent(html: string, prop: string): string | null {
  const re = new RegExp(`<meta[^>]+(?:property|name)=["']${prop}["'][^>]+content=["']([^"']*)["']`, "i");
  const m = html.match(re);
  return m ? m[1] : null;
}

function allMetaContents(html: string, prop: string): string[] {
  const re = new RegExp(`<meta[^>]+(?:property|name)=["']${prop}["'][^>]+content=["']([^"']*)["']`, "gi");
  const out: string[] = [];
  let m;
  while ((m = re.exec(html))) out.push(m[1]);
  return out;
}

function extractTitleFallback(html: string): string | null {
  const m = html.match(/<title[^>]*>([^<]*)<\/title>/i);
  return m ? m[1].trim() : null;
}

function extractPriceFallback(html: string): number | null {
  const m = html.match(/R\$\s*([\d.]{1,3}(?:\.\d{3})*,\d{2})/);
  if (!m) return null;
  const num = m[1].replace(/\./g, "").replace(",", ".");
  const v = parseFloat(num);
  return isNaN(v) ? null : v;
}

function extractImagesFallback(html: string, baseUrl: string): string[] {
  const corteIdx = html.search(/produtos?\s+relacionados|related\s+products|voc[eê]\s+tamb[eé]m\s+pode|you\s+may\s+also\s+like|customers?\s+also\s+(?:bought|viewed)/i);
  const zonaProduto = corteIdx > 0 ? html.slice(0, corteIdx) : html;

  const altaConfianca: string[] = [];
  const reserva: string[] = [];

  const push = (src: string | undefined) => {
    if (!src) return;
    src = src.trim();
    if (!src || src.startsWith("data:")) return;
    if (/logo|icon|sprite|favicon|placeholder|blank\.gif|pixel\.|payment|bandeira|flag-|whatsapp|instagram|facebook|pinterest|selo|badge|rating|star-|swatch|avatar|\/rte\/|\/static\/|\/theme/i.test(src)) return;

    const abs = absolutize(src, baseUrl);
    if (/\/produtos?\//i.test(abs)) altaConfianca.push(abs);
    else reserva.push(abs);
  };

  const extrairDe = (texto: string) => {
    const reSrc = /<img[^>]+src=["']([^"']+)["']/gi;
    let m;
    while ((m = reSrc.exec(texto))) push(m[1]);

    const reDataSrc = /<img[^>]+data-(?:src|original|lazy)=["']([^"']+)["']/gi;
    while ((m = reDataSrc.exec(texto))) push(m[1]);

    const reSrcset = /(?:srcset|data-srcset)=["']([^"']+)["']/gi;
    while ((m = reSrcset.exec(texto))) {
      const primeira = m[1].split(",")[0].trim().split(/\s+/)[0];
      push(primeira);
    }
  };

  extrairDe(zonaProduto);

  const resultado = altaConfianca.length > 0 ? altaConfianca : reserva;
  return [...new Set(resultado)].slice(0, 20);
}

const SINONIMOS_TAMANHO: Record<string, string> = {
  P: "P", PP: "P",
  M: "M",
  G: "G",
  GG: "GG", XG: "GG", XGG: "GG",
  "2XL": "2XL", XXL: "2XL", XXG: "2XL", "3XL": "2XL", "2GG": "2XL", "3GG": "2XL",
};

function extractTamanhosDetectados(html: string): string[] {
  const encontrados = new Set<string>();

  const blocks = extractJsonLd(html);
  for (const b of blocks) {
    const offers = Array.isArray(b?.offers) ? b.offers : (b?.offers ? [b.offers] : []);
    for (const o of offers) {
      const candidato = String(o?.name || o?.sku || "").trim().toUpperCase();
      if (SINONIMOS_TAMANHO[candidato]) encontrados.add(SINONIMOS_TAMANHO[candidato]);
    }
  }

  const corteIdx = html.search(/produtos?\s+relacionados|related\s+products|voc[eê]\s+tamb[eé]m\s+pode|you\s+may\s+also\s+like|customers?\s+also\s+(?:bought|viewed)/i);
  const zonaProduto = corteIdx > 0 ? html.slice(0, corteIdx) : html;

  const tokenRe = /\b(PP|3GG|2GG|3XL|XXG|XXL|XGG|XG|GG|P|M|G)\b/gi;
  const janelaRe = /tamanho|size/gi;
  let melhorTrecho: string | null = null;
  let melhorContagem = 0;
  let mj;
  while ((mj = janelaRe.exec(zonaProduto))) {
    const trecho = zonaProduto.slice(mj.index, mj.index + 4000);
    const tokens = trecho.match(tokenRe) || [];
    const distintos = new Set(tokens.map((t) => SINONIMOS_TAMANHO[t.toUpperCase()]).filter(Boolean));
    if (distintos.size > melhorContagem) {
      melhorContagem = distintos.size;
      melhorTrecho = trecho;
    }
  }

  if (melhorTrecho && melhorContagem >= 2) {
    let m;
    while ((m = tokenRe.exec(melhorTrecho))) {
      const norm = SINONIMOS_TAMANHO[m[1].toUpperCase()];
      if (norm) encontrados.add(norm);
    }
  }

  const ORDEM = ["P", "M", "G", "GG", "2XL"];
  return ORDEM.filter((s) => encontrados.has(s));
}

function detectarTipoEGenero(titulo: string): { tipo: string; genero: string } {
  const t = (titulo || "").toLowerCase();

  let tipo = "Torcedor";
  if (/jogador|player\s*version|authentic/.test(t)) tipo = "Jogador";
  else if (/retr[oô]|retro|vintage|classic/.test(t)) tipo = "Retrô";

  let genero = "Masculina";
  if (/feminin|women|wmns/.test(t)) genero = "Feminina";
  else if (/infantil|kids|juvenil|baby|infant/.test(t)) genero = "Infantil";

  return { tipo, genero };
}

export async function extractFromHtml(html: string, baseUrl: string) {
  const blocks = extractJsonLd(html);
  const candidatos = findAllProducts(blocks);
  const product = pickCorrectProduct(candidatos, baseUrl);

  let titulo: string | null = null;
  let preco: number | null = null;
  let imagens: string[] = [];

  if (product) {
    titulo = typeof product.name === "string" ? product.name : null;
    const offers = Array.isArray(product.offers) ? product.offers[0] : product.offers;
    if (offers?.price) {
      const p = parseFloat(String(offers.price).replace(",", "."));
      if (!isNaN(p)) preco = p;
    }
    const img = product.image;
    if (typeof img === "string") imagens = [img];
    else if (Array.isArray(img)) imagens = img.filter((i: any) => typeof i === "string");
    else if (img?.url) imagens = [img.url];
  }

  if (!titulo) titulo = metaContent(html, "og:title") || extractTitleFallback(html);

  if (!preco) {
    const ogPrice = metaContent(html, "product:price:amount") || metaContent(html, "og:price:amount");
    if (ogPrice) {
      const p = parseFloat(ogPrice.replace(",", "."));
      if (!isNaN(p)) preco = p;
    }
  }
  if (!preco) preco = extractPriceFallback(html);

  const ogImages = allMetaContents(html, "og:image");
  const imagensDaGaleria = extractImagesFallback(html, baseUrl);
  imagens = [...imagens, ...ogImages, ...imagensDaGaleria];

  imagens = [...new Set(imagens.map((i) => absolutize(i, baseUrl)))].filter(Boolean).slice(0, 12);

  const tamanhosDetectados = extractTamanhosDetectados(html);
  const { tipo, genero } = detectarTipoEGenero(titulo || "");
  const clubeDetectado = detectarClubeConhecido(titulo || "");

  return {
    titulo,
    preco,
    imagens,
    tamanhosDetectados,
    tipoDetectado: tipo,
    generoDetectado: genero,
    clubeDetectado,
  };
}

export function slugify(texto: string): string {
  return (
    (texto || "")
      .normalize("NFD")
      .replace(/[̀-ͯ]/g, "")
      .replace(/[^a-zA-Z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "")
      .toLowerCase() || "produto"
  );
}
