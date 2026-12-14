import test from 'node:test';
import assert from 'node:assert/strict';
import {caminhoValido, validarEnvio, assinaturaCombina, MB} from './validar.ts';

const webp = Uint8Array.from([...'RIFF'].map((c) => c.charCodeAt(0)).concat([0, 0, 0, 0], [...'WEBP'].map((c) => c.charCodeAt(0)), [0, 0, 0, 0]));
const jpeg = Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0]);

test('caminho: só dentro da pasta da loja, sem .. nem barra', () => {
  assert.equal(caminhoValido('produtos', 'L1/a.webp', 'L1'), true);
  assert.equal(caminhoValido('produtos', 'L2/a.webp', 'L1'), false);
  assert.equal(caminhoValido('produtos', 'L1/../L2/a.webp', 'L1'), false);
  assert.equal(caminhoValido('produtos', '/L1/a.webp', 'L1'), false);
  assert.equal(caminhoValido('outro', 'L1/a.webp', 'L1'), false);
  assert.equal(caminhoValido('produtos', 'a.webp', 'L1'), false);
});
test('foto crua grande é recusada em produtos/escudos; banner aceita mais', () => {
  assert.equal(validarEnvio('produtos', 'image/webp', 170 * 1024, webp), null);
  assert.equal(validarEnvio('produtos', 'image/jpeg', 4 * MB, jpeg).status, 413);
  assert.equal(validarEnvio('escudos', 'image/jpeg', 3 * MB, jpeg).status, 413);
  assert.equal(validarEnvio('banners', 'image/jpeg', 4 * MB, jpeg), null);
});
test('tipo fora da lista, vazio e conteúdo que não bate com o tipo', () => {
  assert.equal(validarEnvio('produtos', 'image/svg+xml', 10, webp).status, 415);
  assert.equal(validarEnvio('produtos', 'video/mp4', 10, webp).status, 415); // vídeo só em banners
  assert.equal(validarEnvio('produtos', 'image/webp', 0, webp).status, 400);
  assert.equal(validarEnvio('produtos', 'image/webp', 100, jpeg).status, 415); // jpeg dizendo ser webp
  assert.equal(assinaturaCombina('image/jpeg', jpeg), true);
});
