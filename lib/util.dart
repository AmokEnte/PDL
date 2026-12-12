import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _wt = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _wtLang = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
const _mon = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];
const _monLang = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

DateTime? parseDt(dynamic s) {
  if (s == null) return null;
  final v = s.toString();
  if (v.isEmpty) return null;
  return DateTime.tryParse(v.contains('T') || v.length <= 10 ? v : v.replaceFirst(' ', 'T'));
}

String _2(int n) => n.toString().padLeft(2, '0');
String datum(dynamic s, {bool wochentag = false}) {
  final d = parseDt(s);
  if (d == null) return '–';
  return '${wochentag ? '${_wt[d.weekday - 1]}, ' : ''}${_2(d.day)}.${_2(d.month)}.${d.year}';
}
String uhrzeit(dynamic s) {
  final d = parseDt(s);
  return d == null ? '' : '${_2(d.hour)}:${_2(d.minute)}';
}
String terminText(dynamic s) {
  final d = parseDt(s);
  if (d == null) return 'Termin offen';
  return '${_wt[d.weekday - 1]}, ${_2(d.day)}.${_2(d.month)}.${d.year} · ${_2(d.hour)}:${_2(d.minute)} Uhr';
}
String datumLang(dynamic s) {
  final d = parseDt(s);
  if (d == null) return '–';
  return '${_wtLang[d.weekday - 1]}, ${d.day}. ${_monLang[d.month - 1]} ${d.year}';
}
String monatKurz(DateTime d) => _mon[d.month - 1];
/// Format für die API: "2027-02-13 20:00"
String apiDatum(DateTime d) => '${d.year}-${_2(d.month)}-${_2(d.day)} ${_2(d.hour)}:${_2(d.minute)}';

String zahl(dynamic v, [int nachkomma = 2]) {
  if (v == null) return '–';
  final d = v is num ? v.toDouble() : double.tryParse(v.toString());
  if (d == null) return '–';
  return d.toStringAsFixed(nachkomma).replaceAll('.', ',');
}
String signed(int n) => n > 0 ? '+$n' : '$n';
String groesse(int b) => b >= 1048576 ? '${zahl(b / 1048576, 1)} MB' : (b >= 1024 ? '${(b / 1024).round()} KB' : '$b B');

String initialen(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
  final s = parts.map((p) => p.substring(0, 1).toUpperCase()).join();
  return s.isEmpty ? '?' : s;
}

Future<void> oeffnen(BuildContext context, String? url) async {
  if (url == null || url.isEmpty) return;
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) meldung(context, 'Link konnte nicht geöffnet werden.');
}

void meldung(BuildContext context, String text, {bool fehler = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: fehler ? const Color(0xFF5A0F1C) : null,
  ));
}

/// Breakpoints für Handy / Tablet
bool istTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= 720;
int spalten(BuildContext context, {double minBreite = 320}) {
  final w = MediaQuery.sizeOf(context).width;
  return (w / minBreite).floor().clamp(1, 4).toInt();
}
