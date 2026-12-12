import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';

/// Firebase-Zugangsdaten werden beim Bauen übergeben (siehe README / GitHub-Secrets):
///   --dart-define=FB_API_KEY=… --dart-define=FB_APP_ID=… --dart-define=FB_SENDER_ID=… --dart-define=FB_PROJECT_ID=…
/// Ohne diese Werte läuft die App normal, nur ohne Push-Benachrichtigungen.
const _fbApiKey = String.fromEnvironment('FB_API_KEY');
const _fbAppId = String.fromEnvironment('FB_APP_ID');
const _fbSender = String.fromEnvironment('FB_SENDER_ID');
const _fbProject = String.fromEnvironment('FB_PROJECT_ID');

@pragma('vm:entry-point')
Future<void> _hintergrund(RemoteMessage message) async {
  // Benachrichtigungen mit "notification"-Teil zeigt Android selbst an – hier ist nichts zu tun.
}

class Push {
  Push._();
  static final Push i = Push._();

  bool aktiv = false;
  String? token;
  final _offen = StreamController<Map<String, dynamic>>.broadcast();

  /// Wird ausgelöst, wenn eine Benachrichtigung angetippt wurde (data: typ, id).
  Stream<Map<String, dynamic>> get geoeffnet => _offen.stream;
  void Function(String titel, String text, Map<String, dynamic> data)? imVordergrund;

  bool get konfiguriert => _fbApiKey.isNotEmpty && _fbAppId.isNotEmpty && _fbSender.isNotEmpty && _fbProject.isNotEmpty;

  Future<void> starten() async {
    if (!konfiguriert || kIsWeb) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(apiKey: _fbApiKey, appId: _fbAppId, messagingSenderId: _fbSender, projectId: _fbProject),
      );
      FirebaseMessaging.onBackgroundMessage(_hintergrund);
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, badge: true, sound: true);
      token = await fm.getToken();
      aktiv = true;
      fm.onTokenRefresh.listen((t) {
        token = t;
        registrieren();
      });
      FirebaseMessaging.onMessage.listen((m) {
        imVordergrund?.call(m.notification?.title ?? str(m.data['titel']), m.notification?.body ?? str(m.data['text']), m.data);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _offen.add(m.data));
      final start = await fm.getInitialMessage();
      if (start != null) Future.delayed(const Duration(milliseconds: 800), () => _offen.add(start.data));
      await registrieren();
      await themenAktualisieren();
    } catch (e) {
      debugPrint('Push nicht verfügbar: $e');
      aktiv = false;
    }
  }

  /// Gerät beim Server registrieren (für persönliche Nachrichten, z. B. Verlegung genehmigt).
  Future<void> registrieren() async {
    if (token == null) return;
    try {
      await Api.i.post('push/register', {'token': token, 'plattform': defaultTargetPlatform.name});
    } catch (_) {}
  }

  int? _teamAbo;

  Future<void> teamKuendigen(int? teamId) async {
    if (!aktiv || teamId == null) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic('team_$teamId');
    } catch (_) {}
    if (_teamAbo == teamId) _teamAbo = null;
  }

  /// Themen abonnieren bzw. kündigen gemäß den Einstellungen.
  Future<void> themenAktualisieren() async {
    if (!aktiv) return;
    final fm = FirebaseMessaging.instance;
    try {
      session.pushNews ? await fm.subscribeToTopic('news') : await fm.unsubscribeFromTopic('news');
      session.pushErgebnisse ? await fm.subscribeToTopic('ergebnisse') : await fm.unsubscribeFromTopic('ergebnisse');
      final team = session.meinTeamId;
      if (_teamAbo != null && (_teamAbo != team || !session.pushTeam)) {
        await fm.unsubscribeFromTopic('team_$_teamAbo');
        _teamAbo = null;
      }
      if (team != null && session.pushTeam) {
        await fm.subscribeToTopic('team_$team');
        _teamAbo = team;
      }
    } catch (e) {
      debugPrint('Themen: $e');
    }
  }
}

/// Navigation beim Antippen einer Benachrichtigung.
typedef PushZiel = void Function(BuildContext context, Map<String, dynamic> data);
