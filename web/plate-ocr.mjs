// No service calls. OCR is executed in a same-origin Web Worker.
export function plateCandidates(text) {
  const candidates = new Set();
  for (const line of text.toUpperCase().split(/\r?\n/)) {
    // Boundaries prevent partial matches within longer identifiers.
    const pattern = /(?:^|[^A-Z0-9])([A-Z]{3}[ -]?[0-9](?:[A-Z][0-9]{2}|[0-9]{3}))(?=$|[^A-Z0-9])/g;
    for (const match of line.matchAll(pattern)) {
      const value = match[1].replace(/[ -]/g, '');
      candidates.add(/^[A-Z]{3}\d{4}$/.test(value) ? value.slice(0, 3)+'-'+value.slice(3) : value);
    }
  }
  if (!candidates.size) {
    // Resolve only the two common OCR confusions in mandatory letter positions.
    // Do not guess the ambiguous fifth position (letter in Mercosul, digit in legacy).
    for (const line of text.toUpperCase().split(/\r?\n/)) {
      const raw = line.trim().replace(/[ -]/g, '');
      if (!/^[A-Z][A-Z01]{2}[0-9](?:[A-Z][0-9]{2}|[0-9]{3})$/.test(raw)) continue;
      const value = raw.slice(0,3).replaceAll('0','O').replaceAll('1','I') + raw.slice(3);
      candidates.add(/^[A-Z]{3}\d{4}$/.test(value) ? value.slice(0,3)+'-'+value.slice(3) : value);
    }
  }
  return [...candidates];
}

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return c;
}

function jpeg(c) {
  return new Promise((resolve, reject) => c.toBlob(b => b ? resolve(b) : reject(Error('Image encoding failed')), 'image/jpeg', .92));
}

export async function pickPhoto() {
  const file = await new Promise(resolve => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = 'image/jpeg,image/png,image/webp';
    input.hidden = true;
    const finish = file => { input.remove(); resolve(file); };
    input.onchange = () => finish(input.files?.[0] ?? null);
    input.oncancel = () => finish(null);
    document.body.appendChild(input);
    input.click();
  });
  if (!file) return null;
  if (file.size > 12*1024*1024 || !['image/jpeg','image/png','image/webp'].includes(file.type)) throw Error('Unsupported image');
  const bitmap = await createImageBitmap(file);
  try {
    if (bitmap.width * bitmap.height > 32_000_000) throw Error('Image dimensions exceed limit');
    const scale = Math.min(1, 1800 / Math.max(bitmap.width, bitmap.height));
    const c = canvas(Math.max(1, Math.round(bitmap.width*scale)), Math.max(1, Math.round(bitmap.height*scale)));
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#fff'; ctx.fillRect(0,0,c.width,c.height);
    ctx.drawImage(bitmap, 0, 0, c.width, c.height);
    return new Uint8Array(await (await jpeg(c)).arrayBuffer());
  } finally { bitmap.close(); }
}

