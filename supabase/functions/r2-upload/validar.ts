// Regras puras de validação do r2-upload (sem dependências de Deno: testável com `node --test`).
export const MB = 1024 * 1024;
// Teto por pasta. produtos/escudos recebem foto já comprimida pelo painel (WebP, ~170 KB em média):
// foto crua de celular (3–5 MB) é recusada aqui, mesmo que o painel falhe em comprimir.
export const LIMITE: Record<string, number> = { produtos: 2 * MB, escudos: 2 * MB, banners: 20 * MB };
export const IMAGENS = ["image/webp", "image/jpeg", "image/png", "image/gif", "image/avif"];
export const VIDEOS = ["video/mp4", "video/webm", "video/quicktime"];

// Caminho precisa ficar dentro da pasta da loja de quem está logado.
export function caminhoValido(bucket: string, path: string, lojaId: string): boolean {
  if (!(bucket in LIMITE)) return false;
  if (!path || path.length > 300 || path.startsWith("/") || path.endsWith("/")) return false;
  // deno-lint-ignore no-control-regex
  if (/[\\\u0000-\u001f]/.test(path)) return false;
  const partes = path.split("/");
  if (partes.length < 2 || partes.some((p) => p === "" || p === "." || p === "..")) return false;
  return partes[0] === lojaId;
}

const ascii = (b: Uint8Array, de: number, txt: string) => txt.split("").every((c, i) => b[de + i] === c.charCodeAt(0));

// Confere os primeiros bytes com o tipo declarado (o Content-Type vem do cliente e não prova nada).
export function assinaturaCombina(tipo: string, b: Uint8Array): boolean {
  switch (tipo) {
    case "image/webp": return b.length > 12 && ascii(b, 0, "RIFF") && ascii(b, 8, "WEBP");
    case "image/jpeg": return b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
    case "image/png": return b.length > 8 && b[0] === 0x89 && ascii(b, 1, "PNG");
    case "image/gif": return b.length > 6 && ascii(b, 0, "GIF8");
    case "image/avif": return b.length > 12 && ascii(b, 4, "ftyp");
    case "video/mp4": case "video/quicktime": return b.length > 12 && ascii(b, 4, "ftyp");
    case "video/webm": return b.length > 4 && b[0] === 0x1a && b[1] === 0x45 && b[2] === 0xdf && b[3] === 0xa3;
    default: return false;
  }
}

/** null = ok; senão { erro, status } para devolver ao painel. */
export function validarEnvio(bucket: string, tipo: string, tamanho: number, inicio: Uint8Array): { erro: string; status: number } | null {
  const permitidos = bucket === "banners" ? [...IMAGENS, ...VIDEOS] : IMAGENS;
  if (!permitidos.includes(tipo)) return { erro: "Tipo de arquivo não permitido.", status: 415 };
  if (tamanho === 0) return { erro: "Arquivo vazio.", status: 400 };
  if (tamanho > (LIMITE[bucket] ?? 0)) return { erro: `Arquivo grande demais (máx. ${Math.round(LIMITE[bucket] / MB)} MB). Reduza a foto antes de enviar.`, status: 413 };
  if (!assinaturaCombina(tipo, inicio)) return { erro: "O conteúdo não é do tipo informado.", status: 415 };
  return null;
}
