/* DataDate TinyASR PWA bridge: optional Persian model download, Cache API
   storage, single-thread WASM worker (GitHub Pages has no COOP/COEP for
   multithread), microphone resampled to 16kHz. GPL-3.0 tinyasr. */
(function () {
  'use strict';
  var CACHE = 'datadate-tinyasr-v2';
  var BASE = 'https://raw.githubusercontent.com/dkaraush/tinyasr/8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0/';
  var FILES = [
    { key: 'wasm', urls: [BASE + 'web/tinyasr-relaxed.wasm', BASE + 'web/tinyasr.wasm'], gzip: false },
    { key: 'vad', urls: [BASE + 'models/silero_vad.onnx.gz'], gzip: true },
    { key: 'model', urls: [BASE + 'models/fa.tzf.gz'], gzip: true }
  ];
  var worker = null, ready = false, loading = null, mic = null;
  var onResult = null, onLevel = null, onError = null;
  var startWaiter = null, stopWaiter = null, micGeneration = 0;
  var frozen = [], openWords = [], tailWords = [];

  function wordsText(words) {
    return (words || []).map(function (w, i) {
      if (w.text === '\n' || w.text === '\n\n') return ' ';
      return (i && !w.join ? ' ' : '') + w.text;
    }).join('').trim();
  }
  function emit(final) {
    if (!onResult) return;
    var text = [wordsText(frozen), wordsText(openWords), wordsText(tailWords)]
      .filter(Boolean).join(' ').trim();
    onResult(text, !!final);
  }
  async function cached(key) {
    if (!('caches' in window)) return null;
    var cache = await caches.open(CACHE);
    var hit = await cache.match('tinyasr/' + key);
    return hit ? hit.arrayBuffer() : null;
  }
  async function status() {
    if (!('WebAssembly' in window) || !navigator.mediaDevices) return 'unsupported';
    for (var i = 0; i < FILES.length; i++) {
      if (!(await cached(FILES[i].key))) return 'not-downloaded';
    }
    return ready ? 'ready' : 'downloaded';
  }
  async function gunzip(buf) {
    var b = new Uint8Array(buf, 0, Math.min(2, buf.byteLength));
    if (b[0] !== 0x1f || b[1] !== 0x8b) return buf;
    return new Response(new Blob([buf]).stream()
      .pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  }
  async function fetchWithProgress(file, report, base, span) {
    var lastError = null;
    for (var u = 0; u < file.urls.length; u++) {
      try {
        var response = await fetch(file.urls[u]);
        if (!response.ok) throw new Error('HTTP ' + response.status);
        var total = Number(response.headers.get('content-length') || 0);
        var chunks = [], received = 0;
        if (response.body && response.body.getReader) {
          var reader = response.body.getReader();
          for (;;) {
            var part = await reader.read();
            if (part.done) break;
            chunks.push(part.value); received += part.value.byteLength;
            if (report && total) report(base + span * received / total);
          }
        } else {
          var all = new Uint8Array(await response.arrayBuffer());
          chunks.push(all); received = all.byteLength;
        }
        var joined = new Uint8Array(received), offset = 0;
        chunks.forEach(function (c) { joined.set(c, offset); offset += c.byteLength; });
        var buf = joined.buffer;
        if (file.key === 'wasm' && !WebAssembly.validate(buf)) {
          throw new Error('WASM نامعتبر');
        }
        return file.gzip ? gunzip(buf) : buf;
      } catch (e) { lastError = e; }
    }
    throw lastError || new Error('دانلود ناموفق');
  }
  async function download(report) {
    var cache = await caches.open(CACHE);
    var spans = { wasm: .03, vad: .02, model: .95 }, base = 0;
    for (var i = 0; i < FILES.length; i++) {
      var file = FILES[i];
      if (!(await cached(file.key))) {
        var buf = await fetchWithProgress(file, report, base, spans[file.key]);
        await cache.put('tinyasr/' + file.key,
          new Response(buf, { headers: { 'Content-Type': 'application/octet-stream' } }));
      }
      base += spans[file.key];
      if (report) report(Math.min(1, base));
    }
    await ensureWorker();
    if (report) report(1);
    return true;
  }
  function workerSource() {
    return `
let x=null,MEM=null,model=0,session=0,vad=null;
const mem=()=>new Uint8Array(MEM.buffer);
function str(p){if(!p)return null;const m=mem();let e=p;while(m[e])e++;return new TextDecoder().decode(m.slice(p,e));}
function put(b){const p=x.tinyasr_alloc(b.length);mem().set(b,p);return[p,b.length];}
function free(a){x.tinyasr_dealloc(a[0],a[1]);}
function cstr(s){return put(new TextEncoder().encode(s+'\\0'));}
function withPcm(a,f){const p=x.tinyasr_alloc(a.length*4);new Float32Array(MEM.buffer,p,a.length).set(a);try{return f(p);}finally{x.tinyasr_dealloc(p,a.length*4);}}
function stopSession(){if(!session)return;postMessage({type:'events',ev:JSON.parse(str(x.tinyasr_session_finish(session)))});x.tinyasr_session_free(session);session=0;postMessage({type:'stopped'});}
onmessage=async ev=>{const m=ev.data;try{
 if(m.type==='init'){
  vad=new Uint8Array(m.vad);
  x=new WebAssembly.Instance(new WebAssembly.Module(m.wasm),{env:{now:()=>performance.now()/1000}}).exports;
  MEM=x.memory;
  const a=put(new Uint8Array(m.model)),v=put(vad),err=x.tinyasr_alloc(256);
  model=x.tinyasr_load(a[0],a[1],v[0],v[1],err,256);free(a);free(v);
  const e=str(err);x.tinyasr_dealloc(err,256);
  if(!model)throw new Error(e||'مدل بارگذاری نشد');
  postMessage({type:'ready'});
 }else if(m.type==='start'){
  stopSession();
  const l=cstr('fa'),err=x.tinyasr_alloc(512);mem()[err]=0;
  session=x.tinyasr_session_new(model,l[0],x.tinyasr_clock(),1,0,err,512);
  const e=str(err);free(l);x.tinyasr_dealloc(err,512);
  if(!session)throw new Error(e||'شروع تشخیص ممکن نشد');
  postMessage({type:'started'});
 }else if(m.type==='audio'&&session){
  postMessage({type:'events',ev:JSON.parse(str(withPcm(m.x,p=>x.tinyasr_session_push(session,p,m.x.length))))});
 }else if(m.type==='stop'){stopSession();}
}catch(err){postMessage({type:'error',text:String(err&&err.message||err)});}};`;
  }
  async function ensureWorker() {
    if (ready) return true;
    if (loading) return loading;
    loading = (async function () {
      var bufs = {};
      for (var i = 0; i < FILES.length; i++) {
        bufs[FILES[i].key] = await cached(FILES[i].key);
        if (!bufs[FILES[i].key]) throw new Error('کتابخانه دانلود نشده است');
      }
      worker = new Worker(URL.createObjectURL(
        new Blob([workerSource()], { type: 'text/javascript' })));
      await new Promise(function (resolve, reject) {
        worker.onmessage = function (ev) {
          var m = ev.data;
          if (m.type === 'ready') { ready = true; resolve(true); }
          else if (m.type === 'error') {
            if (!ready) reject(new Error(m.text));
            else if (startWaiter) { startWaiter.reject(new Error(m.text)); startWaiter = null; }
            else if (onError) onError(m.text);
          } else if (m.type === 'events') {
            (m.ev || []).forEach(function (e) {
              if (e.type === 'commit') { frozen.push.apply(frozen, e.words || []); openWords = []; tailWords = []; }
              else if (e.type === 'replace') { frozen = e.words || []; openWords = []; tailWords = []; }
              else if (e.type === 'partial') { openWords = e.open || []; tailWords = e.tail || []; }
            });
            emit(false);
          } else if (m.type === 'started') {
            if (startWaiter) { startWaiter.resolve(true); startWaiter = null; }
          } else if (m.type === 'stopped') {
            emit(true);
            if (stopWaiter) { stopWaiter.resolve(true); stopWaiter = null; }
          }
        };
        worker.onerror = function (e) { reject(new Error(e.message || 'TinyASR worker')); };
        worker.postMessage(
          { type: 'init', wasm: bufs.wasm, vad: bufs.vad, model: bufs.model },
          [bufs.wasm, bufs.vad, bufs.model]);
      });
      return true;
    })();
    try { return await loading; } finally { loading = null; }
  }
  async function openMic(raw) {
    var generation = ++micGeneration;
    var stream = await navigator.mediaDevices.getUserMedia({
      audio: raw
        ? { echoCancellation: false, noiseSuppression: false, autoGainControl: false }
        : true
    });
    var ctx = new AudioContext();
    var proc = 'class P extends AudioWorkletProcessor{constructor(){super();this.r=sampleRate/16000;this.t=0;this.p=0;this.q=0;this.o=[]}' +
      'process(i){const c=i[0][0];if(!c)return true;const r=this.r,n=c.length,x=new Float32Array(n);let peak=0;' +
      'for(let j=0;j<n;j++){const a=j>0?c[j-1]:this.p,b=c[j],d=j+1<n?c[j+1]:c[j];x[j]=r>=2?(a+b+d)/3:b;peak=Math.max(peak,Math.abs(b))}' +
      'let t=this.t;while(t<n-1){const k=Math.floor(t),f=t-k,a=k<0?this.q:x[k];this.o.push(a+(x[k+1]-a)*f);t+=r}' +
      'this.t=t-n;this.p=c[n-1];this.q=x[n-1];' +
      'if(this.o.length>=640){const o=Float32Array.from(this.o);this.o=[];this.port.postMessage({x:o,peak},[o.buffer])}return true}}' +
      'registerProcessor("datadate-tinyasr",P)';
    await ctx.audioWorklet.addModule(URL.createObjectURL(
      new Blob([proc], { type: 'text/javascript' })));
    var source = ctx.createMediaStreamSource(stream);
    var node = new AudioWorkletNode(ctx, 'datadate-tinyasr');
    var heard = 0, loudest = 0, reopening = false;
    node.port.onmessage = function (ev) {
      if (generation !== micGeneration) return;
      heard += ev.data.x.length;
      loudest = Math.max(loudest, ev.data.peak);
      if (onLevel) onLevel(Math.min(1, ev.data.peak * 3.2));
      // بعضی گوشی‌ها با صدای خام فقط سکوت می‌دهند؛ مثل دموی رسمی
      // TinyASR بعد از دو ثانیه سکوت، میکروفون با پردازش مرورگر
      // دوباره باز می‌شود و همان نشست ادامه پیدا می‌کند.
      if (raw && !reopening && heard >= 32000 && loudest < 0.001) {
        reopening = true;
        stream.getTracks().forEach(function (t) { t.stop(); });
        ctx.close().catch(function () {});
        openMic(false).catch(function (e) {
          if (onError) onError('میکروفون صدا نمی‌گیرد؛ اجازهٔ میکروفون را بررسی کنید.');
        });
        return;
      }
      if (worker) worker.postMessage({ type: 'audio', x: ev.data.x }, [ev.data.x.buffer]);
    };
    source.connect(node);
    if (ctx.state === 'suspended') await ctx.resume();
    if (generation === micGeneration) mic = { stream: stream, ctx: ctx };
  }
  async function start(result, level, error) {
    onResult = result; onLevel = level; onError = error;
    frozen = []; openWords = []; tailWords = [];
    await ensureWorker();
    await new Promise(function (resolve, reject) {
      startWaiter = { resolve: resolve, reject: reject };
      worker.postMessage({ type: 'start' });
    });
    try {
      await openMic(true);
    } catch (e) {
      worker.postMessage({ type: 'stop' });
      throw e;
    }
    return true;
  }
  async function stop() {
    micGeneration++;
    if (mic) {
      mic.stream.getTracks().forEach(function (t) { t.stop(); });
      await mic.ctx.close().catch(function () {}); mic = null;
    }
    if (!worker) return true;
    // متن نهایی نشست باید قبل از برگشت برسد تا رابط کاربری همان
    // لحظه آن را به فاکتور تبدیل کند، نه متن خالی/ناقص را.
    return Promise.race([
      new Promise(function (resolve) {
        stopWaiter = { resolve: resolve };
        worker.postMessage({ type: 'stop' });
      }),
      new Promise(function (resolve) {
        setTimeout(function () { stopWaiter = null; resolve(true); }, 4000);
      })
    ]);
  }
  window.DataDateTinyAsr = {
    status: status, download: download, start: start, stop: stop
  };
})();
