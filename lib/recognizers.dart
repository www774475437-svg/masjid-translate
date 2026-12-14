import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:web_socket_channel/io.dart';

import 'i18n.dart';
import 'settings.dart';

/// تنقية الصوت قبل السماع: auto (خفيفة من الهاتف)، strong (مع تنقية من المحرّك نفسه)، off.
String kDenoise = 'auto';

/// واجهة موحّدة لمحرّكات التعرف على الكلام.
abstract class Recognizer {
  void Function(String text)? onPartial; // الجملة وهي تُقال
  void Function(String text)? onFinal; // الجملة بعد اكتمالها
  void Function(String msg)? onError;

  /// انقطع الاتصال بالمحرّك القوي فعلًا (بعد عدة محاولات)، لا مجرد ضعف عابر.
  void Function()? onLost;

  /// مستوى الصوت من 0 إلى 1 (لكرة الصوت والتوهّج).
  void Function(double level)? onLevel;

  /// هل يسجّل هذا المحرك الصوت إلى ملف؟
  bool get records;

  Future<void> start({String? audioPath});
  Future<void> stop();
}

/// محرّك الهاتف (جوجل) المجاني: يعمل فورًا بلا مفاتيح،
/// لكن أندرويد لا يسمح معه بتسجيل الصوت في الوقت نفسه.
class DeviceRecognizer extends Recognizer {
  final SourceLang lang;
  final _stt = SpeechToText();
  bool _active = false;
  bool _restarting = false;

  AudioRecorder? _recorder;
  bool _recording = false;

  DeviceRecognizer(this.lang);

  /// محرّك الهاتف يسجّل الصوت أيضًا إن سمح الجهاز بفتح الميكروفون للاثنين معًا.
  @override
  bool get records => _recording;

  @override
  Future<void> start({String? audioPath}) async {
    if (audioPath != null) {
      try {
        final r = AudioRecorder();
        if (await r.hasPermission()) {
          await r.start(
            const RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 22050, numChannels: 1, bitRate: 48000),
            path: audioPath,
          );
          _recorder = r;
          _recording = true;
        }
      } catch (_) {
        _recording = false;
      }
    }
    final ok = await _stt.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && _active) _restart();
      },
      onError: (e) {
        if (_active) _restart();
      },
    );
    if (!ok) {
      onError?.call(t('errSpeech'));
      return;
    }
    _active = true;
    await _listen();
    // حارس: محرّك الهاتف يتوقف وحده أحيانًا (حدّ الدقيقة عند آبل، أو قفل الشاشة)؛
    // نفحصه كل ثانيتين ونعيد تشغيله فورًا إن سكت.
    _alive = DateTime.now();
    _guard?.cancel();
    _guard = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!_active || _restarting) return;
      final quiet = DateTime.now().difference(_alive).inSeconds;
      if (!_stt.isListening || quiet >= 7) {
        _alive = DateTime.now();
        try {
          if (_stt.isListening) await _stt.cancel();
        } catch (_) {}
        try {
          await _listen();
        } catch (_) {}
      }
    });
  }

  Timer? _guard;
  DateTime _alive = DateTime.now();

  Future<void> _listen() async {
    if (!_active) return;
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        _alive = DateTime.now();
        final t = r.recognizedWords.trim();
        if (t.isEmpty) return;
        if (r.finalResult) {
          onFinal?.call(t);
        } else {
          onPartial?.call(t);
        }
      },
      localeId: lang.sttLocale,
      onSoundLevelChange: (l) {
        _alive = DateTime.now(); // ما دام مستوى الصوت يصل فالميكروفون حيّ
        onLevel?.call(((l + 2) / 12).clamp(0.0, 1.0));
      },
      listenFor: const Duration(minutes: 10),
      pauseFor: const Duration(seconds: 30),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
        autoPunctuation: true,
      ),
    );
  }

  void _restart() {
    if (_restarting) return;
    _restarting = true;
    Future.delayed(const Duration(milliseconds: 250), () async {
      _restarting = false;
      if (_active && !_stt.isListening) {
        try {
          await _listen();
        } catch (_) {}
      }
    });
  }

  @override
  Future<void> stop() async {
    _active = false;
    _guard?.cancel();
    await _stt.stop();
    try {
      await _recorder?.stop();
    } catch (_) {}
    _recorder?.dispose();
  }
}

