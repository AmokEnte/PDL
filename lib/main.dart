import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'inaktiv.dart';
import 'push.dart';
import 'screens/begegnung.dart';
import 'screens/ergebnis_erfassen.dart';
import 'screens/gruppen.dart';
import 'screens/mehr.dart';
import 'screens/nachrichten.dart';
import 'screens/news.dart';
import 'screens/spielplan.dart';
import 'screens/start.dart';
import 'screens/statistik.dart';
import 'screens/tabelle.dart';
import 'screens/verlegungen.dart';
import 'theme.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Pdl.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await session.laden();
  runApp(const PdlApp());
  Inaktivitaet.i.starten(navigatorKey, messengerKey);
  unawaited(Push.i.starten());
}

class PdlApp extends StatelessWidget {
  const PdlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pfalz Dart Liga',
      debugShowCheckedModeBanner: false,
      theme: Pdl.theme(),
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Jede Berührung zählt als Aktivität (automatische Abmeldung nach Inaktivität)
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => Inaktivitaet.i.aktivitaet(),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const Shell(),
    );
  }
}

/// Öffnet das Ziel einer Push-Benachrichtigung.
void pushZielOeffnen(Map<String, dynamic> data) {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  final id = toInt(data['id']);
  switch (str(data['typ'])) {
    case 'begegnung':
      if (id > 0) nav.push(MaterialPageRoute(builder: (_) => BegegnungScreen(id: id)));
      break;
    case 'news':
      if (id > 0) nav.push(MaterialPageRoute(builder: (_) => NewsDetailScreen(id: id)));
      break;
    case 'ergebnis':
      if (id > 0) nav.push(MaterialPageRoute(builder: (_) => ErgebnisErfassenScreen(id: id)));
      break;
    case 'verlegungen':
      nav.push(MaterialPageRoute(builder: (_) => const VerlegungenScreen()));
      break;
    case 'nachricht':
      if (!session.angemeldet) break;
      final partner = toInt(data['partner']);
      final gruppe = toInt(data['gruppe']);
      if (str(data['art']) == 'gruppe' && gruppe > 0) {
        nav.push(MaterialPageRoute(builder: (_) => GruppeScreen(gruppeId: gruppe)));
      } else if (str(data['art']) == 'direkt' && partner > 0) {
        nav.push(MaterialPageRoute(builder: (_) => GespraechScreen(partnerId: partner)));
      } else if (id > 0) {
        nav.push(MaterialPageRoute(builder: (_) => RundnachrichtScreen(id: id)));
      } else {
        nav.push(MaterialPageRoute(builder: (_) => const NachrichtenScreen()));
      }
      break;
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  StreamSubscription<Map<String, dynamic>>? _sub;

  static const _ziele = [
    (Icons.home_outlined, Icons.home_rounded, 'Start'),
    (Icons.leaderboard_outlined, Icons.leaderboard_rounded, 'Tabelle'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Spielplan'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Statistik'),
    (Icons.menu_rounded, Icons.menu_open_rounded, 'Mehr'),
  ];

  @override
  void initState() {
    super.initState();
    _sub = Push.i.geoeffnet.listen(pushZielOeffnen);
    Push.i.imVordergrund = (titel, text, data) {
      messengerKey.currentState?.showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titel, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (text.isNotEmpty) Text(text),
        ]),
        action: data['typ'] != null ? SnackBarAction(label: 'Ansehen', textColor: Pdl.goldHi, onPressed: () => pushZielOeffnen(data)) : null,
      ));
    };
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _wechseln(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final seiten = [
      StartScreen(onTab: _wechseln),
      const TabelleScreen(),
      const SpielplanScreen(),
      const StatistikScreen(),
      const MehrScreen(),
    ];
    final body = IndexedStack(index: _index, children: seiten);
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 720) {
        // Tablet: Navigationsleiste links
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _wechseln,
              extended: c.maxWidth >= 1150,
              backgroundColor: const Color(0xFF08080A),
              indicatorColor: Pdl.goldTint,
              selectedIconTheme: const IconThemeData(color: Pdl.goldHi),
              unselectedIconTheme: const IconThemeData(color: Pdl.muted),
              selectedLabelTextStyle: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w700),
              unselectedLabelTextStyle: const TextStyle(color: Pdl.text2),
              labelType: c.maxWidth >= 1150 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ClipOval(child: Image.asset('assets/img/logo.jpg', width: 56, height: 56)),
              ),
              destinations: [
                for (final z in _ziele) NavigationRailDestination(icon: Icon(z.$1), selectedIcon: Icon(z.$2), label: Text(z.$3)),
              ],
            ),
            const VerticalDivider(width: 1, color: Pdl.line),
            Expanded(child: body),
          ]),
        );
      }
      // Handy: Navigationsleiste unten
      return Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _wechseln,
          backgroundColor: const Color(0xFF08080A),
          indicatorColor: Pdl.goldTint,
          height: 66,
          destinations: [
            for (final z in _ziele)
              NavigationDestination(icon: Icon(z.$1, color: Pdl.muted), selectedIcon: Icon(z.$2, color: Pdl.goldHi), label: z.$3),
          ],
        ),
      );
    });
  }
}
