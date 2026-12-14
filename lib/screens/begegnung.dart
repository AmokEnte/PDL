import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'ergebnis_erfassen.dart';
import 'mannschaften.dart';
import 'verlegungen.dart';

class BegegnungScreen extends StatefulWidget {
  const BegegnungScreen({super.key, required this.id});
  final int id;
  @override
  State<BegegnungScreen> createState() => _BegegnungScreenState();
}

class _BegegnungScreenState extends State<BegegnungScreen> {
  final _key = GlobalKey<DataViewState<Json>>();
  bool _live = false;
  String? _fp;
  Timer? _timer;

  int get id => widget.id;

  @override
  void initState() {
    super.initState();
    // Live-Spiele: alle 15 Sekunden kurz nachfragen und nur bei Änderungen neu laden (spart Datenvolumen)
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _nachfragen());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _nachfragen() async {
    if (!_live || !mounted) return;
    try {
      final st = obj(await Api.i.get('begegnung/$id/stand', null, true));
      final fp = str(st['fp']);
      if (_fp != null && fp != _fp && mounted) _key.currentState?.reload();
      _fp = fp;
    } catch (_) {
      // Netz kurz weg – beim nächsten Mal erneut versuchen
    }
  }

  Future<Json> _load() async {
    final b = obj(await Api.i.get('begegnung/$id'));
    final live = b['live'] == true;
    if (live != _live && mounted) setState(() => _live = live);
    return b;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_live ? 'LIVE' : 'BEGEGNUNG'), actions: [if (_live) const Padding(padding: EdgeInsets.only(right: 14), child: Center(child: LiveBadge()))]),
      body: DataView<Json>(
        key: _key,
        load: _load,
        builder: (context, b, reload) {
          final heim = obj(b['heim']);
          final gast = obj(b['gast']);
          final partien = objs(b['partien']);
          final stats = objs(b['statistik']);
          final auf = obj(b['aufstellung']);
          final status = begegnungStatus(b);
          Widget team(Json t, String rolle) => Expanded(
                child: InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MannschaftScreen(id: toInt(t['id'])))),
                  child: Column(children: [
                    TeamBadge(name: str(t['name']), kurz: t['kurz']?.toString(), size: 58),
                    const SizedBox(height: 8),
                    Text(str(t['name']), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(rolle, style: const TextStyle(color: Pdl.muted, fontSize: 12)),
                  ]),
                ),
              );
          final bloecke = <String, List<Json>>{};
          for (final p in partien) {
            final k = p['typ'] == 'doppel' ? 'Doppel nach Block ${p['block']}' : 'Block ${p['block']}';
            bloecke.putIfAbsent(k, () => []).add(p);
          }
          return PageList(children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Pdl.line),
                gradient: const RadialGradient(center: Alignment(.9, -1), radius: 1.6, colors: [Color(0x47C8152F), Color(0x00000000)]),
              ),
              child: Column(children: [
                Eyebrow('${str(b['liga'])} · ${b['spieltag']}. Spieltag'),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  team(heim, 'Heim'),
                  ScoreChip(heim: intOrNull(b['spiele_heim']), gast: intOrNull(b['spiele_gast']), big: true, live: b['live'] == true),
                  team(gast, 'Gast'),
                ]),
                const SizedBox(height: 14),
                Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 6, children: [
                  _Info(Icons.event, terminText(b['termin'])),
                  if (str(b['ort']).isNotEmpty) _Info(Icons.place_outlined, str(b['ort'])),
                  _Info(Icons.sports_score, '${str(b['spielart'])} · ${str(b['modus'])}'),
                  if (b['legs_heim'] != null) _Info(Icons.functions, 'Legs ${b['legs_heim']}:${b['legs_gast']}'),
                  if (b['termin_original'] != null && b['status'] == 'verlegt') _Info(Icons.update, 'verlegt vom ${datum(b['termin_original'])}'),
                ]),
                if (status != null) Padding(padding: const EdgeInsets.only(top: 10), child: status),
                if (b['live'] == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Stand ${uhrzeit(b['live_aktualisiert'])} Uhr · ${partien.where((p) => p['laeuft'] != true).length}/20 Spiele beendet · aktualisiert sich automatisch',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Pdl.muted, fontSize: 12.5),
                    ),
                  ),
                if (b['bestaetigung_offen'] == true && b['spiele_heim'] != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Endstand – die Bestätigung durch die Ligaleitung steht noch aus.', textAlign: TextAlign.center, style: TextStyle(color: Pdl.muted, fontSize: 12.5)),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              GoldButton(label: 'Spielbericht (PDF)', icon: Icons.picture_as_pdf_outlined, ghost: true, onPressed: () => oeffnen(context, str(b['spielbericht_pdf']))),
              if (b['kann_ergebnis'] == true)
                GoldButton(
                  label: 'Ergebnis eintragen',
                  icon: Icons.edit_note,
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => ErgebnisErfassenScreen(id: id)));
                    reload();
                  },
                ),
              if (b['kann_verlegung'] == true)
                GoldButton(
                  label: b['verlegung_offen'] == true ? 'Verlegung beantragt' : 'Verlegung beantragen',
                  icon: Icons.event_repeat,
                  red: true,
                  onPressed: b['verlegung_offen'] == true
                      ? null
                      : () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => VerlegungBeantragenScreen(begegnungId: id)));
                          reload();
                        },
                ),
            ]),
            if (str(b['bemerkung']).isNotEmpty) ...[
              const SizedBox(height: 12),
              PdlCard(color: Pdl.goldTint, child: Text(str(b['bemerkung']))),
            ],
            if (partien.isEmpty) ...[
              const SizedBox(height: 16),
              EmptyView(b['live'] == true
                  ? 'Das Spiel läuft – die ersten Ergebnisse erscheinen hier, sobald sie eingetragen sind.'
                  : (b['spiele_heim'] != null ? 'Für diese Begegnung wurde nur das Endergebnis erfasst.' : 'Das Ergebnis dieser Begegnung steht noch aus.')),
            ] else ...[
              if (objs(auf['H']).isNotEmpty || objs(auf['G']).isNotEmpty) ...[
                const BlockTitle('Aufstellung'),
                ResponsiveGrid(minBreite: 300, children: [
                  _Aufstellung(titel: str(heim['name']), seite: 'H', spieler: objs(auf['H'])),
                  _Aufstellung(titel: str(gast['name']), seite: 'G', spieler: objs(auf['G'])),
                ]),
              ],
              for (final e in bloecke.entries) ...[
                BlockTitle(e.key),
                Container(
                  decoration: BoxDecoration(color: Pdl.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Pdl.line)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [for (final p in e.value) _PartieZeile(p: p, need: str(b['modus']) == 'Best of 5' ? 3 : 2)]),
                ),
              ],
              if (stats.isNotEmpty) ...[
                const BlockTitle('Spielerstatistik'),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Pdl.muted, letterSpacing: 1),
                    columnSpacing: 18,
                    columns: const [
                      DataColumn(label: Text('SPIELER')),
                      DataColumn(label: Text('180'), numeric: true),
                      DataColumn(label: Text('171'), numeric: true),
                      DataColumn(label: Text('140+'), numeric: true),
                      DataColumn(label: Text('HF')),
                      DataColumn(label: Text('SHORT'), numeric: true),
                    ],
                    rows: [
                      for (final s in stats)
                        DataRow(cells: [
                          DataCell(Text(str(s['name']), style: const TextStyle(fontWeight: FontWeight.w700))),
                          DataCell(Text(toInt(s['s180']) > 0 ? '${s['s180']}' : '–')),
                          DataCell(Text(toInt(s['s171']) > 0 ? '${s['s171']}' : '–')),
                          DataCell(Text(toInt(s['s140']) > 0 ? '${s['s140']}' : '–')),
                          DataCell(Text(s['hf'] == null ? '–' : '${s['hf']}')),
                          DataCell(Text(s['short'] == null ? '–' : '${s['short']}')),
                        ]),
                    ],
                  ),
                ),
              ],
            ],
          ]);
        },
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: Pdl.red),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: const TextStyle(color: Pdl.text2, fontSize: 13))),
      ]);
}

