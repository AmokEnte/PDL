import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';
import 'turniere.dart';

const _monate = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const _wochentage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

Color kalenderFarbe(String typ) => typ == 'turnier' ? Pdl.redHi : (typ == 'termin' ? const Color(0xFF9B87F5) : Pdl.gold);

/// Kalender mit allen Spielen, Turnieren und Vereinsterminen (Monatsansicht + Tagesliste).
class KalenderScreen extends StatefulWidget {
  const KalenderScreen({super.key});
  @override
  State<KalenderScreen> createState() => _KalenderScreenState();
}

class _KalenderScreenState extends State<KalenderScreen> {
  late DateTime _monat;
  DateTime? _tag;
  bool _nurMeinTeam = false;
  final Set<String> _arten = {'spiel', 'turnier', 'termin'};
  final _key = GlobalKey<DataViewState<List<Json>>>();

  int? get _teamId => toInt(session.team?['id']) > 0 ? toInt(session.team?['id']) : session.meinTeamId;
  String? get _teamName => session.team != null ? str(session.team?['name']) : session.meinTeamName;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _monat = DateTime(n.year, n.month);
    _tag = DateTime(n.year, n.month, n.day);
  }

  String get _monatParam => '${_monat.year}-${_monat.month.toString().padLeft(2, '0')}';

  Future<List<Json>> _laden() async {
    final d = obj(await Api.i.get('kalender', {
      'monat': _monatParam,
      if (_nurMeinTeam && _teamId != null) 'team': '$_teamId',
      if (_arten.length < 3) 'arten': _arten.join(','),
    }));
    return objs(d['eintraege']);
  }

  void _wechseln(int monate) {
    setState(() {
      _monat = DateTime(_monat.year, _monat.month + monate);
      final heute = DateTime.now();
      _tag = (_monat.year == heute.year && _monat.month == heute.month) ? DateTime(heute.year, heute.month, heute.day) : null;
    });
    _key.currentState?.reload();
  }

  void _heute() {
    final n = DateTime.now();
    setState(() {
      _monat = DateTime(n.year, n.month);
      _tag = DateTime(n.year, n.month, n.day);
    });
    _key.currentState?.reload();
  }

  /// Einträge je Kalendertag (mehrtägige Termine an jedem Tag).
  Map<String, List<Json>> _nachTagen(List<Json> liste) {
    final out = <String, List<Json>>{};
    for (final e in liste) {
      final start = parseDt(e['beginn']);
      if (start == null) continue;
      var ende = parseDt(e['ende']) ?? start;
      if (ende.isBefore(start)) ende = start;
      var d = DateTime(start.year, start.month, start.day);
      final letzter = DateTime(ende.year, ende.month, ende.day);
      var n = 0;
      while (!d.isAfter(letzter) && n < 62) {
        out.putIfAbsent(_k(d), () => []).add(e);
        d = DateTime(d.year, d.month, d.day + 1);
        n++;
      }
    }
    return out;
  }

  static String _k(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final team = _teamId;
    return Scaffold(
      appBar: AppBar(title: const Text('KALENDER'), actions: [
        TextButton(onPressed: _heute, child: const Text('Heute', style: TextStyle(color: Pdl.goldHi))),
      ]),
      body: DataView<List<Json>>(
        key: _key,
        load: _laden,
        builder: (context, liste, reload) {
          final tage = _nachTagen(liste);
          final imMonat = tage.keys.where((k) => k.startsWith(_monatParam)).toList()..sort();
          final auswahl = _tag != null ? (tage[_k(_tag!)] ?? <Json>[]) : <Json>[];
          return PageList(children: [
            // Filter
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in const [('spiel', 'Spiele'), ('turnier', 'Turniere'), ('termin', 'Termine')])
                FilterChip(
                  label: Text(a.$2),
                  selected: _arten.contains(a.$1),
                  avatar: CircleAvatar(radius: 5, backgroundColor: kalenderFarbe(a.$1)),
                  showCheckmark: false,
                  selectedColor: Pdl.goldTint,
                  side: BorderSide(color: _arten.contains(a.$1) ? Pdl.lineGold : Pdl.line2),
                  onSelected: (v) {
                    if (!v && _arten.length == 1) return;   // mindestens eine Art bleibt aktiv
                    setState(() => v ? _arten.add(a.$1) : _arten.remove(a.$1));
                    reload();
                  },
                ),
              if (team != null)
                FilterChip(
                  label: Text(_nurMeinTeam ? 'Nur ${_teamName ?? 'mein Team'}' : 'Nur mein Team'),
                  selected: _nurMeinTeam,
                  showCheckmark: false,
                  avatar: const Icon(Icons.shield_outlined, size: 16, color: Pdl.goldHi),
                  selectedColor: Pdl.goldTint,
                  side: BorderSide(color: _nurMeinTeam ? Pdl.lineGold : Pdl.line2),
                  onSelected: (v) {
                    setState(() => _nurMeinTeam = v);
                    reload();
                  },
                ),
            ]),
            if (_nurMeinTeam) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Es werden nur die Spiele deiner Mannschaft gezeigt.', style: TextStyle(color: Pdl.muted, fontSize: 12))),
            const SizedBox(height: 14),
            // Monatskopf
            Row(children: [
              IconButton(onPressed: () => _wechseln(-1), icon: const Icon(Icons.chevron_left), tooltip: 'Vorheriger Monat'),
              Expanded(child: Center(child: GoldTitle('${_monate[_monat.month - 1]} ${_monat.year}', size: 24))),
              IconButton(onPressed: () => _wechseln(1), icon: const Icon(Icons.chevron_right), tooltip: 'Nächster Monat'),
            ]),
            const SizedBox(height: 6),
            GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() > 250) _wechseln(v < 0 ? 1 : -1);
              },
              child: _Raster(
                monat: _monat,
                tage: tage,
                auswahl: _tag,
                onTap: (d) => setState(() => _tag = (_tag != null && _k(_tag!) == _k(d)) ? null : d),
              ),
            ),
            const SizedBox(height: 18),
            if (_tag != null) ...[
              Row(children: [
                Expanded(child: Text(datumLang(_k(_tag!)), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                TextButton(onPressed: () => setState(() => _tag = null), child: const Text('Ganzer Monat')),
              ]),
              const SizedBox(height: 6),
              if (auswahl.isEmpty)
                const EmptyView('An diesem Tag steht nichts im Kalender.', icon: Icons.event_available_outlined)
              else
                for (final e in auswahl) KalenderEintrag(e: e),
            ] else ...[
              Text('Alle Einträge im ${_monate[_monat.month - 1]}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              if (imMonat.isEmpty)
                const EmptyView('In diesem Monat stehen keine Einträge im Kalender.', icon: Icons.event_available_outlined)
              else
                for (final k in imMonat) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: Text(datumLang(k), style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  for (final e in tage[k]!) KalenderEintrag(e: e),
                ],
            ],
          ]);
        },
      ),
    );
  }
}

