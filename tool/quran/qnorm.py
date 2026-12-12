"""تقسيم الكلام إلى كلمات مجرّدة، ومطابقته بآيات القرآن.

هذا الملف نسخة طبق الأصل من منطق lib/quran.dart، يُستعمل لبناء الفهرس ولاختباره.
"""
import math
import re

EN_STOP = set('''
a an the and or but if then so of to in on at by for from with without into onto upon about as than that this
these those there here which who whom whose what when where why how is are was were be been being am do does did
done have has had having will would shall should can could may might must not no nor it its it's he him his she
her hers they them their theirs we us our ours i me my mine you your yours ye thee thou thy thine unto hath doth
art shalt wilt hast dost indeed verily also only all any some such very own same other each every
just even yet up out over under again further once both few more most lest whoever whatever except
said say says saying let make made
'''.split())

# الترجمات تختلف: «god» و«deity» و«Allah» كلها كلمة واحدة هنا
EN_MAP = {'god': 'allah', 'gods': 'allah', 'deity': 'allah', 'deities': 'allah',
          'allahs': 'allah', 'lords': 'lord'}


def en_stem(w):
    if len(w) > 4 and w.endswith('ies'):
        w = w[:-3] + 'y'
    elif len(w) > 5 and w.endswith('ing'):
        w = w[:-3]
    elif len(w) > 5 and w.endswith('eth'):
        w = w[:-3]
    elif len(w) > 4 and w.endswith('ed'):
        w = w[:-2]
    elif len(w) > 4 and w.endswith('es'):
        w = w[:-2]
    elif len(w) > 3 and w.endswith('s') and not w.endswith('ss'):
        w = w[:-1]
    if len(w) > 5 and w.endswith('ly'):
        w = w[:-2]
    if len(w) > 5 and w.endswith('er'):
        w = w[:-2]
    if len(w) > 4 and w.endswith('e'):
        w = w[:-1]
    return w


_EN_KEEP = re.compile(r'[^a-z]+')


def en_tokens(text):
    t = (text or '').lower().replace('’', '').replace("'", '')
    out = []
    for w in _EN_KEEP.split(t):
        if not w or w in EN_STOP:
            continue
        w = EN_MAP.get(w, w)
        if len(w) < 3:
            continue
        out.append(en_stem(w))
    return out


AR_STOP = set('''
من في على الى عن ان او ثم ما لا لم لن هو هي هم هن انا نحن انت انتم ذلك هذا هذه هؤلاء اولئك الذين الذي التي
اللاتي قد كان كانت كانوا يكون يا اذا اذ إن لو بل كل بعض حتى عند منه منهم فيه فيها عليه عليهم لهم له لكم انه انهم
ومن وما ولا وهو وهم فلا فما بما لما مما عما كما الا اي ايها
'''.split())


def ar_norm_chars(t):
    """يحذف التشكيل ويوحّد الألفات والياء والتاء المربوطة."""
    b = []
    for ch in t or '':
        o = ord(ch)
        if 0x064B <= o <= 0x065F or o == 0x0670 or 0x06D6 <= o <= 0x06ED or o == 0x0640:
            continue
        if ch in 'ٱأإآ':
            ch = 'ا'
        elif ch == 'ى':
            ch = 'ي'
        elif ch == 'ة':
            ch = 'ه'
        elif ch == 'ؤ':
            ch = 'و'
        elif ch == 'ئ':
            ch = 'ي'
        if not ('ء' <= ch <= 'ي'):
            ch = ' '
        b.append(ch)
    return ''.join(b)


AR_STOP = {ar_norm_chars(w) for w in AR_STOP}
AR_PRE = ('وال', 'فال', 'بال', 'كال', 'لل', 'ال')
AR_ALLAH = {'الله', 'بالله', 'لله', 'والله', 'فالله', 'تالله', 'ولله', 'فلله', 'اللهم'}


def ar_stem(w):
    if w in AR_ALLAH:
        return 'الله'
    for p in AR_PRE:
        if w.startswith(p) and len(w) - len(p) >= 2:
            return w[len(p):]
    if len(w) >= 5 and w[0] in 'وف':
        return w[1:]
    return w


