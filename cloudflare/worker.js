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
