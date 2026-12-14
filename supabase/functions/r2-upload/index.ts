// r2-upload: o painel envia e apaga fotos no Cloudflare R2 por aqui (nunca no Storage do Supabase).
// Mesma regra do Storage antigo: o lojista só mexe na pasta da própria loja ({loja_id}/...).
//  POST ?bucket=produtos&path={loja_id}/arquivo.webp&upsert=0|1   corpo = o arquivo   -> { path, url }
//  POST ?acao=apagar   corpo JSON { bucket, paths: [...] }                              -> { apagados }
// Requer segredos R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET e sync_config.r2_public_url.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { AwsClient } from "https://esm.sh/aws4fetch@1.0.20";
import { caminhoValido, validarEnvio, LIMITE } from "./validar.ts";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (corpo: unknown, status = 200) =>
  new Response(JSON.stringify(corpo), { status, headers: { ...CORS, "Content-Type": "application/json" } });
const erro = (mensagem: string, status: number) => json({ error: mensagem }, status);
const codificar = (chave: string) => chave.split("/").map(encodeURIComponent).join("/");

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return erro("Método não permitido", 405);

  const auth = req.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) return erro("Faça login novamente.", 401);

  const url = Deno.env.get("SUPABASE_URL")!;
  // A loja vem do login de quem chamou (nunca de um parâmetro).
  const usuario = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: auth } }, auth: { persistSession: false },
  });
  const { data: lojaId, error: eLoja } = await usuario.rpc("minha_loja_id");
  if (eLoja || !lojaId) return erro("Sessão expirada ou sem loja. Faça login novamente.", 401);

  const conta = Deno.env.get("R2_ACCOUNT_ID");
  const id = Deno.env.get("R2_ACCESS_KEY_ID");
  const segredo = Deno.env.get("R2_SECRET_ACCESS_KEY");
  const bucketR2 = Deno.env.get("R2_BUCKET");
  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const { data: cfg } = await admin.from("sync_config").select("valor").eq("chave", "r2_public_url").maybeSingle();
  const publico = String(cfg?.valor || "").replace(/\/$/, "");
  if (!conta || !id || !segredo || !bucketR2 || !publico.startsWith("https://")) return erro("Armazenamento de fotos não configurado.", 503);
  const r2 = new AwsClient({ accessKeyId: id, secretAccessKey: segredo, service: "s3", region: "auto" });
  const endpoint = `https://${conta}.r2.cloudflarestorage.com/${bucketR2}`;

  const q = new URL(req.url).searchParams;
  try {
    if (q.get("acao") === "apagar") {
      const corpo = await req.json().catch(() => null);
      const bucket = String(corpo?.bucket || "");
      const paths: string[] = Array.isArray(corpo?.paths) ? corpo.paths.map(String) : [];
      if (paths.length === 0) return json({ apagados: 0 });
      if (paths.length > 1000) return erro("Muitos arquivos de uma vez.", 400);
      if (paths.some((p) => !caminhoValido(bucket, p, String(lojaId)))) return erro("Caminho fora da pasta da loja.", 403);
      let apagados = 0;
      for (let i = 0; i < paths.length; i += 10) {
        const respostas = await Promise.all(paths.slice(i, i + 10).map((p) =>
          r2.fetch(`${endpoint}/${codificar(`${bucket}/${p}`)}`, { method: "DELETE" })));
        for (const r of respostas) { await r.body?.cancel(); if (r.ok) apagados++; }
      }
      return json({ apagados });
    }

    const bucket = q.get("bucket") || "";
    const path = q.get("path") || "";
    if (!caminhoValido(bucket, path, String(lojaId))) return erro("Caminho fora da pasta da loja.", 403);
    const tipo = (req.headers.get("Content-Type") || "").split(";")[0].trim().toLowerCase();
    if (Number(req.headers.get("Content-Length") || "0") > (LIMITE[bucket] ?? 0)) return erro(`Arquivo grande demais (máx. ${Math.round(LIMITE[bucket] / 1048576)} MB). Reduza a foto antes de enviar.`, 413);
    const bytes = new Uint8Array(await req.arrayBuffer());
    const invalido = validarEnvio(bucket, tipo, bytes.length, bytes.subarray(0, 16));
    if (invalido) return erro(invalido.erro, invalido.status);

    const destino = `${endpoint}/${codificar(`${bucket}/${path}`)}`;
    if (q.get("upsert") !== "1") {
      const existe = await r2.fetch(destino, { method: "HEAD" });
      await existe.body?.cancel();
      if (existe.ok) return erro("The resource already exists", 409);
    }
    const r = await r2.fetch(destino, {
      method: "PUT",
      body: bytes,
      headers: { "Content-Type": tipo, "Cache-Control": "public, max-age=31536000, immutable", "X-Amz-Content-Sha256": "UNSIGNED-PAYLOAD" },
    });
    if (!r.ok) {
      console.error("R2 PUT", r.status, (await r.text()).slice(0, 200));
      return erro("Não consegui gravar a foto. Tente de novo.", 502);
    }
    await r.body?.cancel();
    return json({ path, url: `${publico}/${codificar(`${bucket}/${path}`)}` });
  } catch (e) {
    console.error("r2-upload", e);
    return erro("Erro ao processar o arquivo.", 500);
  }
});
