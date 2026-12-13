// يُنشر تلقائيًا على Cloudflare عند كل تحديث في مجلد cloudflare
// خادم «ترجمة المسجد» على Cloudflare: يحفظ مفاتيح Deepgram و Gemini هنا،
// فلا تكون داخل التطبيق ولا يراها أحد. التطبيق يطلب منه فقط:
//   GET  /dg-token   → مفتاح مؤقت من Deepgram (يصلح نحو دقيقة لفتح الاتصال)
//   POST /translate  → ترجمة جملة بـ Gemini
// المفاتيح تُوضع في إعدادات الـ Worker كـ Secrets باسم DEEPGRAM_KEY و GEMINI_KEY.

const APP_HEADER = 'masjid-translate';
// تجرَّب النماذج بالترتيب، ويُحفظ أول نموذج يعمل (جوجل توقف النماذج القديمة مع الوقت)
const MODELS = ['gemini-3.5-flash', 'gemini-3.1-flash-lite', 'gemini-3-flash-preview', 'gemini-2.5-flash'];
let goodModel = null;

// حدّ بسيط لكل عنوان: يمنع العبث بالرصيد
const hits = new Map();
function tooMany(ip, limit) {
  const now = Date.now();
  const k = ip + ':' + Math.floor(now / 60000);
  const n = (hits.get(k) || 0) + 1;
  hits.set(k, n);
  if (hits.size > 5000) hits.clear();
  return n > limit;
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8' },
  });
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname.startsWith('/lib')) {
      try {
        if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
        const lib = env.LIBRARY.get(env.LIBRARY.idFromName('global'));
        const r = await lib.fetch(new Request('https://l' + url.pathname + url.search, req));
        return new Response(r.body, { status: r.status, headers: { 'content-type': 'application/json; charset=utf-8', ...cors } });
      } catch (e) {
        return json({ error: 'lib ' + (e && e.message ? e.message : e) }, 500);
      }
    }
    if (url.pathname === '/tts' && req.method === 'POST') {
      if (req.headers.get('x-app') !== APP_HEADER) return json({ error: 'forbidden' }, 403);
      if (tooMany((req.headers.get('cf-connecting-ip') || 'x') + 't', 60)) return json({ error: 'slow down' }, 429);
      return tts(req, env);
    }
    if (url.pathname.startsWith('/live') || url.pathname === '/dev-stats') {
      try {
        return await live(req, env, url);
      } catch (e) {
        return json({ error: 'live ' + (e && e.message ? e.message : e) }, 500);
      }
    }
    if (url.pathname === '/' || url.pathname === '/health') {
      return json({ ok: true, deepgram: !!env.DEEPGRAM_KEY, gemini: !!env.GEMINI_KEY });
    }
    if (req.headers.get('x-app') !== APP_HEADER) return json({ error: 'forbidden' }, 403);
    const ip = req.headers.get('cf-connecting-ip') || 'x';

    if (url.pathname === '/dg-token' && req.method === 'GET') {
      if (!env.DEEPGRAM_KEY) return json({ error: 'no key' }, 503);
      if (tooMany(ip, 30)) return json({ error: 'slow down' }, 429);
      const r = await fetch('https://api.deepgram.com/v1/auth/grant', {
        method: 'POST',
        headers: { Authorization: 'Token ' + env.DEEPGRAM_KEY, 'content-type': 'application/json' },
        body: JSON.stringify({ ttl_seconds: 60 }),
      });
      if (!r.ok) return json({ error: 'deepgram ' + r.status }, 502);
      const j = await r.json();
      return json({ token: j.access_token, expires: j.expires_in });
    }

    if (url.pathname === '/translate' && req.method === 'POST') {
      if (!env.GEMINI_KEY) return json({ error: 'no key' }, 503);
      if (tooMany(ip, 120)) return json({ error: 'slow down' }, 429);
      const body = await req.text();
      if (body.length > 20000) return json({ error: 'too long' }, 413);
      let prompt;
      try {
        prompt = JSON.parse(body).prompt;
      } catch (_) {
        return json({ error: 'bad body' }, 400);
      }
      if (typeof prompt !== 'string' || !prompt) return json({ error: 'bad body' }, 400);
      const ask = (model, thinking) =>
        fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${env.GEMINI_KEY}`, {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: thinking
              ? { temperature: 0.2, thinkingConfig: { thinkingBudget: 0 } }
              : { temperature: 0.2 },
          }),
        });
      let r = null;
      for (const model of goodModel ? [goodModel, ...MODELS.filter((m) => m !== goodModel)] : MODELS) {
        r = await ask(model, true);
        if (r.status === 400) r = await ask(model, false);
        if (r.ok) {
          goodModel = model;
          break;
        }
        if (r.status !== 404 && r.status !== 400) break;
      }
      if (!r || !r.ok) return json({ error: 'gemini ' + (r ? r.status : 0) }, 502);
      const j = await r.json();
      const text = j?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || '';
      if (!text) return json({ error: 'empty' }, 502);
      return json({ text });
    }
    return json({ error: 'not found' }, 404);
  },
};

// ═════════════ البث للمصلّين ═════════════
// جوال واحد يترجم ويبث، والمصلّون يفتحون رابطًا (رمز QR) فتظهر عندهم الترجمة لحظة بلحظة.
//   POST /live/new             (التطبيق) → { id, key }
//   WS   /live/<id>/host?key=  (التطبيق) يرسل الجمل
//   WS   /live/<id>/watch      (صفحة المتابع) يستقبل الجمل
//   GET  /live/<id>/info       حالة البث
//   GET  /dev-stats?code=      إحصائيات خانة المطوّر
// كل بث له «غرفة» (Durable Object) تحفظ الجمل وتوزعها. على خطة Cloudflare المجانية لا توجد أي تكلفة،
// وإن بلغ الاستعمال حدّ الخطة المجانية يتوقف البث الجديد حتى اليوم التالي، ولا تُخصم أي أموال.

const DEV_HASH = '57febf3853c61aa68f8f68e3a4c451fac604a0c8f1cc5289989090998bd75873';
const CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
// حدّ احتياطي في الشهر لعدد المتابعين، حتى يبقى البث داخل المجاني دائمًا
const MONTHLY_WATCH_LIMIT = 1500000;

function rnd(n, chars = CODE_CHARS) {
  const a = new Uint8Array(n);
  crypto.getRandomValues(a);
  return Array.from(a, (x) => chars[x % chars.length]).join('');
}

async function sha256(t) {
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t));
  return Array.from(new Uint8Array(d), (b) => b.toString(16).padStart(2, '0')).join('');
}

const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type, x-app' };

function month() {
  const d = new Date();
  return d.getUTCFullYear() + '-' + String(d.getUTCMonth() + 1).padStart(2, '0');
}

function stats(env) {
  return env.STATS.get(env.STATS.idFromName('global'));
}

async function live(req, env, url) {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (url.pathname === '/dev-stats') {
    const code = url.searchParams.get('code') || '';
    if ((await sha256(code.trim().toUpperCase())) !== DEV_HASH) return json({ error: 'forbidden' }, 403);
    const r = await stats(env).fetch('https://s/all');
    return new Response(r.body, { headers: { 'content-type': 'application/json; charset=utf-8', ...cors } });
  }
  if (url.pathname === '/live/new' && req.method === 'POST') {
    if (req.headers.get('x-app') !== APP_HEADER) return json({ error: 'forbidden' }, 403);
    const ip = req.headers.get('cf-connecting-ip') || 'x';
    if (tooMany(ip, 10)) return json({ error: 'slow down' }, 429);
    const ok = await (await stats(env).fetch('https://s/allow')).json();
    if (!ok.allow) return json({ error: 'limit' }, 503);
    const id = rnd(6);
    const key = rnd(24, 'abcdefghijkmnpqrstuvwxyz23456789');
    const room = env.ROOM.get(env.ROOM.idFromName(id));
    await room.fetch('https://r/init', { method: 'POST', body: JSON.stringify({ id, key }) });
    await stats(env).fetch('https://s/add?k=rooms');
    return json({ id, key });
  }
  const m = url.pathname.match(/^\/live\/([A-Z0-9]{6})\/(host|watch|info)$/);
  if (!m) return json({ error: 'not found' }, 404);
  const room = env.ROOM.get(env.ROOM.idFromName(m[1]));
  const r = await room.fetch(new Request('https://r/' + m[2] + url.search, req));
  if (m[2] === 'info') return new Response(r.body, { status: r.status, headers: { 'content-type': 'application/json; charset=utf-8', ...cors } });
  return r;
}

export class Room {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
    this.partial = '';
  }

  async meta() {
    return (await this.ctx.storage.get('meta')) || null;
  }

  watchers() {
    return this.ctx.getWebSockets('watch');
  }

  send(ws, obj) {
    try {
      ws.send(typeof obj === 'string' ? obj : JSON.stringify(obj));
    } catch (_) {}
  }

  broadcast(obj) {
    const msg = JSON.stringify(obj);
    for (const ws of this.watchers()) this.send(ws, msg);
  }

  count() {
    const n = this.watchers().length;
    const msg = { t: 'count', n };
    this.broadcast(msg);
    for (const ws of this.ctx.getWebSockets('host')) this.send(ws, msg);
    return n;
  }

  async fetch(req) {
    const url = new URL(req.url);
    const path = url.pathname.slice(1);
    if (path === 'init') {
      const { id, key } = await req.json();
      await this.ctx.storage.put('meta', { id, key, started: Date.now(), ended: false, title: '', src: '', tgt: '', peak: 0 });
      await this.ctx.storage.put('segs', []);
      await this.ctx.storage.setAlarm(Date.now() + 12 * 3600 * 1000);
      return json({ ok: true });
    }
    const meta = await this.meta();
    if (!meta) return json({ error: 'no such broadcast' }, 404);
    if (path === 'info') {
      return json({ id: meta.id, title: meta.title, src: meta.src, tgt: meta.tgt, ended: meta.ended, viewers: this.watchers().length });
    }
    if (req.headers.get('Upgrade') !== 'websocket') return json({ error: 'websocket only' }, 426);
    if (path === 'host') {
      if (url.searchParams.get('key') !== meta.key) return json({ error: 'forbidden' }, 403);
      for (const old of this.ctx.getWebSockets('host')) {
        try { old.close(1000, 'replaced'); } catch (_) {}
      }
    } else if (path === 'watch') {
      if (this.watchers().length >= 5000) return json({ error: 'full' }, 503);
    } else {
      return json({ error: 'not found' }, 404);
    }
    const pair = new WebSocketPair();
    this.ctx.acceptWebSocket(pair[1], [path]);
    if (path === 'watch') {
      const segs = (await this.ctx.storage.get('segs')) || [];
      this.send(pair[1], { t: 'snap', title: meta.title, src: meta.src, tgt: meta.tgt, ended: meta.ended, segs, partial: this.partial });
      const n = this.count();
      if (n > (meta.peak || 0)) {
        meta.peak = n;
        await this.ctx.storage.put('meta', meta);
        await stats(this.env).fetch('https://s/peak?n=' + n);
      }
      await stats(this.env).fetch('https://s/add?k=watch');
    } else {
      this.send(pair[1], { t: 'count', n: this.watchers().length });
    }
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  langOf(ws) {
    try { return (ws.deserializeAttachment() || {}).l || ''; } catch (_) { return ''; }
  }

  /// يترجم جملة للغات التي اختارها المتابعون (غير لغة البث) ويرسلها لأصحابها فقط
  async fanOut(meta, seg) {
    const want = new Map();
    for (const ws of this.watchers()) {
      const l = this.langOf(ws);
      if (l && l !== meta.tgt && LANG_NAMES[l]) {
        if (!want.has(l)) want.set(l, []);
        want.get(l).push(ws);
      }
    }
    await Promise.all([...want.entries()].slice(0, 6).map(async ([l, socks]) => {
      let text = '';
      try {
        text = l === meta.src ? seg.src : await geminiText(this.env,
          `Translate this sentence from a live Islamic lecture into natural ${LANG_NAMES[l]}, using the correct Islamic terms. ` +
          `Return only the translation.\n\nOriginal (${LANG_NAMES[meta.src] || meta.src}): ${seg.src}\nReference translation (${LANG_NAMES[meta.tgt] || meta.tgt}): ${seg.ar}`);
      } catch (_) {}
      if (!text) return;
      const msg = JSON.stringify({ t: 'seg', ...seg, ar: text, l });
      for (const ws of socks) this.send(ws, msg);
    }));
  }

  async webSocketMessage(ws, raw) {
    const tags = this.ctx.getTags(ws);
    if (!tags.includes('host')) {
      // المتابع يرسل شيئًا واحدًا فقط: اللغة التي يريدها
      try {
        const m = JSON.parse(raw);
        if (m.t === 'lang' && (m.l === '' || LANG_NAMES[m.l])) {
          ws.serializeAttachment({ l: m.l });
          const meta = await this.meta();
          const segs = (await this.ctx.storage.get('segs')) || [];
          if (meta && m.l && m.l !== meta.tgt) for (const seg of segs.slice(-6)) await this.fanOut(meta, seg);
          else if (meta) this.send(ws, { t: 'snap', title: meta.title, src: meta.src, tgt: meta.tgt, ended: meta.ended, segs, partial: this.partial });
        }
      } catch (_) {}
      return;
    }
    if (typeof raw !== 'string' || raw.length > 60000) return;
    let m;
    try {
      m = JSON.parse(raw);
    } catch (_) {
      return;
    }
    const meta = await this.meta();
    if (!meta) return;
    if (m.t === 'meta') {
      meta.title = String(m.title || '').slice(0, 200);
      meta.src = String(m.src || '').slice(0, 8);
      meta.tgt = String(m.tgt || '').slice(0, 8);
      await this.ctx.storage.put('meta', meta);
      this.broadcast({ t: 'meta', title: meta.title, src: meta.src, tgt: meta.tgt });
    } else if (m.t === 'seg') {
      const segs = (await this.ctx.storage.get('segs')) || [];
      const i = Number(m.i) | 0;
      if (i < 0 || i > 3000) return;
      const seg = { i, ar: String(m.ar || '').slice(0, 4000), src: String(m.src || '').slice(0, 4000) };
      if (m.vq) seg.vq = String(m.vq).slice(0, 8000);
      if (m.vr) seg.vr = String(m.vr).slice(0, 200);
      if (m.ve) seg.ve = String(m.ve).slice(0, 8000);
      const at = segs.findIndex((x) => x.i === i);
      if (at >= 0) segs[at] = seg;
      else segs.push(seg);
      if (segs.length > 800) segs.splice(0, segs.length - 800);
      await this.ctx.storage.put('segs', segs);
      this.partial = '';
      // من لم يختر لغة أخرى تصله الجملة كما هي، والباقون تصلهم مترجمة إلى لغتهم
      const plain = JSON.stringify({ t: 'seg', ...seg });
      for (const w of this.watchers()) {
        const l = this.langOf(w);
        if (!l || l === meta.tgt) this.send(w, plain);
      }
      await this.fanOut(meta, seg);
      await stats(this.env).fetch('https://s/add?k=segs');
    } else if (m.t === 'partial') {
      this.partial = String(m.ar || '').slice(0, 2000);
      this.broadcast({ t: 'partial', ar: this.partial });
    } else if (m.t === 'end') {
      meta.ended = true;
      await this.ctx.storage.put('meta', meta);
      this.broadcast({ t: 'end' });
      await this.ctx.storage.setAlarm(Date.now() + 3600 * 1000);
    } else if (m.t === 'ping') {
      this.send(ws, { t: 'pong' });
    }
  }

  async webSocketClose(ws) {
    try { ws.close(); } catch (_) {}
    if (this.ctx.getTags(ws).includes('watch')) this.count();
  }

  async webSocketError(ws) {
    await this.webSocketClose(ws);
  }

  async alarm() {
    // البث القديم يُحذف وحده بعد انتهائه
    for (const ws of this.ctx.getWebSockets()) {
      try { ws.close(1000, 'ended'); } catch (_) {}
    }
    await this.ctx.storage.deleteAll();
  }
}

export class Stats {
  constructor(ctx, env) {
    this.ctx = ctx;
  }

  async fetch(req) {
    const url = new URL(req.url);
    const mk = 'm:' + month();
    const cur = (await this.ctx.storage.get(mk)) || { rooms: 0, watch: 0, segs: 0, peak: 0 };
    const path = url.pathname.slice(1);
    if (path === 'add') {
      const k = url.searchParams.get('k');
      if (k in cur) cur[k] += 1;
      await this.ctx.storage.put(mk, cur);
      return json({ ok: true });
    }
    if (path === 'peak') {
      const n = Number(url.searchParams.get('n')) || 0;
      if (n > cur.peak) {
        cur.peak = n;
        await this.ctx.storage.put(mk, cur);
      }
      return json({ ok: true });
    }
    if (path === 'allow') {
      return json({ allow: cur.watch < MONTHLY_WATCH_LIMIT });
    }
    if (path === 'all') {
      const all = await this.ctx.storage.list({ prefix: 'm:' });
      const months = [];
      for (const [k, v] of all) months.push({ month: k.slice(2), ...v });
      months.sort((a, b) => (a.month < b.month ? 1 : -1));
      return json({ now: month(), limit: MONTHLY_WATCH_LIMIT, months });
    }
    return json({ error: 'not found' }, 404);
  }
}

// ═════════════ ترجمة نصية عامة (للبث بعدة لغات) ═════════════
async function geminiText(env, prompt) {
  for (const model of goodModel ? [goodModel, ...MODELS.filter((m) => m !== goodModel)] : MODELS) {
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${env.GEMINI_KEY}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ contents: [{ parts: [{ text: prompt }] }], generationConfig: { temperature: 0.2 } }),
    });
    if (r.ok) {
      goodModel = model;
      const j = await r.json();
      return j?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || '';
    }
    if (r.status !== 404 && r.status !== 400) break;
  }
  return '';
}

const LANG_NAMES = { ar: 'Arabic', en: 'English', fr: 'French', es: 'Spanish', de: 'German', it: 'Italian', tr: 'Turkish', id: 'Indonesian',
  ms: 'Malay', sw: 'Swahili', ur: 'Urdu', fa: 'Persian', hi: 'Hindi', bn: 'Bengali', ru: 'Russian', zh: 'Simplified Chinese', ja: 'Japanese' };

// ═════════════ قراءة الترجمة بصوت طبيعي ═════════════
const TTS_MODELS = ['gemini-3.1-flash-tts-preview', 'gemini-2.5-flash-preview-tts'];
let goodTts = null;

function wav(pcm, rate = 24000) {
  const h = new DataView(new ArrayBuffer(44));
  const w = (o, t) => { for (let i = 0; i < t.length; i++) h.setUint8(o + i, t.charCodeAt(i)); };
  w(0, 'RIFF'); h.setUint32(4, 36 + pcm.length, true); w(8, 'WAVEfmt '); h.setUint32(16, 16, true);
  h.setUint16(20, 1, true); h.setUint16(22, 1, true); h.setUint32(24, rate, true); h.setUint32(28, rate * 2, true);
  h.setUint16(32, 2, true); h.setUint16(34, 16, true); w(36, 'data'); h.setUint32(40, pcm.length, true);
  const out = new Uint8Array(44 + pcm.length);
  out.set(new Uint8Array(h.buffer), 0);
  out.set(pcm, 44);
  return out;
}

async function tts(req, env) {
  if (!env.GEMINI_KEY) return json({ error: 'no key' }, 503);
  let text;
  try {
    text = String((await req.json()).text || '').slice(0, 1200);
  } catch (_) {
    return json({ error: 'bad body' }, 400);
  }
  if (!text.trim()) return json({ error: 'bad body' }, 400);
  for (const model of goodTts ? [goodTts, ...TTS_MODELS.filter((m) => m !== goodTts)] : TTS_MODELS) {
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${env.GEMINI_KEY}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        contents: [{ parts: [{ text: 'Read this calmly and clearly, like an interpreter: ' + text }] }],
        generationConfig: { responseModalities: ['AUDIO'], speechConfig: { voiceConfig: { prebuiltVoiceConfig: { voiceName: 'Charon' } } } },
      }),
    });
    if (!r.ok) {
      if (r.status === 404 || r.status === 400) continue;
      return json({ error: 'tts ' + r.status }, 502);
    }
    const j = await r.json();
    const b64 = j?.candidates?.[0]?.content?.parts?.find((p) => p.inlineData)?.inlineData?.data;
    if (!b64) return json({ error: 'empty' }, 502);
    goodTts = model;
    const bin = atob(b64);
    const pcm = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) pcm[i] = bin.charCodeAt(i);
    return new Response(wav(pcm), { headers: { 'content-type': 'audio/wav' } });
  }
  return json({ error: 'tts unavailable' }, 502);
}

// ═════════════ مكتبة الخطب العامة (نصوص) ═════════════
//   POST /lib/publish   (التطبيق) ينشر خطبة بمعلوماتها ونصها
//   GET  /lib/list?q=   قائمة بالأحدث، مع بحث باسم الشيخ أو المسجد أو الموضوع
//   GET  /lib/get?id=   خطبة كاملة
//   POST /lib/report?id=  بلاغ عن محتوى (ثلاثة بلاغات تُخفيها حتى يراجعها المطوّر)
//   POST /lib/delete?id=&code=  حذف (المطوّر)
export class Library {
  constructor(ctx, env) {
    this.ctx = ctx;
  }

  async fetch(req) {
    const url = new URL(req.url);
    const path = url.pathname.slice(5);
    const st = this.ctx.storage;
    if (path === 'publish' && req.method === 'POST') {
      if (req.headers.get('x-app') !== APP_HEADER) return json({ error: 'forbidden' }, 403);
      const raw = await req.text();
      if (raw.length > 900000) return json({ error: 'too long' }, 413);
      let b;
      try { b = JSON.parse(raw); } catch (_) { return json({ error: 'bad body' }, 400); }
      const str = (v, n) => String(v || '').trim().slice(0, n);
      const e = { id: rnd(8), at: Date.now(), title: str(b.title, 160), sheikh: str(b.sheikh, 100), mosque: str(b.mosque, 120),
        city: str(b.city, 120), date: str(b.date, 10), friday: Number(b.friday) | 0, src: str(b.src, 8), tgt: str(b.tgt, 8),
        lat: Number(b.lat), lng: Number(b.lng), dur: Number(b.dur) | 0, n: 0, reports: 0, summary: str(b.summary, 600) };
      if (!e.title || !e.sheikh || !e.mosque || !isFinite(e.lat) || !isFinite(e.lng)) return json({ error: 'missing' }, 400);
      const segs = Array.isArray(b.segs) ? b.segs.slice(0, 1500).map((x) => ({ t: Number(x.t) | 0, ar: str(x.ar, 3000), src: str(x.src, 3000) })) : [];
      if (segs.length < 3) return json({ error: 'empty' }, 400);
      e.n = segs.length;
      const index = (await st.get('index')) || [];
      index.unshift(e);
      if (index.length > 2000) index.length = 2000;
      await st.put('index', index);
      // النص يُحفظ قطعًا صغيرة (حدّ القيمة الواحدة في التخزين)
      for (let i = 0; i * 100 < segs.length; i++) await st.put(`s:${e.id}:${i}`, segs.slice(i * 100, i * 100 + 100));
      return json({ id: e.id });
    }
    if (path === 'list') {
      const q = (url.searchParams.get('q') || '').trim().toLowerCase();
      const index = ((await st.get('index')) || []).filter((e) => e.reports < 3);
      const hit = q ? index.filter((e) => [e.title, e.sheikh, e.mosque, e.city].some((x) => x.toLowerCase().includes(q))) : index;
      return json({ items: hit.slice(0, 60), total: hit.length });
    }
    if (path === 'get') {
      const id = url.searchParams.get('id') || '';
      const e = ((await st.get('index')) || []).find((x) => x.id === id);
      if (!e) return json({ error: 'not found' }, 404);
      const segs = [];
      for (const [, v] of await st.list({ prefix: `s:${id}:` })) segs.push(...v);
      segs.sort((a, b) => a.t - b.t);
      return json({ ...e, segs });
    }
    if (path === 'report' && req.method === 'POST') {
      const id = url.searchParams.get('id') || '';
      const index = (await st.get('index')) || [];
      const e = index.find((x) => x.id === id);
      if (e) { e.reports += 1; await st.put('index', index); }
      return json({ ok: true });
    }
    if (path === 'delete' && req.method === 'POST') {
      if ((await sha256((url.searchParams.get('code') || '').trim().toUpperCase())) !== DEV_HASH) return json({ error: 'forbidden' }, 403);
      const id = url.searchParams.get('id') || '';
      const index = ((await st.get('index')) || []).filter((x) => x.id !== id);
      await st.put('index', index);
      for (const [k] of await st.list({ prefix: `s:${id}:` })) await st.delete(k);
      return json({ ok: true });
    }
    return json({ error: 'not found' }, 404);
  }
}
