import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';
import 'pages.dart';
import 'settings.dart';

/// يتغيّر كلما تغيّرت الإعدادات، فيعاد رسم التطبيق (المظهر وحجم الخط…).
final settingsTick = ValueNotifier<int>(0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(MasjidApp(settings: settings));
}

class MasjidApp extends StatelessWidget {
  final AppSettings settings;
  const MasjidApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: settingsTick,
      builder: (_, __, ___) => MaterialApp(
        title: 'ترجمة المسجد',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(false),
        darkTheme: buildTheme(true),
        themeMode: switch (settings.theme) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: RootShell(settings: settings, onSettingsChanged: () => settingsTick.value++),
      ),
    );
  }
}