// Candidate regions from aligned dark connected components. Multiple thresholds
// make the region proposal independent of the particular plate's background.
export function proposeRegions(gray, w, h, maxGlyphHeight=.30) {
  const found = [];
  for (const threshold of [90, 135, 175]) {
    const visited = new Uint8Array(w*h);
    const queue = new Int32Array(w*h);
    const comps = [];
    for(let p=0;p<gray.length;p++) {
      if(visited[p] || gray[p]>=threshold) continue;
      visited[p]=1; queue[0]=p;
      let head=0, tail=1, l=w,r=0,t=h,b=0;
      while(head<tail) {
        const q=queue[head++], x=q%w,y=(q/w)|0;
        l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y);
        for(const n of [x>0?q-1:-1,x<w-1?q+1:-1,y>0?q-w:-1,y<h-1?q+w:-1]) {
          if(n>=0&&!visited[n]&&gray[n]<threshold){visited[n]=1;queue[tail++]=n;}
        }
      }
      const cw=r-l+1,ch=b-t+1;
      if(ch>=8&&ch<=h*maxGlyphHeight&&cw>=2&&cw<=ch*1.15&&cw>=ch*.13&&tail>=ch*cw*.12) comps.push({l,r,t,b,ch,cw});
    }
    // Keep the search bounded even on cluttered photos.
    if(comps.length>1000) continue;
    for(const a of comps) for(const slope of [0,-.18,.18,-.36,.36]) {
      const row=comps.filter(c=>Math.abs((c.t+c.b)-(a.t+a.b)-slope*(c.l+c.r-a.l-a.r))<a.ch*.55&&c.ch>a.ch*.60&&c.ch<a.ch*1.55&&c.l>=a.l&&c.l<a.l+a.ch*7).sort((x,y)=>x.l-y.l);
      const group=[a];
      for(const c of row) {
        const last=group.at(-1);
        if(c===a||c.l<=last.r)continue;
        if(c.l-last.r>a.ch*.9)break;
        group.push(c);
        if(group.length===7)break;
      }
      if(group.length<6)continue;
      const last=group.at(-1), span=last.r-a.l;
      if(span<a.ch*2.6||span>a.ch*7)continue;
      const l=Math.max(0,Math.floor(a.l-a.ch*.12)),r=Math.min(w,Math.ceil(last.r+a.ch*.16));
      const t=Math.max(0,Math.floor(Math.min(...group.map(c=>c.t))-a.ch*.10)),b=Math.min(h,Math.ceil(Math.max(...group.map(c=>c.b))+a.ch*.10));
      const score=group.length*10 - group.reduce((sum,c)=>sum+Math.abs(c.ch-a.ch)/a.ch,0);
      const angle=Math.atan2((last.t+last.b-a.t-a.b)/2,(last.l+last.r-a.l-a.r)/2)*180/Math.PI;
      found.push({l,t,r,b,score,angle});
    }
  }
  const out=[];
  for(const box of found.sort((a,b)=>b.score-a.score)){
    if(out.some(x=>Math.max(0,Math.min(x.r,box.r)-Math.max(x.l,box.l))*Math.max(0,Math.min(x.b,box.b)-Math.max(x.t,box.t)) > .65*Math.min((x.r-x.l)*(x.b-x.t),(box.r-box.l)*(box.b-box.t))))continue;
    out.push(box);
    if(out.length===8)break;
  }
  return out;
}

// Tesseract may report initialization failures through errorHandler without
// settling createWorker(). Use a deadline and release the request on failure.
export async function withDeadline(task, milliseconds, message) {
  let timer;
  try {
    return await Promise.race([
      Promise.resolve().then(task),
      new Promise((_,reject) => { timer=setTimeout(()=>reject(Error(message)),milliseconds); }),
    ]);
  } finally { clearTimeout(timer); }
}

export async function createOcrWorker(engine, options, timeout=25000) {
  let expired=false;
  let rejectWorkerError;
  const reportedError = new Promise((_,reject)=>{rejectWorkerError=reject;});
  const creation=Promise.resolve().then(()=>engine.createWorker('eng',1,{
    ...options, errorHandler:error=>rejectWorkerError(Error(String(error))),
  })).then(async worker=>{
    if(expired) { await worker.terminate(); throw Error('Expired OCR worker'); }
    return worker;
  });
  try {
    return await withDeadline(()=>Promise.race([creation,reportedError]),timeout,'OCR initialization timed out');
  } catch(error) { expired=true; throw error; }
}

let busy = false;
export function normalizedPlateBounds(box, width, height) {
  if (!box || ![box.x0,box.y0,box.x1,box.y1,width,height].every(Number.isFinite) ||
      width<=0 || height<=0 || box.x1<=box.x0 || box.y1<=box.y0) return null;
  const padX=(box.x1-box.x0)*.04, padY=(box.y1-box.y0)*.18;
  return [Math.max(0,(box.x0-padX)/width),Math.max(0,(box.y0-padY)/height),
          Math.min(1,(box.x1+padX)/width),Math.min(1,(box.y1+padY)/height)];
}

