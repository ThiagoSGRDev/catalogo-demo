// Envio de fotos para o Cloudflare R2 (mesma configuração do r2-upload; nunca o Storage do Supabase).
// Mesma cópia em importar-produto/ e reimportar-fotos/ (cada função é empacotada sozinha).
// Segredos: R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET.
// URL pública: tabela sync_config, chave r2_public_url.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { AwsClient } from "https://esm.sh/aws4fetch@1.0.20";

const codificar = (chave: string) => chave.split("/").map(encodeURIComponent).join("/");

export type DestinoR2 = {
  // path = "{loja_id}/arquivo.jpg" (dentro do bucket lógico "produtos"). Devolve a URL pública.
  enviar: (path: string, bytes: Uint8Array, tipo: string) => Promise<string>;
};

export async function abrirR2(): Promise<DestinoR2 | null> {
  const conta = Deno.env.get("R2_ACCOUNT_ID");
  const id = Deno.env.get("R2_ACCESS_KEY_ID");
  const segredo = Deno.env.get("R2_SECRET_ACCESS_KEY");
  const bucketR2 = Deno.env.get("R2_BUCKET");
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const { data: cfg } = await admin.from("sync_config").select("valor").eq("chave", "r2_public_url").maybeSingle();
  const publico = String(cfg?.valor || "").replace(/\/$/, "");
  if (!conta || !id || !segredo || !bucketR2 || !publico.startsWith("https://")) return null;

  const r2 = new AwsClient({ accessKeyId: id, secretAccessKey: segredo, service: "s3", region: "auto" });
  const endpoint = `https://${conta}.r2.cloudflarestorage.com/${bucketR2}`;
  return {
    async enviar(path, bytes, tipo) {
      const chave = `produtos/${path}`;
      const r = await r2.fetch(`${endpoint}/${codificar(chave)}`, {
        method: "PUT",
        body: bytes,
        headers: { "Content-Type": tipo, "Cache-Control": "public, max-age=31536000, immutable", "X-Amz-Content-Sha256": "UNSIGNED-PAYLOAD" },
      });
      if (!r.ok) {
        const txt = (await r.text()).slice(0, 200);
        throw new Error(`R2 PUT ${r.status} ${txt}`);
      }
      await r.body?.cancel();
      return `${publico}/${codificar(chave)}`;
    },
  };
}
