import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'push.dart';
import 'theme.dart';

/// Automatische Abmeldung nach Inaktivität (Dauer kommt vom Server, Standard 10 Minuten).
///
/// * Jede Berührung des Bildschirms zählt als Aktivität (siehe `Listener` in main.dart).
/// * Eine Minute vorher erscheint ein Hinweis mit „Angemeldet bleiben“.
/// * Auch im Hintergrund läuft die Zeit weiter: wer die App länger als die eingestellte
///   Zeit verlässt, ist beim Zurückkommen abgemeldet.
/// * Arbeitet man länger ohne Serverkontakt (z. B. beim Tippen), meldet die App die
///   Aktivität höchstens einmal pro Minute an den Server, damit er das Token nicht verwirft.
class Inaktivitaet with WidgetsBindingObserver {
  Inaktivitaet._();
  static final Inaktivitaet i = Inaktivitaet._();

  static const _key = 'letzte_aktivitaet';
  DateTime _letzte = DateTime.now();
  DateTime _ping = DateTime.now();
  DateTime _gespeichert = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _timer;
  bool _warnungOffen = false;
  bool _warAngemeldet = false;
  GlobalKey<NavigatorState>? _nav;
  GlobalKey<ScaffoldMessengerState>? _messenger;

  void starten(GlobalKey<NavigatorState> nav, GlobalKey<ScaffoldMessengerState> messenger) {
    _nav = nav;
    _messenger = messenger;
    WidgetsBinding.instance.addObserver(this);
    // Zeitpunkt der letzten Aktivität aus der vorherigen Nutzung (App wurde zwischendurch beendet)
    final ms = session.prefs?.getInt(_key);
    if (ms != null && ms > 0) _letzte = DateTime.fromMillisecondsSinceEpoch(ms);
    _warAngemeldet = session.angemeldet;
    session.addListener(_sessionGeaendert);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _pruefen());
    _pruefen();
  }

  /// Nach dem Abmelden (auch durch den Server) das Gerät wieder anonym registrieren,
  /// damit keine persönlichen Benachrichtigungen mehr ankommen.
  void _sessionGeaendert() {
    final jetzt = session.angemeldet;
    if (jetzt && !_warAngemeldet) aktivitaet();   // frisch angemeldet: Zeit beginnt neu
    if (!jetzt && _warAngemeldet) unawaited(Push.i.registrieren());
    _warAngemeldet = jetzt;
  }

  /// Wird bei jeder Berührung aufgerufen.
  void aktivitaet() {
    final n = DateTime.now();
    _letzte = n;
    if (n.difference(_gespeichert).inSeconds >= 20) {
      _gespeichert = n;
      unawaited(session.prefs?.setInt(_key, n.millisecondsSinceEpoch));
    }
    if (session.angemeldet && n.difference(_ping).inSeconds >= 60) {
      _ping = n;
      unawaited(Api.i.post('auth/aktiv').then((_) {}, onError: (_) {}));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _pruefen();
    } else if (state == AppLifecycleState.paused) {
      unawaited(session.prefs?.setInt(_key, _letzte.millisecondsSinceEpoch));
    }
  }

  void _pruefen() {
    if (!session.angemeldet) return;
    final limit = session.autoLogoutMinuten * 60;
    final idle = DateTime.now().difference(_letzte).inSeconds;
    if (idle >= limit) {
      unawaited(_abmelden());
    } else if (idle >= limit - 60 && !_warnungOffen) {
      _warnen(limit - idle);
    }
  }

  void _warnen(int sekunden) {
    final ctx = _nav?.currentContext;
    if (ctx == null) return;
    _warnungOffen = true;
    showDialog<void>(
      context: ctx,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Noch da?'),
        content: Text('Du wirst in etwa $sekunden Sekunden automatisch abgemeldet, weil du '
            '${session.autoLogoutMinuten} Minuten nichts gemacht hast.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              unawaited(_abmelden(still: true));
            },
            child: const Text('Abmelden'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Pdl.gold, foregroundColor: const Color(0xFF1A1205)),
            onPressed: () {
              Navigator.pop(c);
              _ping = DateTime.fromMillisecondsSinceEpoch(0);
              aktivitaet();   // sofort beim Server melden
            },
            child: const Text('Angemeldet bleiben'),
          ),
        ],
      ),
    ).whenComplete(() => _warnungOffen = false);
  }

  Future<void> _abmelden({bool still = false}) async {
    if (!session.angemeldet) return;
    final minuten = session.autoLogoutMinuten;
    // Alle geöffneten Verwaltungsseiten und Dialoge schließen
    _nav?.currentState?.popUntil((r) => r.isFirst);
    _warnungOffen = false;
    await session.abmelden(pushToken: Push.i.token);
    if (!still) {
      _messenger?.currentState?.showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text('Du wurdest nach $minuten Minuten ohne Aktivität automatisch abgemeldet.'),
      ));
    }
  }
}
