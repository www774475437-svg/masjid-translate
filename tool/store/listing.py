"""صفحة «ترجمة المسجد» في متجر أبل بكل لغة: الاسم، العنوان الفرعي، الكلمات المفتاحية، النص الترويجي، الوصف،
وعناوين الصور الخمس (مباشر، الترجمة والأصل، اللغات، السجل، البدء)."""

# رمز لغة التطبيق -> رمز لغة متجر أبل
LOC = {
    'ar': 'ar-SA', 'en': 'en-US', 'fr': 'fr-FR', 'es': 'es-ES', 'de': 'de-DE', 'it': 'it', 'tr': 'tr', 'id': 'id',
    'ms': 'ms', 'ur': 'ur', 'hi': 'hi', 'bn': 'bn-BD', 'ru': 'ru', 'zh': 'zh-Hans', 'ja': 'ja',
}

SHOTS = ['live', 'session', 'langs', 'history', 'start']

L = {
    'ar': dict(
        name='ترجمة المسجد',
        sub='ترجمة فورية للخطب والدروس',
        kw='ترجمة,مسجد,خطبة,جمعة,درس,محاضرة,مترجم,فوري,مباشر,صوت,إسلام,دعوة,ذكاء,تفريغ,ترجمة صوتية,مسلم',
        promo='اجلس في المسجد وافهم كل كلمة: تظهر ترجمة الخطيب جملةً جملة وهو يتكلم، وتُحفظ المحاضرة بالترجمة والأصل والصوت.',
        desc='''ترجمة المسجد يساعدك على فهم الدروس وخطب الجمعة والمحاضرات بلغتك، مباشرةً وأنت جالس في المسجد.

• ترجمة فورية: ضع الهاتف قريبًا من مكبّر الصوت، فتظهر الترجمة جملةً جملة وهو يتكلم.
• 18 لغة في الاتجاهين: العربية والإنجليزية والأردية والفرنسية والتركية والإندونيسية والملايوية والفارسية والبنغالية والهندية والروسية والصينية واليابانية وغيرها.
• الترجمة والأصل معًا: كل محاضرة تُحفظ في السجل بترجمتها ونصّها الأصلي، وتختار عرض أحدهما أو كليهما.
• التسجيل الصوتي: احفظ صوت المحاضرة واضغط على أي جملة لتسمعها من موضعها.
• المشاركة: شارك المحاضرة نصًا أو ملفًا أو تسجيلًا صوتيًا، وانسخ أي جملة.
• علِّم الجمل المهمة لترجع إليها، وعدّل الترجمة إن شئت.
• تصميم مريح للعين، ووضع ليلي، وحجم خط تختاره، والشاشة تبقى مضيئة طوال المحاضرة.
• خيار لدقة أعلى: محرّك Deepgram للتعرف على الكلام، وGemini لترجمة تفهم المصطلحات الشرعية.

خصوصيتك محفوظة: لا حسابات ولا إعلانات، وكل محاضراتك على هاتفك فقط.''',
        caps=[('ترجمة فورية في المسجد', 'تظهر ترجمة الخطيب جملةً جملة وهو يتكلم'),
              ('الترجمة والأصل معًا', 'كل جملة بلغتك وبلغة المحاضر'),
              ('18 لغة في الاتجاهين', 'من الإنجليزية إلى العربية، ومن العربية إلى لغتك'),
              ('كل محاضرة محفوظة', 'بالنص والتسجيل الصوتي، وابحث فيها متى شئت'),
              ('ابدأ بلمسة واحدة', 'اختر اللغتين واضغط «ابدأ الترجمة»')]),
    'en': dict(
        name='Masjid Translate',
        sub='Live khutbah translation',
        kw='translate,translator,mosque,khutbah,jummah,sermon,lecture,islam,muslim,live,arabic,speech,quran',
        promo='Sit in the masjid and understand every word: the speaker is translated sentence by sentence as he speaks, and the lecture is saved with audio.',
        desc='''Masjid Translate helps you understand Friday sermons, lessons and lectures in your own language — live, while you sit in the masjid.

• Live translation: place your phone near the loudspeaker and the translation appears sentence by sentence as the speaker talks.
• 18 languages, both ways: Arabic, English, Urdu, French, Turkish, Indonesian, Malay, Persian, Bengali, Hindi, Russian, Chinese, Japanese and more.
• Translation and original together: every lecture is saved with its translation and original text — view either one or both.
• Audio recording: keep the lecture's audio and tap any sentence to hear it from that point.
• Sharing: share a lecture as text, as a file or as audio, and copy any sentence.
• Mark important sentences, and edit a translation whenever you like.
• Easy on the eyes: dark mode, adjustable text size, and the screen stays on during the lecture.
• For even higher accuracy: Deepgram speech recognition and Gemini translation that understands Islamic terms.

Private by design: no accounts, no ads — your lectures stay on your phone.''',
        caps=[('Live translation in the masjid', 'Each sentence appears translated as it is spoken'),
              ('Translation and original together', "Every sentence in your language and the speaker's"),
              ('18 languages, both ways', 'From English to Arabic, from Arabic to yours'),
              ('Every lecture saved', 'Text and audio, searchable any time'),
              ('Start with one tap', 'Choose the two languages and press Start')]),
    'fr': dict(
        name='Traduction de la mosquée',
        sub='Sermons traduits en direct',
        kw='traduction,traducteur,mosquée,khutba,sermon,vendredi,cours,islam,musulman,direct,arabe,voix,coran',
        promo="Assis à la mosquée, comprenez chaque mot : l'orateur est traduit phrase par phrase pendant qu'il parle, et le cours est enregistré.",
        desc='''Traduction de la mosquée vous aide à comprendre les sermons du vendredi, les cours et les conférences dans votre langue — en direct, à la mosquée.

• Traduction en direct : posez le téléphone près du haut-parleur, la traduction s'affiche phrase par phrase.
• 18 langues, dans les deux sens : arabe, anglais, ourdou, français, turc, indonésien, malais, persan, bengali, hindi, russe, chinois, japonais…
• Traduction et original ensemble : chaque cours est enregistré avec sa traduction et son texte original.
• Enregistrement audio : touchez une phrase pour l'écouter à partir de cet endroit.
• Partage : en texte, en fichier ou en audio ; copiez n'importe quelle phrase.
• Marquez les phrases importantes et modifiez une traduction si besoin.
• Mode sombre, taille du texte réglable, écran toujours allumé pendant le cours.
• Encore plus précis avec Deepgram et Gemini, qui comprend les termes islamiques.

Respect de la vie privée : sans compte ni publicité, tout reste sur votre téléphone.''',
        caps=[('Traduction en direct à la mosquée', "Chaque phrase s'affiche traduite pendant qu'elle est dite"),
              ('Traduction et original ensemble', "Chaque phrase dans votre langue et celle de l'orateur"),
              ('18 langues, dans les deux sens', "De l'arabe vers votre langue, et inversement"),
              ('Chaque cours est enregistré', 'Texte et audio, à retrouver à tout moment'),
              ('Commencez en un geste', 'Choisissez les deux langues et appuyez sur Commencer')]),
    'es': dict(
        name='Traducción de la mezquita',
        sub='Sermones y clases en directo',
        kw='traducción,traductor,mezquita,jutba,sermón,viernes,clase,islam,musulmán,directo,árabe,voz,corán',
        promo='Siéntate en la mezquita y entiende cada palabra: el orador se traduce frase a frase mientras habla, y la clase se guarda con audio.',
        desc='''Traducción de la mezquita te ayuda a entender los sermones del viernes, las clases y las conferencias en tu idioma — en directo, en la mezquita.

• Traducción en directo: pon el teléfono cerca del altavoz y la traducción aparece frase a frase.
• 18 idiomas en ambos sentidos: árabe, inglés, urdu, francés, turco, indonesio, malayo, persa, bengalí, hindi, ruso, chino, japonés y más.
• Traducción y original juntos: cada clase se guarda con su traducción y su texto original.
• Grabación de audio: toca una frase para escucharla desde ese punto.
• Comparte como texto, archivo o audio, y copia cualquier frase.
• Marca las frases importantes y edita una traducción cuando quieras.
• Modo oscuro, tamaño de texto ajustable y pantalla siempre encendida.
• Aún más precisión con Deepgram y con Gemini, que entiende los términos islámicos.

Privacidad ante todo: sin cuentas ni anuncios; todo queda en tu teléfono.''',
        caps=[('Traducción en directo en la mezquita', 'Cada frase aparece traducida mientras se dice'),
              ('Traducción y original juntos', 'Cada frase en tu idioma y en el del orador'),
              ('18 idiomas, en ambos sentidos', 'Del árabe a tu idioma, y al revés'),
              ('Cada clase guardada', 'Texto y audio, para buscar cuando quieras'),
              ('Empieza con un toque', 'Elige los dos idiomas y pulsa Empezar')]),
    'de': dict(
        name='Moschee-Übersetzung',
        sub='Predigten live übersetzt',
        kw='übersetzung,übersetzer,moschee,khutba,predigt,freitag,unterricht,islam,muslim,live,arabisch,koran',
        promo='Sitz in der Moschee und versteh jedes Wort: Der Redner wird Satz für Satz übersetzt, während er spricht – mit Aufnahme.',
        desc='''Moschee-Übersetzung hilft dir, Freitagspredigten, Unterricht und Vorträge in deiner Sprache zu verstehen – live, direkt in der Moschee.

• Live-Übersetzung: Leg das Handy in die Nähe des Lautsprechers, die Übersetzung erscheint Satz für Satz.
• 18 Sprachen in beide Richtungen: Arabisch, Englisch, Urdu, Französisch, Türkisch, Indonesisch, Malaiisch, Persisch, Bengalisch, Hindi, Russisch, Chinesisch, Japanisch und mehr.
• Übersetzung und Original zusammen: Jeder Vortrag wird mit Übersetzung und Originaltext gespeichert.
• Tonaufnahme: Tippe auf einen Satz, um ihn ab dieser Stelle zu hören.
• Teilen als Text, Datei oder Audio; jeden Satz kopieren.
• Wichtige Sätze markieren und Übersetzungen bearbeiten.
• Dunkelmodus, einstellbare Schriftgröße, Bildschirm bleibt an.
• Noch genauer mit Deepgram und Gemini, das islamische Begriffe versteht.

Privat: kein Konto, keine Werbung – alles bleibt auf deinem Handy.''',
        caps=[('Live-Übersetzung in der Moschee', 'Jeder Satz erscheint übersetzt, während er gesprochen wird'),
              ('Übersetzung und Original zusammen', 'Jeder Satz in deiner Sprache und der des Redners'),
              ('18 Sprachen, in beide Richtungen', 'Von Arabisch in deine Sprache und zurück'),
              ('Jeder Vortrag gespeichert', 'Text und Ton, jederzeit durchsuchbar'),
              ('Start mit einem Tipp', 'Zwei Sprachen wählen und Start drücken')]),
    'it': dict(
        name='Traduzione della moschea',
        sub='Sermoni e lezioni dal vivo',
        kw='traduzione,traduttore,moschea,khutba,sermone,venerdì,lezione,islam,musulmano,arabo,voce,corano',
        promo="Siediti in moschea e capisci ogni parola: l'oratore viene tradotto frase per frase mentre parla, con registrazione.",
        desc='''Traduzione della moschea ti aiuta a capire i sermoni del venerdì, le lezioni e le conferenze nella tua lingua — dal vivo, in moschea.

• Traduzione dal vivo: metti il telefono vicino all'altoparlante e la traduzione appare frase per frase.
• 18 lingue in entrambe le direzioni: arabo, inglese, urdu, francese, turco, indonesiano, malese, persiano, bengalese, hindi, russo, cinese, giapponese e altre.
• Traduzione e originale insieme: ogni lezione è salvata con la traduzione e il testo originale.
• Registrazione audio: tocca una frase per ascoltarla da quel punto.
• Condividi come testo, file o audio; copia qualsiasi frase.
• Segna le frasi importanti e modifica le traduzioni.
• Modalità scura, testo regolabile, schermo sempre acceso.
• Ancora più preciso con Deepgram e con Gemini, che capisce i termini islamici.

Privacy: niente account né pubblicità, tutto resta sul tuo telefono.''',
        caps=[('Traduzione dal vivo in moschea', 'Ogni frase appare tradotta mentre viene detta'),
              ('Traduzione e originale insieme', "Ogni frase nella tua lingua e in quella dell'oratore"),
              ('18 lingue, nei due sensi', "Dall'arabo alla tua lingua, e viceversa"),
              ('Ogni lezione salvata', 'Testo e audio, da cercare quando vuoi'),
              ('Inizia con un tocco', 'Scegli le due lingue e premi Inizia')]),
    'tr': dict(
        name='Cami Tercümesi',
        sub='Hutbe ve dersler canlı tercüme',
        kw='tercüme,çeviri,çevirmen,cami,hutbe,cuma,vaaz,ders,islam,müslüman,canlı,arapça,ses,kuran',
        promo='Camide oturun ve her kelimeyi anlayın: konuşmacı konuştukça cümle cümle tercüme edilir, ders sesiyle kaydedilir.',
        desc='''Cami Tercümesi, cuma hutbelerini, dersleri ve sohbetleri kendi dilinizde anlamanıza yardım eder — canlı olarak, camide.

• Canlı tercüme: Telefonu hoparlöre yakın koyun, tercüme cümle cümle görünsün.
• Her iki yönde 18 dil: Arapça, İngilizce, Urduca, Fransızca, Türkçe, Endonezce, Malayca, Farsça, Bengalce, Hintçe, Rusça, Çince, Japonca ve dahası.
• Tercüme ve asıl bir arada: Her ders, tercümesi ve asıl metniyle kaydedilir.
• Ses kaydı: Bir cümleye dokunun, o noktadan dinleyin.
• Metin, dosya veya ses olarak paylaşın; her cümleyi kopyalayın.
• Önemli cümleleri işaretleyin, tercümeyi düzenleyin.
• Koyu mod, ayarlanabilir yazı boyutu, ders boyunca açık kalan ekran.
• Daha yüksek doğruluk için Deepgram ve İslami terimleri anlayan Gemini.

Gizlilik: hesap yok, reklam yok; her şey telefonunuzda.''',
        caps=[('Camide canlı tercüme', 'Her cümle söylenirken tercümesiyle görünür'),
              ('Tercüme ve asıl bir arada', 'Her cümle sizin ve konuşmacının dilinde'),
              ('Her iki yönde 18 dil', "Arapçadan sizin dilinize ve tersine"),
              ('Her ders kayıtlı', 'Metin ve ses, istediğiniz an aranabilir'),
              ('Tek dokunuşla başlayın', 'İki dili seçin ve Başla’ya basın')]),
    'id': dict(
        name='Terjemah Masjid',
        sub='Terjemahan langsung khutbah',
        kw='terjemah,terjemahan,penerjemah,masjid,khutbah,jumat,kajian,ceramah,islam,muslim,langsung,arab,quran',
        promo='Duduk di masjid dan pahami setiap kata: penceramah diterjemahkan kalimat demi kalimat saat berbicara, dan kajian tersimpan dengan suara.',
        desc='''Terjemah Masjid membantu Anda memahami khutbah Jumat, kajian, dan ceramah dalam bahasa Anda — langsung, saat duduk di masjid.

• Terjemahan langsung: letakkan ponsel dekat pengeras suara, terjemahan muncul kalimat demi kalimat.
• 18 bahasa dua arah: Arab, Inggris, Urdu, Prancis, Turki, Indonesia, Melayu, Persia, Bengali, Hindi, Rusia, Tionghoa, Jepang, dan lainnya.
• Terjemahan dan teks asli bersama: setiap kajian tersimpan dengan terjemahan dan teks aslinya.
• Rekaman suara: ketuk sebuah kalimat untuk mendengarnya dari titik itu.
• Bagikan sebagai teks, berkas, atau audio; salin kalimat mana pun.
• Tandai kalimat penting dan ubah terjemahan bila perlu.
• Mode gelap, ukuran teks yang bisa diatur, layar tetap menyala.
• Lebih akurat lagi dengan Deepgram dan Gemini yang memahami istilah Islam.

Privasi terjaga: tanpa akun, tanpa iklan — semua di ponsel Anda.''',
        caps=[('Terjemahan langsung di masjid', 'Setiap kalimat tampil terjemahannya saat diucapkan'),
              ('Terjemahan dan teks asli bersama', 'Setiap kalimat dalam bahasa Anda dan bahasa penceramah'),
              ('18 bahasa, dua arah', 'Dari bahasa Arab ke bahasa Anda, dan sebaliknya'),
              ('Setiap kajian tersimpan', 'Teks dan suara, bisa dicari kapan saja'),
              ('Mulai dengan satu ketukan', 'Pilih dua bahasa lalu tekan Mulai')]),
    'ms': dict(
        name='Terjemahan Masjid',
        sub='Terjemahan langsung khutbah',
        kw='terjemah,terjemahan,penterjemah,masjid,khutbah,jumaat,kuliah,ceramah,islam,muslim,langsung,arab',
        promo='Duduk di masjid dan fahami setiap perkataan: penceramah diterjemah ayat demi ayat semasa bercakap, dan kuliah disimpan bersama audio.',
        desc='''Terjemahan Masjid membantu anda memahami khutbah Jumaat, kuliah dan ceramah dalam bahasa anda — secara langsung, di masjid.

• Terjemahan langsung: letakkan telefon dekat pembesar suara, terjemahan muncul ayat demi ayat.
• 18 bahasa dua hala: Arab, Inggeris, Urdu, Perancis, Turki, Indonesia, Melayu, Parsi, Bengali, Hindi, Rusia, Cina, Jepun dan banyak lagi.
• Terjemahan dan teks asal bersama: setiap kuliah disimpan dengan terjemahan dan teks asalnya.
• Rakaman audio: ketik sesuatu ayat untuk mendengarnya dari situ.
• Kongsi sebagai teks, fail atau audio; salin mana-mana ayat.
• Tanda ayat penting dan sunting terjemahan.
• Mod gelap, saiz teks boleh laras, skrin kekal menyala.
• Lebih tepat dengan Deepgram dan Gemini yang memahami istilah Islam.

Privasi terpelihara: tiada akaun, tiada iklan — semuanya dalam telefon anda.''',
        caps=[('Terjemahan langsung di masjid', 'Setiap ayat muncul diterjemah semasa diucapkan'),
              ('Terjemahan dan asal bersama', 'Setiap ayat dalam bahasa anda dan bahasa penceramah'),
              ('18 bahasa, dua hala', 'Dari bahasa Arab ke bahasa anda, dan sebaliknya'),
              ('Setiap kuliah disimpan', 'Teks dan audio, boleh dicari bila-bila masa'),
              ('Mula dengan satu ketikan', 'Pilih dua bahasa dan tekan Mula')]),
    'ur': dict(
        name='مسجد ترجمہ',
        sub='خطبات اور دروس کا فوری ترجمہ',
        kw='ترجمہ,مترجم,مسجد,خطبہ,جمعہ,درس,بیان,اسلام,مسلمان,براہ راست,عربی,آواز,قرآن',
        promo='مسجد میں بیٹھیں اور ہر لفظ سمجھیں: مقرر کی بات بولتے ہی جملہ بہ جملہ ترجمہ ہوتی ہے، اور درس آواز سمیت محفوظ ہوتا ہے۔',
        desc='''مسجد ترجمہ آپ کو جمعہ کے خطبات، دروس اور بیانات اپنی زبان میں سمجھنے میں مدد دیتا ہے — براہِ راست، مسجد میں بیٹھے بیٹھے۔

• براہِ راست ترجمہ: فون کو لاؤڈ اسپیکر کے قریب رکھیں، ترجمہ جملہ بہ جملہ ظاہر ہوگا۔
• دونوں طرف 18 زبانیں: عربی، انگریزی، اردو، فرانسیسی، ترکی، انڈونیشیائی، ملائی، فارسی، بنگالی، ہندی، روسی، چینی، جاپانی وغیرہ۔
• ترجمہ اور اصل ایک ساتھ: ہر درس اپنے ترجمے اور اصل متن کے ساتھ محفوظ ہوتا ہے۔
• آواز کی ریکارڈنگ: کسی جملے پر ٹیپ کریں اور وہیں سے سنیں۔
• متن، فائل یا آواز کے طور پر شیئر کریں؛ کوئی بھی جملہ کاپی کریں۔
• اہم جملوں پر نشان لگائیں اور ترجمہ درست کریں۔
• ڈارک موڈ، قابلِ تبدیل حروف، اور پورے درس میں روشن اسکرین۔
• مزید درستگی کے لیے Deepgram اور اسلامی اصطلاحات سمجھنے والا Gemini۔

رازداری محفوظ: نہ اکاؤنٹ، نہ اشتہار — سب کچھ آپ کے فون پر۔''',
        caps=[('مسجد میں براہِ راست ترجمہ', 'ہر جملہ بولتے ہی ترجمہ ہو کر ظاہر ہوتا ہے'),
              ('ترجمہ اور اصل ایک ساتھ', 'ہر جملہ آپ کی اور مقرر کی زبان میں'),
              ('دونوں طرف 18 زبانیں', 'عربی سے آپ کی زبان میں، اور الٹا بھی'),
              ('ہر درس محفوظ', 'متن اور آواز، جب چاہیں تلاش کریں'),
              ('ایک ٹیپ سے شروع کریں', 'دونوں زبانیں چنیں اور شروع دبائیں')]),
    'hi': dict(
        name='मस्जिद अनुवाद',
        sub='ख़ुत्बे और दर्स का लाइव अनुवाद',
        kw='अनुवाद,अनुवादक,मस्जिद,ख़ुत्बा,जुमा,दर्स,बयान,इस्लाम,मुस्लिम,लाइव,अरबी,आवाज़,क़ुरआन,translate',
        promo='मस्जिद में बैठकर हर शब्द समझें: वक्ता की बात बोलते ही वाक्य दर वाक्य अनुवादित होती है, और दर्स आवाज़ के साथ सहेजा जाता है।',
        desc='''मस्जिद अनुवाद आपको जुमे के ख़ुत्बे, दर्स और बयान अपनी भाषा में समझने में मदद करता है — लाइव, मस्जिद में बैठे-बैठे।

• लाइव अनुवाद: फ़ोन को लाउडस्पीकर के पास रखें, अनुवाद वाक्य दर वाक्य दिखेगा।
• दोनों दिशाओं में 18 भाषाएँ: अरबी, अंग्रेज़ी, उर्दू, फ़्रेंच, तुर्की, इंडोनेशियाई, मलय, फ़ारसी, बंगाली, हिंदी, रूसी, चीनी, जापानी और भी।
• अनुवाद और मूल साथ-साथ: हर दर्स अनुवाद और मूल पाठ के साथ सहेजा जाता है।
• आवाज़ रिकॉर्डिंग: किसी वाक्य पर टैप करें और वहीं से सुनें।
• पाठ, फ़ाइल या ऑडियो के रूप में साझा करें; कोई भी वाक्य कॉपी करें।
• ज़रूरी वाक्यों को चिह्नित करें और अनुवाद सुधारें।
• डार्क मोड, बदलने योग्य अक्षर आकार, और पूरे दर्स में चालू स्क्रीन।
• और ज़्यादा सटीकता के लिए Deepgram और इस्लामी शब्दावली समझने वाला Gemini।

गोपनीयता सुरक्षित: न खाता, न विज्ञापन — सब कुछ आपके फ़ोन पर।''',
        caps=[('मस्जिद में लाइव अनुवाद', 'हर वाक्य बोलते ही अनुवादित होकर दिखता है'),
              ('अनुवाद और मूल साथ-साथ', 'हर वाक्य आपकी और वक्ता की भाषा में'),
              ('दोनों दिशाओं में 18 भाषाएँ', 'अरबी से आपकी भाषा में, और उल्टा भी'),
              ('हर दर्स सहेजा हुआ', 'पाठ और आवाज़, जब चाहें खोजें'),
              ('एक टैप से शुरू करें', 'दोनों भाषाएँ चुनें और शुरू दबाएँ')]),
    'bn': dict(
        name='মসজিদ অনুবাদ',
        sub='খুতবা ও দরসের সরাসরি অনুবাদ',
        kw='অনুবাদ,অনুবাদক,মসজিদ,খুতবা,জুমা,দরস,বয়ান,ইসলাম,মুসলিম,সরাসরি,আরবি,কণ্ঠ,কুরআন,translate',
        promo='মসজিদে বসে প্রতিটি কথা বুঝুন: বক্তা কথা বলার সঙ্গে সঙ্গে বাক্য ধরে অনুবাদ হয়, আর দরস অডিওসহ সংরক্ষিত হয়।',
        desc='''মসজিদ অনুবাদ আপনাকে জুমার খুতবা, দরস ও বয়ান নিজের ভাষায় বুঝতে সাহায্য করে — সরাসরি, মসজিদে বসেই।

• সরাসরি অনুবাদ: ফোনটি লাউডস্পিকারের কাছে রাখুন, অনুবাদ বাক্য ধরে ধরে দেখা যাবে।
• দুই দিকে ১৮টি ভাষা: আরবি, ইংরেজি, উর্দু, ফরাসি, তুর্কি, ইন্দোনেশীয়, মালয়, ফারসি, বাংলা, হিন্দি, রুশ, চীনা, জাপানি ও আরও।
• অনুবাদ ও মূল একসঙ্গে: প্রতিটি দরস অনুবাদ ও মূল লেখাসহ সংরক্ষিত হয়।
• অডিও রেকর্ডিং: কোনো বাক্যে ট্যাপ করে সেখান থেকে শুনুন।
• লেখা, ফাইল বা অডিও হিসেবে শেয়ার করুন; যেকোনো বাক্য কপি করুন।
• গুরুত্বপূর্ণ বাক্য চিহ্নিত করুন এবং অনুবাদ সম্পাদনা করুন।
• ডার্ক মোড, পরিবর্তনযোগ্য লেখার আকার, পুরো দরসে চালু স্ক্রিন।
• আরও নির্ভুলতার জন্য Deepgram ও ইসলামি পরিভাষা বোঝা Gemini।

গোপনীয়তা সুরক্ষিত: কোনো অ্যাকাউন্ট নেই, বিজ্ঞাপন নেই — সবকিছু আপনার ফোনে।''',
        caps=[('মসজিদে সরাসরি অনুবাদ', 'প্রতিটি বাক্য বলার সময়েই অনূদিত হয়ে দেখা যায়'),
              ('অনুবাদ ও মূল একসঙ্গে', 'প্রতিটি বাক্য আপনার ও বক্তার ভাষায়'),
              ('দুই দিকে ১৮টি ভাষা', 'আরবি থেকে আপনার ভাষায়, আর উল্টোটাও'),
              ('প্রতিটি দরস সংরক্ষিত', 'লেখা ও অডিও, যখন খুশি খুঁজুন'),
              ('এক ট্যাপে শুরু করুন', 'দুটি ভাষা বেছে নিয়ে শুরু চাপুন')]),
    'ru': dict(
        name='Перевод в мечети',
        sub='Живой перевод проповедей',
        kw='перевод,переводчик,мечеть,хутба,проповедь,пятница,урок,ислам,мусульманин,арабский,голос,коран',
        promo='Сидя в мечети, понимайте каждое слово: речь лектора переводится предложение за предложением, а урок сохраняется со звуком.',
        desc='''«Перевод в мечети» помогает понимать пятничные проповеди, уроки и лекции на своём языке — вживую, прямо в мечети.

• Живой перевод: положите телефон рядом с динамиком — перевод появляется предложение за предложением.
• 18 языков в обе стороны: арабский, английский, урду, французский, турецкий, индонезийский, малайский, персидский, бенгальский, хинди, русский, китайский, японский и другие.
• Перевод и оригинал вместе: каждый урок сохраняется с переводом и исходным текстом.
• Запись звука: нажмите на предложение, чтобы прослушать его с этого места.
• Делитесь текстом, файлом или аудио; копируйте любое предложение.
• Отмечайте важные предложения и правьте перевод.
• Тёмная тема, настраиваемый шрифт, экран не гаснет весь урок.
• Ещё точнее с Deepgram и Gemini, который понимает исламские термины.

Конфиденциально: без аккаунтов и рекламы — всё хранится на вашем телефоне.''',
        caps=[('Живой перевод в мечети', 'Каждое предложение появляется в переводе прямо во время речи'),
              ('Перевод и оригинал вместе', 'Каждое предложение на вашем языке и на языке лектора'),
              ('18 языков в обе стороны', 'С арабского на ваш язык и обратно'),
              ('Каждый урок сохранён', 'Текст и звук, поиск в любое время'),
              ('Начните одним касанием', 'Выберите два языка и нажмите «Начать»')]),
    'zh': dict(
        name='清真寺翻译',
        sub='主麻演讲与课程实时翻译',
        kw='翻译,翻译器,清真寺,主麻,演讲,呼图白,课程,伊斯兰,穆斯林,实时,阿拉伯语,语音,古兰经,同声传译',
        promo='坐在清真寺里也能听懂每一句：讲者一开口，译文就逐句出现，课程连同录音一起保存。',
        desc='''清真寺翻译帮助你用自己的语言听懂主麻演讲、课程和讲座——就在清真寺里，实时进行。

• 实时翻译：把手机放在扬声器附近，译文会逐句出现。
• 18 种语言双向互译：阿拉伯语、英语、乌尔都语、法语、土耳其语、印尼语、马来语、波斯语、孟加拉语、印地语、俄语、中文、日语等。
• 译文与原文对照：每节课都会连同译文和原文一起保存，可单看或对照查看。
• 录音：点按任意一句，即可从该处开始收听。
• 以文本、文件或音频分享，任意一句都能复制。
• 标记重要句子，随时修改译文。
• 深色模式、可调字号，课程中屏幕常亮。
• 想要更高准确度：可使用 Deepgram 语音识别，以及理解伊斯兰术语的 Gemini 翻译。

注重隐私：无需账号，没有广告，所有课程只保存在你的手机上。''',
        caps=[('清真寺里的实时翻译', '每句话说出的同时显示译文'),
              ('译文与原文对照', '每一句都有你的语言和讲者的语言'),
              ('18 种语言双向互译', '从阿拉伯语到你的语言，反之亦然'),
              ('每节课都会保存', '文字和录音，随时搜索'),
              ('一键开始', '选好两种语言，点“开始翻译”')]),
    'ja': dict(
        name='モスク翻訳',
        sub='金曜説教と講義をリアルタイム翻訳',
        kw='翻訳,通訳,モスク,説教,金曜礼拝,フトバ,講義,イスラム,ムスリム,リアルタイム,アラビア語,音声,クルアーン',
        promo='モスクに座ったまま、すべての言葉がわかる：話し手の言葉が一文ずつ翻訳され、講義は録音とともに保存されます。',
        desc='''モスク翻訳は、金曜説教や講義、講演を自分の言語で理解できるよう手助けします。モスクの中で、リアルタイムに。

• リアルタイム翻訳：スマホをスピーカーの近くに置くと、翻訳が一文ずつ表示されます。
• 18言語を双方向で：アラビア語、英語、ウルドゥー語、フランス語、トルコ語、インドネシア語、マレー語、ペルシア語、ベンガル語、ヒンディー語、ロシア語、中国語、日本語など。
• 翻訳と原文を一緒に：講義は訳文と原文とともに保存され、片方だけでも対訳でも表示できます。
• 録音：文をタップすると、その位置から再生できます。
• テキスト、ファイル、音声で共有。どの文もコピーできます。
• 大切な文にマークを付け、翻訳を編集できます。
• ダークモード、文字サイズの調整、講義中は画面をつけたまま。
• さらに高精度に：Deepgramの音声認識と、イスラームの用語を理解するGeminiの翻訳。

プライバシー重視：アカウントも広告もなく、講義はすべてスマホの中に保存されます。''',
        caps=[('モスクでリアルタイム翻訳', '話している最中に一文ずつ翻訳を表示'),
              ('翻訳と原文を一緒に', 'すべての文をあなたの言語と話し手の言語で'),
              ('18言語を双方向で', 'アラビア語からあなたの言語へ、その逆も'),
              ('講義はすべて保存', '文字と音声、いつでも検索'),
              ('ワンタップで開始', '2つの言語を選んで「開始」を押すだけ')]),
}

# فحص الحدود: الاسم والعنوان الفرعي 30 حرفًا، والكلمات المفتاحية 100، والترويجي 170
if __name__ == '__main__':
    for k, v in L.items():
        print(k, len(v['name']), len(v['sub']), len(v['kw']), len(v['promo']), len(v['desc']))
    for k, v in L.items():
        assert len(v['name']) <= 30 and len(v['sub']) <= 30 and len(v['kw']) <= 100 and len(v['promo']) <= 170, k
