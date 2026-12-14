import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Adresse der Website. Beim Bauen änderbar mit
/// `flutter build apk --dart-define=API_BASE=https://meine-domain.de`
const String apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://pfalz-dart-liga.de');

class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.errors = const []});
  final String message;
  final int status;
  final List<String> errors;
  @override
  String toString() => message;
}

/// Kleine Hilfen für den Zugriff auf JSON-Daten.
typedef Json = Map<String, dynamic>;
String str(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
int? intOrNull(dynamic v) => v == null ? null : (v is int ? v : int.tryParse(v.toString()));
int toInt(dynamic v, [int fallback = 0]) => intOrNull(v) ?? fallback;
double? dbl(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
Json obj(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> objs(dynamic v) => v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Json>[];

class Api {
  Api._();
  static final Api i = Api._();
  String? token;
  bool _hintergrund = false;

  Uri _uri(String route, [Map<String, String>? query]) {
    final q = <String, String>{'r': route, ...?query};
    return Uri.parse('$apiBase/api/index.php').replace(queryParameters: q);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (_hintergrund) 'X-Hintergrund': '1',
        if (token != null) 'Authorization': 'Bearer $token',
        if (token != null) 'X-Auth-Token': token!,
      };

  /// [hintergrund]: automatische Aktualisierung (zählt nicht als Aktivität für die automatische Abmeldung).
  Future<dynamic> get(String route, [Map<String, String>? query, bool hintergrund = false]) async {
    _hintergrund = hintergrund;
    final h = _headers;
    _hintergrund = false;
    final res = await _send(() => http.get(_uri(route, query), headers: h));
    return _parse(res);
  }

  Future<dynamic> post(String route, [Map<String, dynamic>? body]) async {
    final res = await _send(() => http.post(_uri(route),
        headers: {..._headers, 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body ?? {})));
    return _parse(res);
  }

  /// Formular mit optionaler Datei (z. B. News-Bild).
  Future<dynamic> postMultipart(String route, Map<String, String> fields, {String? fileField, String? filePath}) async {
    final req = http.MultipartRequest('POST', _uri(route))
      ..headers.addAll(_headers)
      ..fields.addAll(fields);
    if (fileField != null && filePath != null) req.files.add(await http.MultipartFile.fromPath(fileField, filePath));
    final streamed = await _send(() => req.send());
    return _parse(await http.Response.fromStream(streamed));
  }

  /// Formular mit mehreren Dateien (Verwaltung): files = Feldname → Pfad auf dem Gerät.
  Future<dynamic> postFormular(String route, Map<String, String> fields, Map<String, String> files) async {
    final req = http.MultipartRequest('POST', _uri(route))
      ..headers.addAll(_headers)
      ..fields.addAll(fields);
    for (final e in files.entries) {
      req.files.add(await http.MultipartFile.fromPath(e.key, e.value));
    }
    final streamed = await _send(() => req.send());
    return _parse(await http.Response.fromStream(streamed));
  }

  Future<T> _send<T>(Future<T> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw ApiException('Der Server antwortet nicht. Bitte prüfe deine Internetverbindung.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Keine Verbindung zum Server. Bitte prüfe deine Internetverbindung.');
    }
  }

  dynamic _parse(http.Response res) {
    dynamic j;
    try {
      j = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Unerwartete Antwort vom Server (${res.statusCode}).', status: res.statusCode);
    }
    if (j is Map && j['ok'] == true) return j['data'];
    final msg = j is Map ? str(j['error'], 'Fehler ${res.statusCode}') : 'Fehler ${res.statusCode}';
    final errs = j is Map && j['errors'] is List ? (j['errors'] as List).map((e) => e.toString()).toList() : <String>[msg];
    if (res.statusCode == 401 && token != null) session.lokalAbmelden();
    throw ApiException(msg, status: res.statusCode, errors: errs);
  }
}

/// Anmeldestatus und Einstellungen der App.
class Session extends ChangeNotifier {
  Json? benutzer;
  SharedPreferences? _prefs;
  int? meinTeamId;
  String? meinTeamName;
  bool pushNews = true;
  bool pushErgebnisse = true;
  bool pushTeam = true;

  bool get angemeldet => Api.i.token != null && benutzer != null;
  bool get admin => benutzer?['admin'] == true;
  List<String> get rechte => (benutzer?['rechte'] as List?)?.map((e) => e.toString()).toList() ?? const [];
  bool can(String recht) => admin || rechte.contains(recht);
  bool canAny(List<String> r) => r.any(can);
  Json? get team => benutzer?['team'] == null ? null : obj(benutzer!['team']);
  String get name => '${str(benutzer?['vorname'])} ${str(benutzer?['nachname'])}'.trim();
  /// Minuten ohne Aktivität bis zur automatischen Abmeldung (vom Server vorgegeben).
  int get autoLogoutMinuten => (intOrNull(benutzer?['auto_logout_min']) ?? 10).clamp(5, 240);
  SharedPreferences? get prefs => _prefs;

  Future<void> laden() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    Api.i.token = p.getString('token');
    final b = p.getString('benutzer');
    if (b != null) {
      try {
        benutzer = Map<String, dynamic>.from(jsonDecode(b) as Map);
      } catch (_) {}
    }
    meinTeamId = p.getInt('mein_team_id');
    meinTeamName = p.getString('mein_team_name');
    pushNews = p.getBool('push_news') ?? true;
    pushErgebnisse = p.getBool('push_ergebnisse') ?? true;
    pushTeam = p.getBool('push_team') ?? true;
    notifyListeners();
    if (Api.i.token != null) unawaited(aktualisieren());
  }

  Future<void> aktualisieren() async {
    try {
      benutzer = obj(await Api.i.get('auth/me'));
      await _prefs?.setString('benutzer', jsonEncode(benutzer));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> anmelden(String email, String passwort) async {
    final d = obj(await Api.i.post('auth/login', {'email': email.trim(), 'passwort': passwort, 'geraet': 'App ${defaultTargetPlatform.name}'}));
    Api.i.token = str(d['token']);
    benutzer = obj(d['benutzer']);
    await _prefs?.setString('token', Api.i.token!);
    await _prefs?.setString('benutzer', jsonEncode(benutzer));
    notifyListeners();
  }

  Future<void> abmelden({String? pushToken}) async {
    try {
      await Api.i.post('auth/logout', {if (pushToken != null) 'push_token': pushToken});
    } catch (_) {}
    await lokalAbmelden();
  }

  Future<void> lokalAbmelden() async {
    Api.i.token = null;
    benutzer = null;
    await _prefs?.remove('token');
    await _prefs?.remove('benutzer');
    notifyListeners();
  }

  Future<void> setMeinTeam(int? id, String? name) async {
    meinTeamId = id;
    meinTeamName = name;
    if (id == null) {
      await _prefs?.remove('mein_team_id');
      await _prefs?.remove('mein_team_name');
    } else {
      await _prefs?.setInt('mein_team_id', id);
      await _prefs?.setString('mein_team_name', name ?? '');
    }
    notifyListeners();
  }

  Future<void> setPush({bool? news, bool? ergebnisse, bool? teamPush}) async {
    if (news != null) pushNews = news;
    if (ergebnisse != null) pushErgebnisse = ergebnisse;
    if (teamPush != null) pushTeam = teamPush;
    await _prefs?.setBool('push_news', pushNews);
    await _prefs?.setBool('push_ergebnisse', pushErgebnisse);
    await _prefs?.setBool('push_team', pushTeam);
    notifyListeners();
  }
}

final session = Session();

/// Zwischenspeicher für Saisons/Ligen (werden auf mehreren Seiten gebraucht).
class LigaCache {
  static List<Json>? _saisons;
  static Future<List<Json>> saisons({bool neu = false}) async {
    if (_saisons != null && !neu) return _saisons!;
    _saisons = objs(await Api.i.get('saisons'));
    return _saisons!;
  }

  static Future<List<Json>> ligenAktiv() async {
    final s = await saisons();
    if (s.isEmpty) return [];
    final aktiv = s.firstWhere((x) => x['aktiv'] == true, orElse: () => s.first);
    return objs(aktiv['ligen']);
  }
}
