import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'demo.dart';
import 'i18n.dart';
import 'kit.dart';
import 'onboarding.dart';
import 'pages.dart';
import 'pro.dart';
import 'settings.dart';

/// يتغيّر كلما تغيّرت الإعدادات، فيعاد رسم التطبيق (اللغة والمظهر وحجم الخط…).
final settingsTick = ValueNotifier<int>(0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadDemo();
  final settings = await AppSettings.load(firstPair: I18n.defaultPair());
  I18n.apply(settings);
  await Pro.I.load();
  Pro.I.connect(); // في الخلفية: سعر الاشتراك وحالته من المتجر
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
      builder: (_, __, ___) {
        I18n.apply(settings);
        return MaterialApp(
      scrollBehavior: const CupertinoScrollBehavior(),
          title: t('appName'),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          darkTheme: buildTheme(true),
          themeMode: switch (settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          locale: Locale(I18n.ui),
          supportedLocales: [for (final c in kTables.keys) Locale(c)],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: I18n.rtl ? TextDirection.rtl : TextDirection.ltr,
            child: child!,
          ),
          home: Pro.I.onboarded
              ? RootShell(
                  key: ValueKey(I18n.ui),
                  settings: settings,
                  onSettingsChanged: () => settingsTick.value++,
                )
              : Welcome(onDone: () => settingsTick.value++),
        );
      },
    );
  }
}