class _Aufstellung extends StatelessWidget {
  const _Aufstellung({required this.titel, required this.seite, required this.spieler});
  final String titel;
  final String seite;
  final List<Json> spieler;
  @override
  Widget build(BuildContext context) {
    return PdlCard(
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titel.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
        const SizedBox(height: 8),
        for (final s in spieler)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Container(
                width: 34,
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFF0C0C0E), borderRadius: BorderRadius.circular(7), border: Border.all(color: toInt(s['position']) <= 4 ? Pdl.lineGold : Pdl.line2)),
                child: Text(toInt(s['position']) <= 4 ? '$seite${s['position']}' : 'E${toInt(s['position']) - 4}',
                    textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Anton', color: toInt(s['position']) <= 4 ? Pdl.goldHi : Pdl.text2)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(str(s['name']))),
            ]),
          ),
      ]),
    );
  }
}

class _PartieZeile extends StatelessWidget {
  const _PartieZeile({required this.p, this.need = 2});
  final Json p;
  final int need;
  @override
  Widget build(BuildContext context) {
    final laeuft = p['laeuft'] == true;
    final lhRoh = toInt(p['legs_heim']);
    final lgRoh = toInt(p['legs_gast']);
    // Sieger erst hervorheben, wenn die Partie beendet ist
    final lh = laeuft ? 0 : lhRoh;
    final lg = laeuft ? 0 : lgRoh;
    final heim = (p['heim'] as List? ?? const []).join(' / ');
    final gast = (p['gast'] as List? ?? const []).join(' / ');
    return Container(
      color: p['typ'] == 'doppel' ? Pdl.redTint : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(children: [
        SizedBox(width: 26, child: Text('${p['nr']}', style: const TextStyle(color: Pdl.muted, fontSize: 12))),
        Expanded(
          child: Text(heim,
              textAlign: TextAlign.right,
              style: TextStyle(fontWeight: lh > lg ? FontWeight.w800 : FontWeight.w400, color: lh > lg ? Pdl.goldHi : Pdl.text)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$lhRoh : $lgRoh', style: TextStyle(fontFamily: 'Anton', fontSize: 16, color: laeuft ? Colors.white : null)),
            if (laeuft) const Padding(padding: EdgeInsets.only(top: 2), child: LiveBadge(text: 'läuft')),
          ]),
        ),
        Expanded(
          child: Text(gast, style: TextStyle(fontWeight: lg > lh ? FontWeight.w800 : FontWeight.w400, color: lg > lh ? Pdl.goldHi : Pdl.text)),
        ),
      ]),
    );
  }
}
