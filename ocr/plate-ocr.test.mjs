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

test('manual crop keeps large character groups that whole-image search excludes', () => {
  const w=180,h=40;
  const pixels=new Uint8Array(w*h).fill(230);
  for(let i=0;i<7;i++) {
    for(let y=8;y<32;y++)for(let x=12+i*22;x<24+i*22;x++){
      if(x<15+i*22||x>=21+i*22||y<11||y>=29)pixels[y*w+x]=20;
    }
  }
  assert.deepEqual(proposeRegions(pixels,w,h),[]);
  const regions=proposeRegions(pixels,w,h,.90);
  assert.ok(regions.length>0);
  assert.ok(regions[0].l<=12&&regions[0].r>=156);
});