class _Raster extends StatelessWidget {
  const _Raster({required this.monat, required this.tage, required this.auswahl, required this.onTap});
  final DateTime monat;
  final Map<String, List<Json>> tage;
  final DateTime? auswahl;
  final void Function(DateTime) onTap;

  @override
  Widget build(BuildContext context) {
    final erster = DateTime(monat.year, monat.month, 1);
    final start = DateTime(erster.year, erster.month, 1 - (erster.weekday - 1));
    final anzahlTage = DateTime(monat.year, monat.month + 1, 0).day;
    final zellen = ((erster.weekday - 1 + anzahlTage) / 7).ceil() * 7;
    final heute = DateTime.now();
    final wochen = <Widget>[];
    for (var w = 0; w < zellen ~/ 7; w++) {
      wochen.add(Row(children: [
        for (var t = 0; t < 7; t++) Expanded(child: _zelle(DateTime(start.year, start.month, start.day + w * 7 + t), heute)),
      ]));
    }
    return Container(
      decoration: BoxDecoration(color: Pdl.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Pdl.line)),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      child: Column(children: [
        Row(children: [
          for (final w in _wochentage)
            Expanded(child: Center(child: Text(w.toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: Pdl.muted)))),
        ]),
        const SizedBox(height: 6),
        ...wochen,
      ]),
    );
  }

  Widget _zelle(DateTime d, DateTime heute) {
    final key = _KalenderScreenState._k(d);
    final liste = tage[key] ?? const <Json>[];
    final imMonat = d.month == monat.month;
    final istHeute = d.year == heute.year && d.month == heute.month && d.day == heute.day;
    final gewaehlt = auswahl != null && _KalenderScreenState._k(auswahl!) == key;
    final typen = <String>[];
    for (final e in liste) {
      if (typen.length >= 4) break;
      typen.add(str(e['typ']));
    }
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onTap(d),
      child: Container(
        height: 48,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: gewaehlt ? Pdl.goldTint : null,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: gewaehlt ? Pdl.lineGold : Colors.transparent),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: istHeute ? const BoxDecoration(gradient: Pdl.goldButton, shape: BoxShape.circle) : null,
            child: Text('${d.day}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: istHeute ? const Color(0xFF1A1205) : (imMonat ? Pdl.text : Pdl.muted.withAlpha(110)),
                )),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 6,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final t in typen)
                Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: kalenderFarbe(t), shape: BoxShape.circle)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Ein Kalendereintrag (Spiel, Turnier oder Termin).
