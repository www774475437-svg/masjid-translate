"""اسم التطبيق على الشاشة الرئيسية ونصوص طلب الإذن، بكل لغة (InfoPlist.strings).
patch_ios.py يكتبها في ios/Runner/<lang>.lproj، وios_lproj.rb يضيفها إلى مشروع Xcode."""

# (الاسم تحت الأيقونة، سبب طلب الميكروفون، سبب طلب التعرف على الكلام)
S = {
    'ar': ('ترجمة المسجد', 'يستمع التطبيق إلى المحاضر ليحوّل كلامه إلى نص ويترجمه، ويسجّل الصوت لتعيد سماعه.',
           'يحوّل التطبيق كلام المحاضر إلى نص ليترجمه.'),
    'en': ('Masjid Translate', 'The app listens to the speaker to turn the speech into text, translate it, and record it for you.',
           'The app turns the speaker\'s words into text in order to translate them.'),
    'fr': ('Mosquée Trad', 'L\'application écoute l\'orateur pour transcrire, traduire et enregistrer ses paroles.',
           'L\'application transforme les paroles de l\'orateur en texte pour les traduire.'),
    'es': ('Mezquita Trad', 'La app escucha al orador para convertir su voz en texto, traducirla y grabarla.',
           'La app convierte las palabras del orador en texto para traducirlas.'),
    'de': ('Moschee Übers.', 'Die App hört dem Redner zu, um seine Worte in Text umzuwandeln, zu übersetzen und aufzunehmen.',
           'Die App wandelt die Worte des Redners in Text um, um sie zu übersetzen.'),
    'it': ('Moschea Trad', 'L\'app ascolta l\'oratore per trasformare le sue parole in testo, tradurle e registrarle.',
           'L\'app trasforma le parole dell\'oratore in testo per tradurle.'),
    'tr': ('Cami Tercüme', 'Uygulama, konuşmacının sözlerini metne çevirmek, tercüme etmek ve kaydetmek için dinler.',
           'Uygulama, konuşmacının sözlerini tercüme etmek için metne dönüştürür.'),
    'id': ('Terjemah Masjid', 'Aplikasi mendengarkan penceramah untuk mengubah ucapannya menjadi teks, menerjemahkan, dan merekamnya.',
           'Aplikasi mengubah ucapan penceramah menjadi teks untuk diterjemahkan.'),
    'ms': ('Terjemah Masjid', 'Aplikasi mendengar penceramah untuk menukar ucapannya kepada teks, menterjemah dan merakamnya.',
           'Aplikasi menukar ucapan penceramah kepada teks untuk diterjemahkan.'),
    'ur': ('مسجد ترجمہ', 'ایپ مقرر کی بات سنتی ہے تاکہ اسے متن میں بدل کر ترجمہ اور ریکارڈ کرے۔',
           'ایپ مقرر کی بات کو ترجمے کے لیے متن میں بدلتی ہے۔'),
    'hi': ('मस्जिद अनुवाद', 'ऐप वक्ता को सुनता है ताकि उनकी बात को पाठ में बदलकर अनुवाद और रिकॉर्ड कर सके।',
           'ऐप अनुवाद के लिए वक्ता की बात को पाठ में बदलता है।'),
    'bn': ('মসজিদ অনুবাদ', 'অ্যাপটি বক্তার কথা শোনে, যাতে তা লেখায় রূপান্তর, অনুবাদ ও রেকর্ড করা যায়।',
           'অনুবাদের জন্য অ্যাপটি বক্তার কথা লেখায় রূপান্তর করে।'),
    'ru': ('Перевод мечети', 'Приложение слушает лектора, чтобы превратить речь в текст, перевести и записать её.',
           'Приложение превращает речь лектора в текст для перевода.'),
    'zh': ('清真寺翻译', '应用会聆听讲者，把讲话转成文字、翻译并录音。', '应用会把讲者的话转成文字以便翻译。'),
    'ja': ('モスク翻訳', '話し手の声を文字にして翻訳し、録音するためにマイクを使います。', '話し手の言葉を翻訳するために文字に変換します。'),
    'fa': ('ترجمه مسجد', 'برنامه به سخنران گوش می‌دهد تا سخن او را به متن تبدیل، ترجمه و ضبط کند.',
           'برنامه سخن سخنران را برای ترجمه به متن تبدیل می‌کند.'),
    'sw': ('Tafsiri Msikiti', 'Programu inamsikiliza mzungumzaji ili kugeuza maneno yake kuwa maandishi, kuyatafsiri na kuyarekodi.',
           'Programu inageuza maneno ya mzungumzaji kuwa maandishi ili kuyatafsiri.'),
}

# أسماء مجلدات اللغات عند أبل
LPROJ = {'zh': 'zh-Hans'}


def esc(x):
    return x.replace('\\', '\\\\').replace('"', '\\"')


def write(runner_dir):
    import pathlib
    out = []
    for code, (name, mic, speech) in S.items():
        d = pathlib.Path(runner_dir) / f'{LPROJ.get(code, code)}.lproj'
        d.mkdir(parents=True, exist_ok=True)
        (d / 'InfoPlist.strings').write_text(
            f'"CFBundleDisplayName" = "{esc(name)}";\n"CFBundleName" = "{esc(name)}";\n'
            f'"NSMicrophoneUsageDescription" = "{esc(mic)}";\n"NSSpeechRecognitionUsageDescription" = "{esc(speech)}";\n',
            encoding='utf-8')
        out.append(LPROJ.get(code, code))
    return out
