// محتوى العرض: يُستعمل فقط عند بناء التطبيق بـ --dart-define=DEMO=… لتصوير صفحات المتجر.
// خمس جمل من خطبة، وثلاثة عناوين، بكل لغات التطبيق.

import 'dart:io' show File, Platform;

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// الصفحة المطلوبة للتصوير: من --dart-define=DEMO=…، أو متغيّر البيئة DEMO، أو ملف demo.txt
/// يضعه سكربت التصوير في مجلد التطبيق على المحاكي. في التطبيق العادي تكون فارغة.
String kDemo = const String.fromEnvironment('DEMO');
bool get isDemo => kDemo.isNotEmpty;

/// علامة لسكربت التصوير: الصفحة ظهرت (shown) أو الفيديو جاهز للتسجيل (ready).
Future<void> demoMark(String name) async {
  if (!isDemo) return;
  try {
    final d = await getApplicationDocumentsDirectory();
    await File('${d.path}/$name.mark').writeAsString('1');
  } catch (_) {}
}

Future<void> loadDemo() async {
  if (kDemo.isNotEmpty) return;
  kDemo = Platform.environment['DEMO'] ?? '';
  if (kDemo.isNotEmpty) return;
  try {
    final d = await getApplicationDocumentsDirectory();
    final f = File('${d.path}/demo.txt');
    if (await f.exists()) kDemo = (await f.readAsString()).trim();
  } catch (_) {}
}