/// محرّك Deepgram: أدق بكثير ويعمل عبر الإنترنت،
/// ويسجّل صوت المحاضرة كاملًا في ملف على الجهاز.
class DeepgramRecognizer extends Recognizer {
  final SourceLang lang;

  /// يعيد قيمة الترويسة Authorization لكل اتصال: «Token مفتاح» أو «Bearer مفتاح مؤقت».
  final Future<String?> Function() auth;
  final _rec = AudioRecorder();
  IOWebSocketChannel? _ws;
  StreamSubscription<Uint8List>? _audioSub;
  _WavWriter? _wav;
  String _buf = '';
  bool _active = false;

  DeepgramRecognizer(this.lang, this.auth);

  @override
  bool get records => true;

  @override
  Future<void> start({String? audioPath}) async {
    if (!await _rec.hasPermission()) {
      onError?.call(t('errMic'));
      return;
    }
    _active = true;
    if (audioPath != null) _wav = await _WavWriter.open(audioPath);
    await _connect();
    final stream = await _rec.startStream(RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 16000,
      numChannels: 1,
      echoCancel: kDenoise == 'strong',
      noiseSuppress: kDenoise != 'off',
      autoGain: kDenoise != 'off',
    ));
    _audioSub = stream.listen((chunk) {
      _wav?.add(chunk);
      onLevel?.call(_rms(chunk));
      try {
        _ws?.sink.add(chunk);
      } catch (_) {}
    });
  }

  /// شدّة الصوت في هذه القطعة (PCM 16 بت).
  static double _rms(Uint8List b) {
    final n = b.length ~/ 2;
    if (n == 0) return 0;
    final d = ByteData.sublistView(b);
    var sum = 0.0;
    for (var i = 0; i < n; i += 4) {
      final v = d.getInt16(i * 2, Endian.little) / 32768.0;
      sum += v * v;
    }
    final rms = math.sqrt(sum / ((n + 3) ~/ 4));
    return (rms * 7).clamp(0.0, 1.0);
  }

  /// لغات نموذج Nova-3 (الأدق). غيرها يعمل بـ Nova-2، وإن رفض Nova-3 الاتصال نرجع إلى Nova-2 تلقائيًا.
  static const _nova3 = {'en', 'ar', 'es', 'fr', 'de', 'it', 'ru', 'ja', 'hi', 'tr', 'id', 'ur', 'fa', 'bn', 'ms', 'zh'};
  bool _nova2Only = false;

  /// كلمات المساجد والخطب، يُعطاها المحرّك حتى يسمعها صحيحة ولا يخلطها بكلمات تشبهها.
  static const _termsAr = [
    'الله', 'سبحانه وتعالى', 'صلى الله عليه وسلم', 'رضي الله عنه', 'رحمه الله', 'القرآن', 'السنة', 'الحديث',
    'الصلاة', 'الزكاة', 'الصيام', 'الحج', 'العمرة', 'رمضان', 'الجمعة', 'الخطبة', 'التوحيد', 'الإيمان', 'الإسلام',
    'التقوى', 'الجنة', 'النار', 'الآخرة', 'المسلمين', 'الصحابة', 'الأنبياء', 'إن شاء الله', 'الحمد لله',
    'أستغفر الله', 'بسم الله الرحمن الرحيم', 'أما بعد', 'عباد الله', 'أيها المسلمون',
  ];
  static const _termsEn = [
    'Allah', 'Prophet Muhammad', 'Quran', 'Sunnah', 'Hadith', 'Salah', 'Zakat', 'Ramadan', 'Hajj', 'Umrah',
    "Jumu'ah", 'Khutbah', 'Tawhid', 'Iman', 'Taqwa', 'Jannah', 'Akhirah', 'Sahabah', 'Insha Allah',
    'Alhamdulillah', 'SubhanAllah', 'Astaghfirullah', 'Bismillah', 'Ummah', 'Masjid', 'Imam', 'Dua',
  ];

  Future<void> _connect() async {
    final nova3 = !_nova2Only && _nova3.contains(lang.code);
    final q = <String, dynamic>{
      'model': nova3 ? 'nova-3' : 'nova-2',
      'language': lang.deepgramCode ?? 'en',
      'punctuate': 'true',
      'smart_format': 'true',
      'interim_results': 'true',
      'endpointing': '400',
      'utterance_end_ms': '1500',
      'encoding': 'linear16',
      'sample_rate': '16000',
      'channels': '1',
    };
    if (nova3 && (lang.code == 'ar' || lang.code == 'en')) {
      q['keyterm'] = lang.code == 'ar' ? _termsAr : _termsEn;
    }
    final uri = Uri.https('api.deepgram.com', '/v1/listen', q)
        .replace(scheme: 'wss');
    try {
      final a = await auth();
      if (a == null) throw Exception('no auth');
      final ws = IOWebSocketChannel.connect(uri,
          headers: {'Authorization': a},
          pingInterval: const Duration(seconds: 10));
      await ws.ready;
      _ws = ws;
      _fails = 0;
      ws.stream.listen(_onMessage, onError: (_) => _reconnect(), onDone: () {
        if (_active) _reconnect();
      });
    } catch (e) {
      // إن رفض Nova-3 هذه اللغة أو الكلمات، نعيد المحاولة بـ Nova-2 دون أن يشعر المستخدم
      if (nova3) {
        _nova2Only = true;
        if (_active) await _connect();
        return;
      }
      _fails++;
      if (_fails >= 3) {
        // ثلاث محاولات فاشلة متتالية: الإنترنت مقطوع، فيكمل التطبيق بمحرّك الهاتف
        if (_active) onLost?.call();
        return;
      }
      if (_active) _reconnect();
    }
  }

  int _fails = 0;

  bool _reconnecting = false;
  void _reconnect() {
    if (_reconnecting || !_active) return;
    _reconnecting = true;
    _ws = null;
    Future.delayed(const Duration(seconds: 2), () async {
      _reconnecting = false;
      if (_active) await _connect();
    });
  }

  void _onMessage(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return;
    }
    final type = j['type'];
    if (type == 'UtteranceEnd') {
      _flush();
      return;
    }
    if (type != 'Results') return;
    final alts = j['channel']?['alternatives'] as List?;
    final text = (alts == null || alts.isEmpty)
        ? ''
        : ((alts.first['transcript'] ?? '') as String).trim();
    final isFinal = j['is_final'] == true;
    final speechFinal = j['speech_final'] == true;
    if (isFinal) {
      if (text.isNotEmpty) _buf = '$_buf $text'.trim();
      final endsSentence = RegExp(r'[.?!]$').hasMatch(_buf);
      if (speechFinal || (endsSentence && _buf.length > 60) || _buf.length > 300) {
        _flush();
      } else if (_buf.isNotEmpty) {
        onPartial?.call(_buf);
      }
    } else if (text.isNotEmpty) {
      onPartial?.call('$_buf $text'.trim());
    }
  }

  void _flush() {
    if (_buf.isNotEmpty) {
      onFinal?.call(_buf);
      _buf = '';
    }
  }

  @override
  Future<void> stop() async {
    _active = false;
    await _audioSub?.cancel();
    try {
      await _rec.stop();
    } catch (_) {}
    try {
      _ws?.sink.add(jsonEncode({'type': 'CloseStream'}));
      await Future.delayed(const Duration(milliseconds: 800));
      await _ws?.sink.close();
    } catch (_) {}
    _flush();
    await _wav?.close();
    _rec.dispose();
  }
}

/// يكتب الصوت الخام إلى ملف WAV يمكن تشغيله لاحقًا.
class _WavWriter {
  final File file;
  final IOSink _sink;
  int _bytes = 0;

  _WavWriter(this.file, this._sink);

  static Future<_WavWriter> open(String path) async {
    final f = File(path);
    final s = f.openWrite();
    s.add(Uint8List(44)); // مكان الترويسة، تُكتب عند الإغلاق
    return _WavWriter(f, s);
  }

  void add(Uint8List data) {
    _sink.add(data);
    _bytes += data.length;
  }

  Future<void> close() async {
    await _sink.flush();
    await _sink.close();
    final raf = await file.open(mode: FileMode.append);
    await raf.setPosition(0);
    await raf.writeFrom(_header(_bytes));
    await raf.close();
  }

  static Uint8List _header(int dataLen) {
    const rate = 16000, ch = 1, bits = 16;
    final b = ByteData(44);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        b.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, ch, Endian.little);
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * ch * bits ~/ 8, Endian.little);
    b.setUint16(32, ch * bits ~/ 8, Endian.little);
    b.setUint16(34, bits, Endian.little);
    str(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    return b.buffer.asUint8List();
  }
}