def ar_tokens(text):
    out = []
    for w in ar_norm_chars(text).split():
        if w in AR_STOP or len(w) < 2:
            continue
        w = ar_stem(w)
        if len(w) < 2:
            continue
        out.append(w)
    return out


WINDOWS = ((0, 0), (0, 1), (-1, 0), (0, 2), (-1, 1), (-2, 0))


class Matcher:
    """يبحث عن الآية التي قالها المتكلّم. نسخة اختبار مطابقة لـ lib/quran.dart."""

    MAX_DF = 400  # الكلمات الشائعة جدًا لا تُرشّح آيات

    def __init__(self, words, versions):
        self.words = words
        self.pos = {w: i for i, w in enumerate(words)}
        self.vs = versions  # [نسخة][آية] = أرقام كلمات
        n = len(versions[0])
        df = [0] * len(words)
        self.post = [[] for _ in words]
        for a in range(n):
            seen = set()
            for v in versions:
                seen.update(v[a])
            for w in seen:
                df[w] += 1
                self.post[w].append(a)
        self.idf = [math.log((n + 1) / (d + 0.5)) for d in df]
        self.df = df

    def _feat(self, q, qset, qw, at):
        aset = set(at)
        hit = [w for w in qset if w in aset]
        mw = sum(self.idf[w] for w in hit)
        aw = sum(self.idf[w] for w in aset)
        pairs = set(zip(at, at[1:]))
        big = sum(1 for p in zip(q, q[1:]) if p in pairs)
        cov_a = mw / aw if aw else 0
        cov_q = mw / qw if qw else 0
        ok = big >= 2 and (
            (len(hit) >= 4 and cov_a >= 0.6 and cov_q >= 0.45)
            or (len(hit) >= 3 and cov_a >= 0.8 and cov_q >= 0.8)
            or (len(hit) >= 6 and cov_q >= 0.8 and big >= 3)
            or (len(hit) >= 5 and cov_q >= 0.9 and big >= 4)
            or (len(hit) >= 4 and cov_q >= 0.95 and big >= 3))
        return ok, 2 * cov_q + cov_a + 0.05 * big, cov_a, cov_q, big

    def match(self, toks):
        q = [self.pos[w] for w in toks if w in self.pos]
        qset = set(q)
        if len(qset) < 3:
            return None
        score = {}
        for w in set(q):
            if self.df[w] > self.MAX_DF:
                continue
            for a in self.post[w]:
                score[a] = score.get(a, 0) + self.idf[w]
        if not score:
            return None
        qw = sum(self.idf[w] for w in qset)
        n = len(self.vs[0])
        found = {}
        for a in sorted(score, key=lambda k: -score[k])[:12]:
            # الآية وحدها، أو مع ما حولها إلى ثلاث آيات (إذا قرأ الخطيب أكثر من آية)
            for lo, hi in WINDOWS:
                lo, hi = a + lo, a + hi
                if lo < 0 or hi >= n:
                    continue
                best = None
                for v in self.vs:
                    at = [w for k in range(lo, hi + 1) for w in v[k]]
                    f = self._feat(q, qset, qw, at)
                    # عدة آيات معًا: يجب أن تكون مقروءة في أغلبها، لا كلمات متفرقة منها
                    if f[0] and hi > lo and f[2] < 0.5:
                        continue
                    if f[0] and (best is None or f[1] > best[1]):
                        best = f
                if best and (lo == hi or best[1] > found.get((a, a), (0,))[0] + 0.15):
                    found[(lo, hi)] = best[1:]
        if not found:
            return None
        rank = sorted(found.items(), key=lambda kv: -kv[1][0])
        top = rank[0]
        # إذا تقاربت آيتان مختلفتان (عبارة تتكرر في القرآن) فلا نجزم بواحدة
        for other in rank[1:]:
            overlap = not (other[0][1] < top[0][0] or other[0][0] > top[0][1])
            if not overlap and other[1][0] >= top[1][0] - 0.08:
                return None
        return top[0] + top[1]
