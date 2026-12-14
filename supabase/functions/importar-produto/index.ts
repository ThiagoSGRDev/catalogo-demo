// Edge Function: importar-produto
// "Encanamento": autenticação, ler o pedido, baixar as fotos do fornecedor, clarear o fundo,
// subir pro Cloudflare R2 e montar a resposta. A extração (título, preço, fotos, tamanhos, time)
// está em helpers.ts; a lista de clubes em clubes.ts.
//
// Tarefa 002: as fotos agora vão para o R2 (r2.ts), pasta "<loja_id>/..." do bucket lógico
// "produtos" (mesma regra do r2-upload). Esta função NÃO usa mais o Storage do Supabase.
// Segredos: R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET; sync_config.r2_public_url.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { extractFromHtml, slugify } from "./helpers.ts";
import { clarearFundoImagem } from "./imagem.ts";
import { abrirR2 } from "./r2.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Só admin logado pode chamar essa função
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Não autenticado." }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: userData, error: userError } = await supabase.auth.getUser();
    if (userError || !userData?.user) {
      return new Response(JSON.stringify({ error: "Sessão inválida. Faça login de novo no admin." }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // A loja vem do login (nunca do corpo): as fotos vão para a pasta dela.
    const { data: lojaId, error: lojaIdError } = await supabase.rpc("minha_loja_id");
    if (lojaIdError || !lojaId) {
      return new Response(
        JSON.stringify({ error: "Não consegui identificar sua loja. Faça login de novo no admin." }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const r2 = await abrirR2();
    if (!r2) {
      return new Response(
        JSON.stringify({ error: "Armazenamento de fotos não configurado. Fale com o suporte." }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const body = await req.json();
    let html: string;
    let baseUrl: string;

    if (body.url) {
      // Modo 1: recebeu só a URL — a função busca a página ela mesma
      baseUrl = body.url;
      const resp = await fetch(body.url, { headers: { "User-Agent": UA } });
      if (!resp.ok) {
        return new Response(
          JSON.stringify({
            error: `O site do fornecedor recusou o acesso (código ${resp.status}). Tenta usar a opção "Colar código da página" no admin.`,
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      html = await resp.text();
    } else if (body.html && body.baseUrl) {
      // Modo 2: HTML colado pelo usuário (fallback) + URL de origem, só pra resolver links relativos.
      html = body.html;
      baseUrl = body.baseUrl;
    } else {
      return new Response(JSON.stringify({ error: "Envie 'url', ou 'html' + 'baseUrl'." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const extracted = await extractFromHtml(html, baseUrl);

    if (!extracted.titulo && !extracted.preco && extracted.imagens.length === 0) {
      return new Response(
        JSON.stringify({
          error: "Não consegui identificar nada nessa página. Tenta colar o código da página manualmente.",
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Baixa cada imagem, clareia o fundo (se fizer sentido) e sobe pro R2, na pasta da loja.
    const uploadedUrls: string[] = [];
    const falhas: string[] = [];
    for (let i = 0; i < extracted.imagens.length; i++) {
      try {
        const imgResp = await fetch(extracted.imagens[i], {
          headers: { "User-Agent": UA, Referer: baseUrl },
        });
        if (!imgResp.ok) { falhas.push(`${extracted.imagens[i]} (HTTP ${imgResp.status})`); continue; }
        const contentTypeOriginal = imgResp.headers.get("content-type") || "image/jpeg";
        if (!contentTypeOriginal.startsWith("image/")) { falhas.push(`${extracted.imagens[i]} (content-type: ${contentTypeOriginal})`); continue; }
        let ext = contentTypeOriginal.includes("png") ? "png" : contentTypeOriginal.includes("webp") ? "webp" : "jpg";
        let bytes = new Uint8Array(await imgResp.arrayBuffer());
        let contentType = contentTypeOriginal;
        if (bytes.length < 500) { falhas.push(`${extracted.imagens[i]} (arquivo suspeito, ${bytes.length} bytes)`); continue; } // provavelmente pixel de rastreamento

        const clareado = await clarearFundoImagem(bytes);
        if (clareado) {
          bytes = clareado.bytes;
          contentType = clareado.contentType;
          ext = clareado.ext;
        }

        const path = `${lojaId}/importado-${slugify(extracted.titulo || "produto")}-${Date.now()}-${i}.${ext}`;
        uploadedUrls.push(await r2.enviar(path, bytes, contentType));
      } catch (e) {
        // essa imagem específica falhou — ignora e segue pras outras
        falhas.push(`${extracted.imagens[i]} (${e?.message || e})`);
      }
    }

    return new Response(
      JSON.stringify({
        titulo: extracted.titulo,
        preco: extracted.preco,
        imagens: uploadedUrls,
        imagensEncontradas: extracted.imagens.length,
        imagensEnviadas: uploadedUrls.length,
        imagensFalhas: falhas,
        tamanhosDetectados: extracted.tamanhosDetectados,
        tipoDetectado: extracted.tipoDetectado,
        generoDetectado: extracted.generoDetectado,
        clubeDetectado: extracted.clubeDetectado,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (e) {
    return new Response(JSON.stringify({ error: "Erro inesperado: " + (e?.message || String(e)) }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