export function findTextBounds(blocks, text, width, height) {
  const matches=[];
  for(const block of blocks??[])for(const paragraph of block.paragraphs??[])for(const line of paragraph.lines??[]){
    if(!plateCandidates(line.text??'').includes(text))continue;
    const word=line.words?.find(w=>plateCandidates(w.text??'').includes(text));
    const box=word?.bbox??line.bbox;
    if(box)matches.push(box);
  }
  // Do not display an arbitrary region if the same text occurs in multiple places.
  return matches.length===1?normalizedPlateBounds(matches[0],width,height):null;
}

export async function recognizePhotoDetailed(bytes, left, top, right, bottom) {
  if (busy) throw Error('OCR already running');
  busy = true;
  let worker, bitmap;
  const deadline = Date.now()+60000;
  const timeRemaining = () => {
    const remaining=deadline-Date.now();
    if(remaining<=0)throw Error('OCR timed out');
    return remaining;
  };
  try {
    bitmap = await withDeadline(()=>createImageBitmap(new Blob([bytes],{type:'image/jpeg'})),10000,'Image decoding timed out');
    const base = new URL('ocr-runtime/', document.baseURI).href;
    worker = await createOcrWorker(globalThis.Tesseract,{
      workerPath:base+'worker.min.js', corePath:base, langPath:base,
      cacheMethod:'none', workerBlobURL:false,
    });
    const params = {tessedit_char_whitelist:'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- '};
    let fullTextBounds=null;
    const scan = async (c, psm, locate=false) => {
      await withDeadline(()=>worker.setParameters({...params,tessedit_pageseg_mode:psm}),Math.min(10000,timeRemaining()),'OCR setup timed out');
      const {data} = await withDeadline(()=>worker.recognize(c,{},locate?{text:true,blocks:true}:{text:true}),Math.min(18000,timeRemaining()),'OCR recognition timed out');
      const values=plateCandidates(data.text);
      if(locate&&values.length===1)fullTextBounds=findTextBounds(data.blocks,values[0],bitmap.width,bitmap.height);
      return values;
    };
    const region = (l,t,r,b) => {
      const width=Math.max(1,r-l),height=Math.max(1,b-t);
      const scale=Math.min(5,Math.max(1,135/height));
      const c=canvas(Math.round(width*scale)+20,Math.round(height*scale)+20);
      const ctx=c.getContext('2d'); ctx.fillStyle='#fff';ctx.fillRect(0,0,c.width,c.height);
      ctx.drawImage(bitmap,l,t,width,height,10,10,c.width-20,c.height-20);
      return c;
    };
    const contrast = (source) => {
      const c=canvas(source.width,source.height),ctx=c.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(source,0,0);
      const img=ctx.getImageData(0,0,c.width,c.height),data=img.data;
      const hist=new Uint32Array(256);
      for(let i=0;i<data.length;i+=4)hist[Math.floor((data[i]*299+data[i+1]*587+data[i+2]*114)/1000)]++;
      let lo=0,hi=255,acc=0;
      const cutoff=c.width*c.height*.02;
      while(lo<255&&acc+hist[lo]<cutoff)acc+=hist[lo++];
      acc=0;while(hi>0&&acc+hist[hi]<cutoff)acc+=hist[hi--];
      if(hi<=lo) return source;
      for(let i=0;i<data.length;i+=4){
        const gray=(data[i]*299+data[i+1]*587+data[i+2]*114)/1000;
        const value=Math.max(0,Math.min(255,Math.round((gray-lo)*255/(hi-lo))));
        data[i]=data[i+1]=data[i+2]=value;
      }
      ctx.putImageData(img,0,0);return c;
    };
    const rotated = (source, degrees) => {
      const a=degrees*Math.PI/180, sin=Math.abs(Math.sin(a)), cos=Math.abs(Math.cos(a));
      const c=canvas(Math.ceil(source.width*cos+source.height*sin),Math.ceil(source.width*sin+source.height*cos));
      const ctx=c.getContext('2d');ctx.fillStyle='#fff';ctx.fillRect(0,0,c.width,c.height);
      ctx.translate(c.width/2,c.height/2);ctx.rotate(a);ctx.drawImage(source,-source.width/2,-source.height/2);return c;
    };
    const scanRegion = async (source, allowRotation=false) => {
      const c=contrast(source);
      // Sparse text and block modes can ignore the header, border and other scenery
      // if a crop is not a perfectly isolated line of characters.
      for(const [image,psm] of [[c,'7'],[c,'11'],[source,'11'],[c,'6'],[source,'7']]){
        const values=await scan(image,psm);
        if(values.length) return values;
      }
      if(allowRotation){
        const values=new Set();
        for(const a of [-15,15])for(const v of await scan(rotated(c,a),'7'))values.add(v);
        return [...values];
      }
      return [];
    };
    const searchCharacterRegions = async (l,t,r,b,maxGlyphHeight=.30) => {
      const width=Math.max(1,r-l),height=Math.max(1,b-t);
      const scale=Math.min(1,1100/Math.max(width,height));
      const small=canvas(Math.max(1,Math.round(width*scale)),Math.max(1,Math.round(height*scale)));
      const ctx=small.getContext('2d',{willReadFrequently:true});
      ctx.drawImage(bitmap,l,t,width,height,0,0,small.width,small.height);
      const rgba=ctx.getImageData(0,0,small.width,small.height).data;
      const gray=new Uint8Array(small.width*small.height);
      for(let i=0;i<gray.length;i++)gray[i]=(rgba[i*4]*299+rgba[i*4+1]*587+rgba[i*4+2]*114)/1000;
      const candidates=new Map();
      for(const box of proposeRegions(gray,small.width,small.height,maxGlyphHeight)) {
        const raw=region(l+box.l*width/small.width,t+box.t*height/small.height,l+box.r*width/small.width,t+box.b*height/small.height);
        const corrected=Math.abs(box.angle)>5 ? rotated(raw,-box.angle) : raw;
        // Read the character band first, not the whole selected rectangle.
        const values=await scan(contrast(corrected),'7');
        for(const value of (values.length?values:await scan(corrected,'7'))){
          const bounds=normalizedPlateBounds({
            x0:l+box.l*width/small.width,y0:t+box.t*height/small.height,
            x1:l+box.r*width/small.width,y1:t+box.b*height/small.height
          },bitmap.width,bitmap.height);
          if(!candidates.has(value))candidates.set(value,{text:value,bounds});
        }
        if(candidates.size>1)return [...candidates.values()];
      }
      return [...candidates.values()];
    };
    if(left>=0) {
      const l=left*bitmap.width,t=top*bitmap.height,r=right*bitmap.width,b=bottom*bitmap.height;
      const grouped=await searchCharacterRegions(l,t,r,b,.90);
      if(grouped.length)return grouped.length===1?grouped[0]:null;
      const values=await scanRegion(region(l,t,r,b),true);
      return values.length===1?{text:values[0],bounds:null}:null;
    }
    const full=canvas(bitmap.width,bitmap.height);
    full.getContext('2d').drawImage(bitmap,0,0);
    const candidates=await scan(full,'11',true);
    if(candidates.length===1&&fullTextBounds)return {text:candidates[0],bounds:fullTextBounds};
    if(candidates.length>1)return null;
    const grouped=await searchCharacterRegions(0,0,bitmap.width,bitmap.height);
    if(grouped.length>1)return null;
    if(grouped.length===1){
      if(candidates.length===1&&grouped[0].text!==candidates[0])return null;
      return grouped[0];
    }
    return candidates.length===1?{text:candidates[0],bounds:null}:null;
  } finally {
    bitmap?.close();
    try { if(worker)await withDeadline(()=>worker.terminate(),2000,'OCR cleanup timed out'); } finally { busy=false; }
  }
}

export async function recognizePhoto(bytes,...coords) {
  return (await recognizePhotoDetailed(bytes,...coords))?.text??null;
}

if(typeof window!=='undefined')Object.assign(window,{
  pickPlatePhoto:pickPhoto,recognizePlatePhoto:recognizePhoto,
  recognizePlatePhotoDetailed:async(bytes,...coords)=>JSON.stringify(await recognizePhotoDetailed(bytes,...coords)),
});
