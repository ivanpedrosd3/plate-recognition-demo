import { mkdir, copyFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
const root = fileURLToPath(new URL('.', import.meta.url));
const target = join(root, '../web/ocr-runtime');
await mkdir(target, { recursive: true });
const dependencies = join(root, 'node_modules');
const copy = (src, dest) => copyFile(join(dependencies, src), join(target, dest));
for (const file of ['tesseract.min.js', 'worker.min.js', 'tesseract.min.js.LICENSE.txt', 'worker.min.js.LICENSE.txt']) {
  await copy('tesseract.js/dist/' + file, file);
}
await copy('tesseract.js/LICENSE.md', 'TESSERACT-LICENSE.md').catch(() => copy('tesseract.js/LICENSE', 'TESSERACT-LICENSE.md'));
await copy('tesseract.js-core/LICENSE', 'CORE-LICENSE.txt');
for (const variant of ['lstm', 'simd-lstm', 'relaxedsimd-lstm']) {
  await copy('tesseract.js-core/tesseract-core-'+variant+'.wasm.js', 'tesseract-core-'+variant+'.wasm.js');
}
await copy('@tesseract.js-data/eng/4.0.0_best_int/eng.traineddata.gz','eng.traineddata.gz');
await copy('@tesseract.js-data/eng/README.md','LANGUAGE-DATA-README.md');
await copy('@tesseract.js-data/eng/package.json','LANGUAGE-DATA-PACKAGE.json');
