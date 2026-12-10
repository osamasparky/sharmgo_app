import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/localization/locale_provider.dart';
import 'sg/data/sg_prefs.dart';
import 'sg/sg_router.dart';
import 'sg/theme/sg_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  runApp(const ProviderScope(child: SharmGoApp()));
}

class SharmGoApp extends ConsumerWidget {
  const SharmGoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(sgRouterProvider);
    final locale = ref.watch(localeProvider);
    final currency = ref.watch(sgCurrencyProvider);
    // Read by tr()/sgMoney() everywhere; the keyed subtree below rebuilds all screens on change.
    SgFmt.lang = locale.languageCode;
    SgFmt.currency = currency;

    return MaterialApp.router(
      title: 'Sharm GO',
      debugShowCheckedModeBanner: false,
      theme: SG.theme(),
      themeMode: ThemeMode.light,
      routerConfig: router,
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.15)),
          child: _RebuildOnChange(
            token: '${locale.languageCode}-${currency.code}',
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

/// Re-runs every build method below it when [token] changes (language / currency),
/// so strings and prices from tr()/sgMoney() refresh even inside const widgets.
class _RebuildOnChange extends StatefulWidget {
  final String token;
  final Widget child;
  const _RebuildOnChange({required this.token, required this.child});
  @override
  State<_RebuildOnChange> createState() => _RebuildOnChangeState();
}

class _RebuildOnChangeState extends State<_RebuildOnChange> {
  @override
  void didUpdateWidget(covariant _RebuildOnChange old) {
    super.didUpdateWidget(old);
    if (old.token != widget.token) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void mark(Element e) {
          e.markNeedsBuild();
          e.visitChildren(mark);
        }

        (context as Element).visitChildren(mark);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
