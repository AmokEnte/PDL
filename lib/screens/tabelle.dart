import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'mannschaften.dart';

class TabelleScreen extends StatefulWidget {
  const TabelleScreen({super.key});
  @override
  State<TabelleScreen> createState() => _TabelleScreenState();
}

class _TabelleScreenState extends State<TabelleScreen> {
  int? _liga;
  final _key = GlobalKey<DataViewState<Json>>();

  Future<Json> _laden() async {
    final ligen = await LigaCache.ligenAktiv();
    _liga ??= ligen.isNotEmpty ? toInt(ligen.first['id']) : null;
    final d = obj(await Api.i.get('tabelle', {if (_liga != null) 'liga': '$_liga'}));
    d['_ligen'] = ligen;
    return d;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TABELLE')),
      body: DataView<Json>(
        key: _key,
        load: _laden,
        builder: (context, d, reload) {
          final liga = d['liga'] == null ? null : obj(d['liga']);
          final zeilen = objs(d['zeilen']);
          final punkte = obj(d['punkte']);
          final aufAb = d['auf_ab'] == null ? null : obj(d['auf_ab']);
          return PageList(children: [
            LigaChips(
              ligen: objs(d['_ligen']),
              aktiv: _liga,
              onChanged: (id) {
                setState(() => _liga = id);
                _key.currentState?.reload();
              },
            ),
            if (liga != null) ...[
              const SizedBox(height: 12),
              GoldTitle(str(liga['name']), size: 28),
              Text('${str(liga['disziplin'])} · ${str(liga['spielart'])} · ${str(liga['modus'])}', style: const TextStyle(color: Pdl.muted)),
              const SizedBox(height: 14),
              if (zeilen.isEmpty) const EmptyView('Noch keine Mannschaften in dieser Liga.') else TabelleVoll(zeilen: zeilen),
              if (aufAb != null) ...[const SizedBox(height: 12), AufAbLegende(aufAb: aufAb)],
              const SizedBox(height: 12),
              Text(
                'Sp = Begegnungen · S/U/N = Sieg/Unentschieden/Niederlage · Legs = gewonnen:verloren · Diff = Leg-Differenz · '
                'Pkt: Sieg ${punkte['sieg'] ?? 2}, Unentschieden ${punkte['unentschieden'] ?? 1}, Niederlage ${punkte['niederlage'] ?? 0}',
                style: const TextStyle(fontSize: 12, color: Pdl.muted),
              ),
            ] else
              const EmptyView('Für die aktuelle Saison wurden noch keine Ligen angelegt.'),
          ]);
        },
      ),
    );
  }
}

/// Farben für Auf-/Abstiegszonen.
Color? zonenFarbe(String? zone) => switch (zone) {
      'auf' || 'rel_auf' => Pdl.ok,
      'ab' => Pdl.redHi,
      'rel_ab' => Pdl.redHi,
      _ => null,
    };
const zonenText = {'auf': 'Aufstieg', 'rel_auf': 'Relegation (Aufstieg)', 'rel_ab': 'Relegation (Abstieg)', 'ab': 'Abstieg'};

class AufAbLegende extends StatelessWidget {
  const AufAbLegende({super.key, required this.aufAb});
  final Json aufAb;
  @override
  Widget build(BuildContext context) {
    final zonen = <String>[
      if (toInt(aufAb['aufsteiger']) > 0) 'auf',
      if (toInt(aufAb['relegation_auf']) > 0) 'rel_auf',
      if (toInt(aufAb['relegation_ab']) > 0) 'rel_ab',
      if (toInt(aufAb['absteiger']) > 0) 'ab',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 14, runSpacing: 6, children: [
        for (final z in zonen)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: zonenFarbe(z)!.withAlpha(z.startsWith('rel') ? 50 : 150), borderRadius: BorderRadius.circular(3), border: Border.all(color: zonenFarbe(z)!)),
            ),
            const SizedBox(width: 6),
            Text(zonenText[z]!, style: const TextStyle(fontSize: 12.5, color: Pdl.text2)),
          ]),
      ]),
      const SizedBox(height: 6),
      Text(str(aufAb['text']), style: const TextStyle(fontSize: 12, color: Pdl.muted)),
      if (str(aufAb['hinweis']).isNotEmpty) Text(str(aufAb['hinweis']), style: const TextStyle(fontSize: 12, color: Pdl.muted)),
    ]);
  }
}

