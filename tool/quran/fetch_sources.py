"""ينزّل مصادر ملفات القرآن مرة واحدة (يعمل في GitHub Actions)، ثم يبني منها build_quran.py.

- نص المصحف وعدة ترجمات إنجليزية من api.alquran.cloud
- «المختصر في التفسير» بالعربية والإنجليزية من مكتبة تطبيق «تبيان القرآن»
"""
import json
import os
import sys
import time
import urllib.request

OUT = sys.argv[1] if len(sys.argv) > 1 else 'qdata'
os.makedirs(OUT, exist_ok=True)
UA = {'User-Agent': 'Mozilla/5.0 (masjid-translate build)'}

# صحيح إنترناشونال للعرض، والبقية للتعرّف على الآية أيًّا كانت الترجمة التي يقرأ منها الخطيب
TRANSLATIONS = ['en.sahih', 'en.yusufali', 'en.pickthall', 'en.hilali', 'en.maududi', 'en.wahiduddin',
                'en.shakir', 'en.asad', 'en.arberry', 'en.itani', 'en.qaribullah']
LIB = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/library'


def fetch(url, tries=6):
    last = None
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
                return r.read()
        except Exception as e:  # noqa
            last = e
            print('retry', url, e)
            time.sleep(2 + i * 3)
    raise RuntimeError(f'failed {url}: {last}')


def edition(name):
    return json.loads(fetch(f'https://api.alquran.cloud/v1/quran/{name}'))['data']['surahs']


def strip_basmala(text, surah, ayah, uthmani):
    if ayah != 1 or surah in (1, 9):
        return text
    t = text.lstrip('﻿')
    w = t.split(' ')
    if (uthmani and 'بِسْمِ' in w[0]) or (not uthmani and w[0] in ('بسم', 'بِسْمِ')):
        return ' '.join(w[4:]).strip()
    return t


def save(name, obj):
    with open(os.path.join(OUT, name), 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False)


uth, clean = edition('quran-uthmani'), edition('quran-simple-clean')
rows, cl = [], []
for s, sc in zip(uth, clean):
    for a, ac in zip(s['ayahs'], sc['ayahs']):
        n, k = s['number'], a['numberInSurah']
        rows.append([n, k, a['page'], a['juz'], a['hizbQuarter'], 0, strip_basmala(a['text'], n, k, True)])
        cl.append(strip_basmala(ac['text'], n, k, False))
assert len(rows) == 6236
save('quran.json', {'a': rows, 'c': cl})

for ed in TRANSLATIONS:
    try:
        lst = [a['text'] for s in edition(ed) for a in s['ayahs']]
        if len(lst) == 6236:
            save(f'{ed}.json', lst)
            print('ok', ed)
    except Exception as e:  # ترجمة غير متاحة لا توقف البناء، إلا الأولى
        if ed == 'en.sahih':
            raise
        print('skip', ed, e)

for f in ('mukhtasar', 'mk_en'):
    with open(os.path.join(OUT, f'{f}.json.gz'), 'wb') as o:
        o.write(fetch(f'{LIB}/{f}.json.gz'))
