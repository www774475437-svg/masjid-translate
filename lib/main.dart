import 'package:flutter/material.dart';

import 'pages.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  runApp(MasjidApp(settings: settings));
}

class MasjidApp extends StatelessWidget {
  final AppSettings settings;
  const MasjidApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1B6B4F);
    return MaterialApp(
      title: 'ترجمة المسجد',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: seed, useMaterial3: true, brightness: Brightness.light),
      darkTheme: ThemeData(
          colorSchemeSeed: seed, useMaterial3: true, brightness: Brightness.dark),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: HomePage(settings: settings),
    );
  }
}
