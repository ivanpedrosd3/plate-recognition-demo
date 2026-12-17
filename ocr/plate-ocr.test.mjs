import { test } from 'node:test';
import assert from 'node:assert/strict';
import {fileURLToPath} from 'node:url';
import {plateCandidates, proposeRegions} from '../web/plate-ocr.mjs';

test('recognizes only complete Brazilian plate formats', () => {
  assert.deepEqual(plateCandidates('BRASIL\nABC-1234\nabc1d23'), ['ABC-1234','ABC1D23']);
  assert.deepEqual(plateCandidates('xABC1234x\nABC12\n12ABC34'), []);
  assert.deepEqual(plateCandidates('ABC 1234\nABC1234'), ['ABC-1234']);
  assert.deepEqual(plateCandidates('A10B123'), []);
  assert.deepEqual(plateCandidates('X102A34'), ['XIO2A34']);
});
test('uniform image generates no text regions', () => {
  assert.deepEqual(proposeRegions(new Uint8Array(120*80).fill(220),120,80), []);
});

test('Tesseract reads a licensed full vehicle photo from pixels', async () => {
  const {createWorker}=await import('tesseract.js');
  const worker=await createWorker('eng',1,{
    langPath:fileURLToPath(new URL('./node_modules/@tesseract.js-data/eng/4.0.0_best_int/',import.meta.url)),
    cacheMethod:'none',
  });
  try {
    await worker.setParameters({tessedit_char_whitelist:'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ',tessedit_pageseg_mode:'11'});
    const {data}=await worker.recognize(fileURLToPath(new URL('../assets/photos/legacy.jpg',import.meta.url)));
    assert.deepEqual(plateCandidates(data.text),['TST-1234']);
  } finally { await worker.terminate(); }
});

test('worker startup errors reject promptly and late workers are terminated', async () => {
  const {createOcrWorker}=await import('../web/plate-ocr.mjs');
  let terminated=false;
  const engine={createWorker:async(_lang,_oem,{errorHandler})=>{
    errorHandler('startup failure');
    await new Promise(resolve=>setTimeout(resolve,15));
    return {terminate:async()=>{terminated=true;}};
  }};
  await assert.rejects(createOcrWorker(engine,{},100),/startup failure/);
  await new Promise(resolve=>setTimeout(resolve,30));
  assert.equal(terminated,true);
});

test('a stalled OCR job has a bounded deadline', async () => {
  const {withDeadline}=await import('../web/plate-ocr.mjs');
  await assert.rejects(withDeadline(()=>new Promise(()=>{}),15,'OCR timed out'),/OCR timed out/);
  assert.equal(await withDeadline(()=>42,100),42);
});
