// Clareia o fundo de uma foto de produto pra branco puro (#FFFFFF), sem recorte por IA.
// Mesma lógica do upload manual do admin.html. Amostra os 4 cantos e empurra pra branco todo
// pixel parecido, com transição suave. Se os 4 cantos não parecem fundo de estúdio (close-up),
// não mexe nos pixels. A foto NÃO é forçada a virar quadrada (o card usa object-fit:cover).
// Mesma cópia em importar-produto/ e reimportar-fotos/.

import { Image } from "https://deno.land/x/imagescript@1.2.17/mod.ts";

export async function clarearFundoImagem(
  bytes: Uint8Array
): Promise<{ bytes: Uint8Array; contentType: string; ext: string } | null> {
  try {
    const img = await Image.decode(bytes);
    const { width, height, bitmap } = img as unknown as { width: number; height: number; bitmap: Uint8Array };
    if (!bitmap || !width || !height) return null;

    const tamCanto = Math.max(4, Math.round(Math.min(width, height) * 0.03));
    const amostrarCanto = (x0: number, y0: number) => {
      let r = 0, g = 0, b = 0, n = 0;
      for (let y = y0; y < y0 + tamCanto; y++) {
        for (let x = x0; x < x0 + tamCanto; x++) {
          const i = (y * width + x) * 4;
          r += bitmap[i]; g += bitmap[i + 1]; b += bitmap[i + 2]; n++;
        }
      }
      return [r / n, g / n, b / n];
    };
    const cantos = [
      amostrarCanto(0, 0),
      amostrarCanto(width - tamCanto, 0),
      amostrarCanto(0, height - tamCanto),
      amostrarCanto(width - tamCanto, height - tamCanto),
    ];
    const bg = [0, 1, 2].map((k) => cantos.reduce((s, c) => s + c[k], 0) / 4);

    const DESVIO_MAX_CANTO = 35;
    const foraDoPadrao = cantos.some((c) => {
      const dr = c[0] - bg[0], dg = c[1] - bg[1], db = c[2] - bg[2];
      return Math.sqrt(dr * dr + dg * dg + db * db) > DESVIO_MAX_CANTO;
    });
    if (foraDoPadrao) return null;

    const LIMIAR_INICIO = 28;
    const LIMIAR_FIM = 70;
    for (let i = 0; i < bitmap.length; i += 4) {
      const dr = bitmap[i] - bg[0], dg = bitmap[i + 1] - bg[1], db = bitmap[i + 2] - bg[2];
      const dist = Math.sqrt(dr * dr + dg * dg + db * db);
      if (dist <= LIMIAR_INICIO) {
        bitmap[i] = 255; bitmap[i + 1] = 255; bitmap[i + 2] = 255;
      } else if (dist < LIMIAR_FIM) {
        const t = (dist - LIMIAR_INICIO) / (LIMIAR_FIM - LIMIAR_INICIO);
        bitmap[i]     = Math.round(255 * (1 - t) + bitmap[i]     * t);
        bitmap[i + 1] = Math.round(255 * (1 - t) + bitmap[i + 1] * t);
        bitmap[i + 2] = Math.round(255 * (1 - t) + bitmap[i + 2] * t);
      }
    }

    const outBytes: Uint8Array = await img.encodeJPEG(90);
    return { bytes: outBytes, contentType: "image/jpeg", ext: "jpg" };
  } catch (e) {
    console.error("Não consegui clarear o fundo, mantendo a foto original", e);
    return null;
  }
}