const Map<String, List<String>> kDemoSentences = {
  'ar': [
    'الحمد لله رب العالمين، والصلاة والسلام على نبينا محمد.',
    'أوصيكم ونفسي بتقوى الله في السر والعلن.',
    'إن الصبر عند الشدائد من أعظم أسباب الثبات.',
    'وحسن الخلق يثقل ميزان العبد يوم القيامة.',
    'فأحسنوا إلى جيرانكم، وصِلوا أرحامكم.',
  ],
  'en': [
    'All praise is due to Allah, Lord of the worlds, and peace and blessings be upon our Prophet Muhammad.',
    'I advise you and myself to be mindful of Allah in private and in public.',
    'Patience in hardship is among the greatest means of steadfastness.',
    "Good character weighs heavy on a servant's scale on the Day of Resurrection.",
    'So be good to your neighbours, and keep ties with your relatives.',
  ],
  'fr': [
    "Louange à Allah, Seigneur des mondes, et que la paix et les bénédictions soient sur notre Prophète Muhammad.",
    "Je vous exhorte, ainsi que moi-même, à craindre Allah en privé comme en public.",
    "La patience dans l'épreuve est l'un des plus grands moyens de rester ferme.",
    "Le bon caractère pèse lourd dans la balance du serviteur le Jour de la Résurrection.",
    "Soyez donc bons envers vos voisins et maintenez les liens de parenté.",
  ],
  'es': [
    'Alabado sea Allah, Señor de los mundos, y la paz y las bendiciones sean con nuestro Profeta Muhammad.',
    'Os aconsejo, y a mí mismo, temer a Allah en privado y en público.',
    'La paciencia en la adversidad es uno de los mayores medios de firmeza.',
    'El buen carácter pesa mucho en la balanza del siervo el Día de la Resurrección.',
    'Sed, pues, buenos con vuestros vecinos y mantened los lazos familiares.',
  ],
  'de': [
    'Alles Lob gebührt Allah, dem Herrn der Welten, und Frieden und Segen seien auf unserem Propheten Muhammad.',
    'Ich ermahne euch und mich selbst, Allah im Verborgenen wie öffentlich zu fürchten.',
    'Geduld in der Not gehört zu den größten Mitteln der Standhaftigkeit.',
    'Guter Charakter wiegt schwer auf der Waage des Dieners am Tag der Auferstehung.',
    'Seid also gut zu euren Nachbarn und pflegt die Verwandtschaftsbande.',
  ],
  'it': [
    'La lode appartiene ad Allah, Signore dei mondi, e pace e benedizioni sul nostro Profeta Muhammad.',
    'Raccomando a voi e a me stesso il timore di Allah in privato e in pubblico.',
    'La pazienza nelle difficoltà è tra i mezzi più grandi di fermezza.',
    'Il buon carattere pesa sulla bilancia del servo nel Giorno della Resurrezione.',
    'Siate dunque buoni con i vostri vicini e mantenete i legami di parentela.',
  ],
  'tr': [
    "Hamd, âlemlerin Rabbi Allah'a mahsustur; salât ve selâm Peygamberimiz Muhammed'in üzerine olsun.",
    "Size ve kendime gizlide ve açıkta Allah'tan korkmayı tavsiye ederim.",
    'Zorluk anında sabır, sebatın en büyük sebeplerindendir.',
    'Güzel ahlak, kıyamet günü kulun terazisinde ağır basar.',
    'Öyleyse komşularınıza iyilik edin ve akrabalık bağlarını gözetin.',
  ],
  'id': [
    'Segala puji bagi Allah, Tuhan semesta alam, dan shalawat serta salam atas Nabi kita Muhammad.',
    'Aku berwasiat kepada kalian dan diriku agar bertakwa kepada Allah, baik tersembunyi maupun terang-terangan.',
    'Sabar saat kesulitan termasuk sebab terbesar keteguhan.',
    'Akhlak yang baik memberatkan timbangan seorang hamba pada hari kiamat.',
    'Maka berbuat baiklah kepada tetangga kalian dan sambunglah tali silaturahmi.',
  ],
  'ms': [
    'Segala puji bagi Allah, Tuhan sekalian alam, selawat dan salam ke atas Nabi kita Muhammad.',
    'Aku berpesan kepada kamu dan diriku agar bertakwa kepada Allah secara tersembunyi dan terang-terangan.',
    'Sabar ketika susah adalah antara sebab terbesar keteguhan.',
    'Akhlak yang baik memberatkan timbangan hamba pada hari kiamat.',
    'Maka berbuat baiklah kepada jiran kamu dan hubungkanlah silaturahim.',
  ],
  'sw': [
    'Sifa zote njema ni za Allah, Mola wa walimwengu, na rehema na amani zimfikie Mtume wetu Muhammad.',
    'Nawausia nyinyi na nafsi yangu kumcha Allah kwa siri na hadharani.',
    'Subira wakati wa shida ni miongoni mwa njia kuu za uthabiti.',
    'Tabia njema huipa uzito mizani ya mja Siku ya Kiyama.',
    'Basi wafanyieni wema majirani zenu, na ungeni udugu.',
  ],
  'ur': [
    'تمام تعریفیں اللہ کے لیے ہیں جو تمام جہانوں کا رب ہے، اور درود و سلام ہو ہمارے نبی محمد پر۔',
    'میں آپ کو اور اپنے آپ کو ظاہر و باطن میں اللہ سے ڈرنے کی نصیحت کرتا ہوں۔',
    'مصیبت میں صبر ثابت قدمی کے سب سے بڑے اسباب میں سے ہے۔',
    'اچھے اخلاق قیامت کے دن بندے کے ترازو کو بھاری کر دیتے ہیں۔',
    'پس اپنے پڑوسیوں کے ساتھ بھلائی کرو اور رشتہ داری جوڑے رکھو۔',
  ],
  'fa': [
    'سپاس خدای را، پروردگار جهانیان، و درود و سلام بر پیامبرمان محمد.',
    'شما و خودم را به تقوای الهی در پنهان و آشکار سفارش می‌کنم.',
    'صبر در سختی از بزرگ‌ترین اسباب پایداری است.',
    'اخلاق نیکو ترازوی بنده را در روز قیامت سنگین می‌کند.',
    'پس به همسایگان خود نیکی کنید و پیوند خویشاوندی را برقرار دارید.',
  ],
  'hi': [
    'सारी प्रशंसा अल्लाह के लिए है जो सारे जहानों का रब है, और दुरूद व सलाम हमारे नबी मुहम्मद पर।',
    'मैं आपको और ख़ुद को खुले और छिपे में अल्लाह से डरने की नसीहत करता हूँ।',
    'मुसीबत में सब्र, दृढ़ता के सबसे बड़े साधनों में से है।',
    'अच्छा अख़लाक़ क़यामत के दिन बंदे के तराज़ू को भारी कर देता है।',
    'तो अपने पड़ोसियों के साथ भलाई करो और रिश्तेदारी निभाओ।',
  ],
  'bn': [
    'সমস্ত প্রশংসা আল্লাহর, যিনি জগতসমূহের প্রতিপালক, এবং দরুদ ও সালাম আমাদের নবী মুহাম্মদের ওপর।',
    'আমি আপনাদের ও নিজেকে গোপনে ও প্রকাশ্যে আল্লাহকে ভয় করার উপদেশ দিচ্ছি।',
    'বিপদে ধৈর্য অবিচলতার সবচেয়ে বড় উপায়গুলোর একটি।',
    'উত্তম চরিত্র কিয়ামতের দিন বান্দার পাল্লা ভারী করে।',
    'অতএব প্রতিবেশীদের প্রতি সদয় হোন এবং আত্মীয়তার সম্পর্ক বজায় রাখুন।',
  ],
  'ru': [
    'Хвала Аллаху, Господу миров, мир и благословение нашему Пророку Мухаммаду.',
    'Завещаю вам и себе богобоязненность перед Аллахом тайно и явно.',
    'Терпение в беде — одна из величайших причин стойкости.',
    'Благой нрав утяжелит весы раба в День воскресения.',
    'Так будьте же добры к своим соседям и поддерживайте родственные связи.',
  ],
  'zh': [
    '一切赞颂全归真主，众世界的主；愿平安与福祉归于我们的先知穆罕默德。',
    '我嘱咐你们和我自己，无论在暗中还是在公开场合都要敬畏真主。',
    '患难中的坚忍，是坚定不移的最大因素之一。',
    '在复活日，良好的品德会使仆人的秤盘变重。',
    '所以要善待你们的邻居，维系亲属之间的联系。',
  ],
  'ja': [
    'すべての称賛は諸世界の主アッラーに属します。私たちの預言者ムハンマドに平安と祝福がありますように。',
    '私は皆さんと自分自身に、人目のあるところでもないところでもアッラーを畏れるよう勧めます。',
    '苦難の中の忍耐は、揺るがぬ心を保つ最大の手段の一つです。',
    '良い人柄は、復活の日にしもべの秤を重くします。',
    'ですから隣人に親切にし、親族とのつながりを大切にしてください。',
  ],
};

