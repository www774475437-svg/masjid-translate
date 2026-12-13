import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'i18n.dart';
import 'kit.dart';

/// خانة المطوّر: تُفتح بسبع ضغطات على رقم النسخة ثم رمز المطوّر.
/// تعرض إحصائيات البث للمصلّين لكل شهر من الخادم.
Future<void> openDeveloper(BuildContext context) async {
  final p = await SharedPreferences.getInstance();
  var code = p.getString('devCode') ?? '';
  if (code.isEmpty) {
    if (!context.mounted) return;
    final ctl = TextEditingController();
    final v = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(t('devArea')),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: ctl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            placeholder: t('devCode'),
            textAlign: TextAlign.center,
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: Text(t('open'))),
        ],
      ),
    );
    if (v == null || v.isEmpty) return;
    code = v.toUpperCase();
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeveloperPage(code: code)));
}

class DeveloperPage extends StatefulWidget {
  final String code;
  const DeveloperPage({super.key, required this.code});
  @override
  State<DeveloperPage> createState() => _DeveloperPageState();
}

class _DeveloperPageState extends State<DeveloperPage> {
  Map? _data;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await http
          .get(Uri.parse('$kCloudApi/dev-stats?code=${Uri.encodeQueryComponent(widget.code)}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode == 403) {
        final p = await SharedPreferences.getInstance();
        await p.remove('devCode');
        if (mounted) setState(() => _err = t('devWrong'));
        return;
      }
      if (r.statusCode != 200) throw Exception();
      final p = await SharedPreferences.getInstance();
      await p.setString('devCode', widget.code);
      if (mounted) setState(() => _data = jsonDecode(utf8.decode(r.bodyBytes)) as Map);
    } catch (_) {
      if (mounted) setState(() => _err = t('liveFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final months = (_data?['months'] as List?) ?? const [];
    final limit = (_data?['limit'] as num?) ?? 0;
    return KitPage(
      title: t('devArea'),
      body: _err != null
          ? Center(child: Text(_err!, style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)))
          : _data == null
              ? const Center(child: CupertinoActivityIndicator(radius: 14))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                    GroupCard(title: t('devLive'), footer: t('devLiveFooter', {'n': limit}), children: [
                      if (months.isEmpty)
                        GroupTile(icon: CupertinoIcons.chart_bar_alt_fill, color: IosColors.gray, title: t('devNoData')),
                      for (final m in months)
                        GroupTile(
                          icon: CupertinoIcons.chart_bar_alt_fill,
                          color: IosColors.purple,
                          title: '${m['month']}',
                          subtitle: t('devMonth', {
                            'rooms': m['rooms'] ?? 0,
                            'watch': m['watch'] ?? 0,
                            'peak': m['peak'] ?? 0,
                            'segs': m['segs'] ?? 0,
                          }),
                        ),
                    ]),
                    GroupCard(title: t('devCost'), children: [
                      GroupTile(
                        icon: CupertinoIcons.checkmark_shield_fill,
                        color: IosColors.green,
                        title: t('devFree'),
                        subtitle: t('devFreeSub'),
                      ),
                    ]),
                  ]),
                ),
    );
  }
}