class _Pos extends StatelessWidget {
  const _Pos(this.platz, [this.zone]);
  final int platz;
  final String? zone;
  @override
  Widget build(BuildContext context) {
    final zf = zonenFarbe(zone);
    if (zf != null) {
      final rel = zone == 'rel_auf' || zone == 'rel_ab';
      return Tooltip(
        message: zonenText[zone] ?? '',
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: zf.withAlpha(rel ? 30 : 70), borderRadius: BorderRadius.circular(8), border: Border.all(color: zf.withAlpha(rel ? 150 : 200))),
          child: Text('$platz', style: TextStyle(fontFamily: 'Anton', fontSize: 15, color: Color.lerp(zf, Colors.white, .45))),
        ),
      );
    }
    final erster = platz == 1;
    final podest = platz <= 3;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: erster ? Pdl.goldButton : null,
        color: erster ? null : (podest ? Pdl.goldTint : Pdl.panel3),
        borderRadius: BorderRadius.circular(8),
        border: podest && !erster ? Border.all(color: Pdl.lineGold) : null,
      ),
      child: Text('$platz', style: TextStyle(fontFamily: 'Anton', fontSize: 15, color: erster ? const Color(0xFF1A1205) : (podest ? Pdl.goldHi : Pdl.text2))),
    );
  }
}

/// Vollständige Tabelle – auf Handys automatisch mit weniger Spalten.
class TabelleVoll extends StatelessWidget {
  const TabelleVoll({super.key, required this.zeilen, this.kompakt = false});
  final List<Json> zeilen;
  final bool kompakt;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final breit = !kompakt && c.maxWidth >= 620;
      const kopf = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: Pdl.muted);
      Widget zahlZelle(String t, {double w = 34, TextStyle? style}) => SizedBox(width: w, child: Text(t, textAlign: TextAlign.center, style: style));
      return Container(
        decoration: BoxDecoration(color: Pdl.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Pdl.line)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
            color: const Color(0xFF111114),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(children: [
              const SizedBox(width: 30, child: Text('PL.', textAlign: TextAlign.center, style: kopf)),
              const SizedBox(width: 10),
              const Expanded(child: Text('MANNSCHAFT', style: kopf)),
              zahlZelle('SP', style: kopf),
              if (breit) ...[zahlZelle('S', style: kopf), zahlZelle('U', style: kopf), zahlZelle('N', style: kopf), zahlZelle('SPIELE', w: 58, style: kopf), zahlZelle('LEGS', w: 62, style: kopf)],
              zahlZelle('DIFF', w: 42, style: kopf),
              zahlZelle('PKT', w: 40, style: kopf),
              if (breit) zahlZelle('FORM', w: 112, style: kopf),
            ]),
          ),
          for (final z in zeilen)
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MannschaftScreen(id: toInt(z['id'])))),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  border: const Border(top: BorderSide(color: Pdl.line)),
                  color: toInt(z['id']) == session.meinTeamId ? const Color(0xFF1E1A10) : null,
                ),
                child: Opacity(
                  opacity: z['zurueckgezogen'] == true ? .45 : 1,
                  child: Row(children: [
                    _Pos(toInt(z['platz']), z['zone']?.toString()),
                    const SizedBox(width: 10),
                    TeamBadge(name: str(z['name']), kurz: z['kurz']?.toString(), size: 30),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(str(z['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (toInt(z['abzug']) > 0) Text('${z['abzug']} Pkt. Abzug', style: const TextStyle(fontSize: 11, color: Pdl.muted)),
                      ]),
                    ),
                    zahlZelle('${z['sp']}'),
                    if (breit) ...[
                      zahlZelle('${z['s']}'),
                      zahlZelle('${z['u']}'),
                      zahlZelle('${z['n']}'),
                      zahlZelle('${z['spiele_plus']}:${z['spiele_minus']}', w: 58),
                      zahlZelle('${z['legs_plus']}:${z['legs_minus']}', w: 62),
                    ],
                    zahlZelle(signed(toInt(z['legs_diff'])),
                        w: 42,
                        style: TextStyle(color: toInt(z['legs_diff']) > 0 ? const Color(0xFF7FE0AE) : (toInt(z['legs_diff']) < 0 ? const Color(0xFFFF8B9B) : Pdl.text))),
                    zahlZelle('${z['punkte']}', w: 40, style: const TextStyle(fontFamily: 'Anton', fontSize: 18, color: Pdl.goldHi)),
                    if (breit)
                      SizedBox(
                        width: 112,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          for (final f in (z['form'] as List? ?? const [])) _FormPunkt(f.toString()),
                        ]),
                      ),
                  ]),
                ),
              ),
            ),
        ]),
      );
    });
  }
}

class TabelleKompakt extends StatelessWidget {
  const TabelleKompakt({super.key, required this.zeilen});
  final List<Json> zeilen;
  @override
  Widget build(BuildContext context) => zeilen.isEmpty ? const EmptyView('Noch keine Mannschaften.') : TabelleVoll(zeilen: zeilen, kompakt: true);
}

class _FormPunkt extends StatelessWidget {
  const _FormPunkt(this.f);
  final String f;
  @override
  Widget build(BuildContext context) {
    final c = f == 'S' ? Pdl.ok : (f == 'N' ? Pdl.red : Pdl.gold);
    return Container(
      width: 18,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.withAlpha(60), borderRadius: BorderRadius.circular(5)),
      child: Text(f, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color.lerp(c, Colors.white, .4))),
    );
  }
}