class KalenderEintrag extends StatelessWidget {
  const KalenderEintrag({super.key, required this.e});
  final Json e;

  @override
  Widget build(BuildContext context) {
    final typ = str(e['typ']);
    final status = str(e['status']);
    final abgesagt = status == 'abgesagt';
    final unter = [str(e['kategorie']), if (e['ort'] != null && str(e['ort']).isNotEmpty) str(e['ort'])].join(' · ');
    Widget? rechts;
    if (abgesagt) {
      rechts = _Pill('abgesagt', Pdl.redHi);
    } else if (status == 'live') {
      rechts = LiveBadge(text: 'LIVE ${str(e['ergebnis'])}');
    } else if (e['ergebnis'] != null) {
      rechts = _Pill(str(e['ergebnis']), Pdl.gold);
    } else if (e['verlegt'] == true) {
      rechts = _Pill('verlegt', Pdl.muted);
    } else if (status == 'intern') {
      rechts = _Pill('intern', Pdl.muted);
    }
    return PdlCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      onTap: () => _oeffnen(context),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 4, decoration: BoxDecoration(color: kalenderFarbe(typ), borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)))),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Opacity(
                opacity: abgesagt ? .55 : 1,
                child: Row(children: [
                  SizedBox(
                    width: 62,
                    child: Text(str(e['zeit']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Pdl.text2)),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(str(e['titel']),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w800, decoration: abgesagt ? TextDecoration.lineThrough : null)),
                      if (unter.isNotEmpty) Text(unter, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                    ]),
                  ),
                  if (rechts != null) ...[const SizedBox(width: 8), rechts],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _oeffnen(BuildContext context) {
    final typ = str(e['typ']);
    final id = toInt(e['id']);
    if (typ == 'spiel' && id > 0) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: id)));
      return;
    }
    if (typ == 'turnier') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const TurniereScreen()));
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pdl.panel2,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Pill(str(e['kategorie']), const Color(0xFF9B87F5)),
            const SizedBox(height: 10),
            Text(str(e['titel']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.schedule, size: 18, color: Pdl.goldHi),
              const SizedBox(width: 8),
              Expanded(child: Text('${datumLang(e['beginn'])} · ${str(e['zeit'])}')),
            ]),
            if (e['ort'] != null && str(e['ort']).isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.place_outlined, size: 18, color: Pdl.goldHi),
                const SizedBox(width: 8),
                Expanded(child: Text(str(e['ort']))),
              ]),
            ],
            if (e['beschreibung'] != null && str(e['beschreibung']).isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(str(e['beschreibung']).replaceAll('**', ''), style: const TextStyle(color: Pdl.text2, height: 1.45)),
            ],
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => oeffnen(context, str(e['link'])),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Auf der Website ansehen'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.farbe);
  final String text;
  final Color farbe;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: farbe.withAlpha(40), borderRadius: BorderRadius.circular(999), border: Border.all(color: farbe.withAlpha(110))),
        child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color.lerp(farbe, Colors.white, .35))),
      );
}
