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

  async webSocketMessage(ws, raw) {
    const tags = this.ctx.getTags(ws);
    if (!tags.includes('host')) return; // المتابع لا يرسل شيئًا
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
      this.broadcast({ t: 'seg', ...seg });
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
