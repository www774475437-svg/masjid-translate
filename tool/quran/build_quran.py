"""يبني ملفات القرآن التي تُوضع داخل التطبيق (مرة واحدة، ثم تُحفظ في المستودع).

المدخلات (مجلد SRC):
  quran.json  نص المصحف العثماني والنص المجرد (من تطبيق «تبيان القرآن»)
  en.sahih.json  ترجمة صحيح إنترناشونال (تظهر للمستخدم)
  en.*.json      ترجمات إنجليزية أخرى إن وُجدت (يوسف علي، بكثال، الهلالي وخان...)،
                 تُستعمل للتعرّف على الآية أيًّا كانت الترجمة التي يقرأ منها الخطيب
  mukhtasar.json.gz  «المختصر في التفسير» بالعربية
  mk_en.json.gz      «المختصر في التفسير» بالإنجليزية

المخرجات (assets/quran):
  quran.json.gz       النص العثماني والترجمة وأسماء السور وفهرس البحث المقسّم مسبقًا
  tafsir_ar.json.gz   المختصر في التفسير (عربي)
  tafsir_en.json.gz   المختصر في التفسير (إنجليزي)

قواعد التقسيم هنا مطابقة حرفًا لحرف لما في lib/quran.dart (normEn / normAr)،
فإن غُيّرت هنا وجب تغييرها هناك.

الاستعمال: python3 tool/quran/build_quran.py SRC_DIR
"""
import glob
import gzip
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from qnorm import en_tokens, ar_tokens  # noqa: E402

SRC = sys.argv[1] if len(sys.argv) > 1 else 'qdata'
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'quran')
os.makedirs(OUT, exist_ok=True)

NAMES_AR = [
    'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام', 'الأعراف', 'الأنفال', 'التوبة', 'يونس',
    'هود', 'يوسف', 'الرعد', 'إبراهيم', 'الحجر', 'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه',
    'الأنبياء', 'الحج', 'المؤمنون', 'النور', 'الفرقان', 'الشعراء', 'النمل', 'القصص', 'العنكبوت', 'الروم',
    'لقمان', 'السجدة', 'الأحزاب', 'سبأ', 'فاطر', 'يس', 'الصافات', 'ص', 'الزمر', 'غافر',
    'فصلت', 'الشورى', 'الزخرف', 'الدخان', 'الجاثية', 'الأحقاف', 'محمد', 'الفتح', 'الحجرات', 'ق',
    'الذاريات', 'الطور', 'النجم', 'القمر', 'الرحمن', 'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة',
    'الصف', 'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك', 'القلم', 'الحاقة', 'المعارج',
    'نوح', 'الجن', 'المزمل', 'المدثر', 'القيامة', 'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس',
    'التكوير', 'الانفطار', 'المطففين', 'الانشقاق', 'البروج', 'الطارق', 'الأعلى', 'الغاشية', 'الفجر', 'البلد',
    'الشمس', 'الليل', 'الضحى', 'الشرح', 'التين', 'العلق', 'القدر', 'البينة', 'الزلزلة', 'العاديات',
    'القارعة', 'التكاثر', 'العصر', 'الهمزة', 'الفيل', 'قريش', 'الماعون', 'الكوثر', 'الكافرون', 'النصر',
    'المسد', 'الإخلاص', 'الفلق', 'الناس',
]
NAMES_EN = [
    'Al-Fatihah', 'Al-Baqarah', 'Al-Imran', 'An-Nisa', "Al-Ma'idah", "Al-An'am", "Al-A'raf", 'Al-Anfal',
    'At-Tawbah', 'Yunus', 'Hud', 'Yusuf', "Ar-Ra'd", 'Ibrahim', 'Al-Hijr', 'An-Nahl', "Al-Isra'", 'Al-Kahf',
    'Maryam', 'Ta-Ha', "Al-Anbiya'", 'Al-Hajj', "Al-Mu'minun", 'An-Nur', 'Al-Furqan', "Ash-Shu'ara'",
    'An-Naml', 'Al-Qasas', "Al-'Ankabut", 'Ar-Rum', 'Luqman', 'As-Sajdah', 'Al-Ahzab', "Saba'", 'Fatir',
    'Ya-Sin', 'As-Saffat', 'Sad', 'Az-Zumar', 'Ghafir', 'Fussilat', 'Ash-Shura', 'Az-Zukhruf', 'Ad-Dukhan',
    'Al-Jathiyah', 'Al-Ahqaf', 'Muhammad', 'Al-Fath', 'Al-Hujurat', 'Qaf', 'Adh-Dhariyat', 'At-Tur',
    'An-Najm', 'Al-Qamar', 'Ar-Rahman', "Al-Waqi'ah", 'Al-Hadid', 'Al-Mujadilah', 'Al-Hashr',
    'Al-Mumtahanah', 'As-Saff', "Al-Jumu'ah", 'Al-Munafiqun', 'At-Taghabun', 'At-Talaq', 'At-Tahrim',
    'Al-Mulk', 'Al-Qalam', 'Al-Haqqah', "Al-Ma'arij", 'Nuh', 'Al-Jinn', 'Al-Muzzammil', 'Al-Muddaththir',
    'Al-Qiyamah', 'Al-Insan', 'Al-Mursalat', "An-Naba'", "An-Nazi'at", "'Abasa", 'At-Takwir', 'Al-Infitar',
    'Al-Mutaffifin', 'Al-Inshiqaq', 'Al-Buruj', 'At-Tariq', "Al-A'la", 'Al-Ghashiyah', 'Al-Fajr',
    'Al-Balad', 'Ash-Shams', 'Al-Layl', 'Ad-Duha', 'Ash-Sharh', 'At-Tin', "Al-'Alaq", 'Al-Qadr',
    'Al-Bayyinah', 'Az-Zalzalah', "Al-'Adiyat", "Al-Qari'ah", 'At-Takathur', "Al-'Asr", 'Al-Humazah',
    'Al-Fil', 'Quraysh', "Al-Ma'un", 'Al-Kawthar', 'Al-Kafirun', 'An-Nasr', 'Al-Masad', 'Al-Ikhlas',
    'Al-Falaq', 'An-Nas',
]
assert len(NAMES_AR) == 114 and len(NAMES_EN) == 114