/// عناوين المحاضرات المصوّرة: (الصبر، حسن الخلق، حقوق الجار).
const Map<String, List<String>> kDemoTitles = {
  'ar': ['خطبة الجمعة: الصبر عند الشدائد', 'درس: حسن الخلق', 'محاضرة: حقوق الجار'],
  'en': ['Friday sermon: Patience in hardship', 'Lesson: Good character', "Lecture: The neighbour's rights"],
  'fr': ["Sermon du vendredi : la patience dans l'épreuve", 'Cours : le bon caractère', 'Conférence : les droits du voisin'],
  'es': ['Sermón del viernes: la paciencia en la adversidad', 'Clase: el buen carácter', 'Conferencia: los derechos del vecino'],
  'de': ['Freitagspredigt: Geduld in der Not', 'Unterricht: Guter Charakter', 'Vortrag: Die Rechte des Nachbarn'],
  'it': ['Sermone del venerdì: la pazienza nelle difficoltà', 'Lezione: il buon carattere', 'Conferenza: i diritti del vicino'],
  'tr': ['Cuma hutbesi: Zorlukta sabır', 'Ders: Güzel ahlak', 'Sohbet: Komşu hakkı'],
  'id': ['Khutbah Jumat: Sabar saat kesulitan', 'Kajian: Akhlak yang baik', 'Ceramah: Hak tetangga'],
  'ms': ['Khutbah Jumaat: Sabar ketika susah', 'Kuliah: Akhlak yang baik', 'Ceramah: Hak jiran'],
  'sw': ['Hotuba ya Ijumaa: Subira wakati wa shida', 'Darsa: Tabia njema', 'Mhadhara: Haki za jirani'],
  'ur': ['جمعہ کا خطبہ: مصیبت میں صبر', 'درس: اچھے اخلاق', 'بیان: پڑوسی کے حقوق'],
  'fa': ['خطبه جمعه: صبر در سختی', 'درس: اخلاق نیکو', 'سخنرانی: حقوق همسایه'],
  'hi': ['जुमे का ख़ुत्बा: मुसीबत में सब्र', 'दर्स: अच्छा अख़लाक़', 'बयान: पड़ोसी के हक़'],
  'bn': ['জুমার খুতবা: বিপদে ধৈর্য', 'দরস: উত্তম চরিত্র', 'বয়ান: প্রতিবেশীর অধিকার'],
  'ru': ['Пятничная проповедь: терпение в беде', 'Урок: благой нрав', 'Лекция: права соседа'],
  'zh': ['主麻演讲：患难中的坚忍', '课程：良好的品德', '讲座：邻居的权利'],
  'ja': ['金曜説教：苦難の中の忍耐', '講義：良い人柄', '講演：隣人の権利'],
};

List<String> demoSentences(String lang) => kDemoSentences[lang] ?? kDemoSentences['en']!;

/// ثلاث محاضرات محفوظة للعرض، باللغتين المختارتين.
List<Session> demoSessions(String src, String tgt, String ui) {
  final s = demoSentences(src), d = demoSentences(tgt);
  final titles = kDemoTitles[ui] ?? kDemoTitles['en']!;
  final now = DateTime.now();
  final out = <Session>[];
  for (var k = 0; k < 3; k++) {
    final segs = <Segment>[];
    for (var i = 0; i < s.length; i++) {
      final j = (i + k) % s.length;
      segs.add(Segment(t: i * 9500 + 1200, src: s[j], ar: d[j], marked: i == 2));
    }
    out.add(Session(
      id: 'demo$k',
      title: titles[k],
      created: now.subtract(Duration(days: k == 0 ? 0 : k * 3, hours: k * 2)),
      sourceLang: src,
      targetLang: tgt,
      durationMs: [1734000, 2412000, 1985000][k],
      hasAudio: k != 2,
      segments: segs,
    ));
  }
  return out;
}