def vocab_index(versions):
    """versions: قائمة نسخ، كل نسخة قائمة آيات، وكل آية قائمة كلمات.
    يعيد معجمًا واحدًا مرتّبًا حسب الشيوع، وكل نسخة بأرقام كلماتها."""
    freq = {}
    for lists in versions:
        for toks in lists:
            for w in toks:
                freq[w] = freq.get(w, 0) + 1
    words = sorted(freq, key=lambda w: (-freq[w], w))
    pos = {w: i for i, w in enumerate(words)}
    return words, [[[pos[w] for w in toks] for toks in lists] for lists in versions]


def dump_gz(name, obj):
    p = os.path.join(OUT, name)
    data = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    with open(p, 'wb') as f:
        # mtime=0 حتى لا يتغيّر الملف إذا أُعيد بناؤه بلا تغيير
        with gzip.GzipFile(fileobj=f, mode='wb', compresslevel=9, mtime=0) as g:
            g.write(data)
    print('wrote', name, os.path.getsize(p))


def main():
    q = json.load(open(os.path.join(SRC, 'quran.json'), encoding='utf-8'))
    rows, clean = q['a'], q['c']
    en = json.load(open(os.path.join(SRC, 'en.sahih.json'), encoding='utf-8'))
    others = []
    for f in sorted(glob.glob(os.path.join(SRC, 'en.*.json'))):
        if f.endswith('en.sahih.json'):
            continue
        lst = json.load(open(f, encoding='utf-8'))
        if len(lst) == 6236:
            others.append(lst)
            print('extra translation', os.path.basename(f))
    taf_ar = json.load(gzip.open(os.path.join(SRC, 'mukhtasar.json.gz')))
    taf_en = json.load(gzip.open(os.path.join(SRC, 'mk_en.json.gz')))
    assert len(rows) == len(clean) == len(en) == len(taf_ar) == len(taf_en) == 6236

    counts = [0] * 114
    for r in rows:
        counts[r[0] - 1] = max(counts[r[0] - 1], r[1])
    assert sum(counts) == 6236

    en_words, en_ix = vocab_index([[en_tokens(t) for t in lst] for lst in [en] + others])
    ar_words, ar_ix = vocab_index([[ar_tokens(t) for t in clean]])
    dump_gz('quran.json.gz', {
        'v': 1,
        'counts': counts,
        'names_ar': NAMES_AR,
        'names_en': NAMES_EN,
        'uth': [r[6] for r in rows],
        'en': en,
        'en_words': en_words,
        'en_ix': en_ix,
        'ar_words': ar_words,
        'ar_ix': ar_ix,
    })
    dump_gz('tafsir_ar.json.gz', [(t or '').strip() for t in taf_ar])
    dump_gz('tafsir_en.json.gz', [(t or '').strip() for t in taf_en])


if __name__ == '__main__':
    main()
