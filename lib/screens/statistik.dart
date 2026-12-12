import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';

class StatistikScreen extends StatefulWidget {
  const StatistikScreen({super.key});
  @override
  State<StatistikScreen> createState() => _StatistikScreenState();
}

class _StatistikScreenState extends State<StatistikScreen> {
  int _liga = 0; // 0 = alle Ligen
  String _sort = 'avg';
  bool _absteigend = true;
  String _suche = '';
  final _key = GlobalKey<DataViewState<Json>>();

  static const _spalten = [
    ('avg', 'Avg'),
    ('s180', '180'),
    ('s171', '171'),
    ('s140', '140+'),
    ('hf', 'HF'),
    ('hf_anzahl', 'HF-Anz.'),
    ('einzel_s', 'Siege'),
    ('short', 'Short'),
  ];

  List<Json> _top(List<Json> l, String feld, {int n = 5, int minBeg = 0}) {
    final f = l.where((s) => (dbl(s[feld]) ?? 0) > 0 && toInt(s['begegnungen']) >= minBeg).toList()
      ..sort((a, b) => (dbl(b[feld]) ?? 0).compareTo(dbl(a[feld]) ?? 0));
    return f.take(n).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('STATISTIKEN')),
      body: DataView<Json>(
        key: _key,
        load: () async => obj(await Api.i.get('statistiken', {if (_liga > 0) 'liga': '$_liga'})),
        builder: (context, d, reload) {
          final alle = objs(d['spieler']);
          final ligen = objs(d['ligen']);
          final maxBeg = alle.fold<int>(0, (m, s) => toInt(s['begegnungen']) > m ? toInt(s['begegnungen']) : m);
          final minBeg = (maxBeg / 3).floor().clamp(1, 99).toInt();
          var liste = alle.where((s) => _suche.isEmpty || '${s['name']} ${s['team']}'.toLowerCase().contains(_suche.toLowerCase())).toList();
          liste.sort((a, b) {
            final short = _sort == 'short';
            final va = dbl(a[_sort]) ?? (short ? 999 : -1);
            final vb = dbl(b[_sort]) ?? (short ? 999 : -1);
            final r = short ? va.compareTo(vb) : vb.compareTo(va);
            return _absteigend ? r : -r;
          });
          return PageList(children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final l in [<String, dynamic>{'id': 0, 'name': 'Alle Ligen'}, ...ligen])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(str(l['name'])),
                      selected: toInt(l['id']) == _liga,
                      showCheckmark: false,
                      selectedColor: Pdl.gold,
                      backgroundColor: Pdl.panel,
                      side: const BorderSide(color: Pdl.line2),
                      labelStyle: TextStyle(color: toInt(l['id']) == _liga ? const Color(0xFF1A1205) : Pdl.text2, fontWeight: FontWeight.w700),
                      onSelected: (_) {
                        setState(() => _liga = toInt(l['id']));
                        _key.currentState?.reload();
                      },
                    ),
                  ),
              ]),
            ),
            if (alle.isEmpty) ...[const SizedBox(height: 16), const EmptyView('Sobald Ergebnisse mit Statistik vorliegen, erscheinen sie hier.')] else ...[
              const SizedBox(height: 14),
              ResponsiveGrid(minBreite: 260, children: [
                LeaderCard(titel: 'Bester Average', liste: _top(alle, 'avg', minBeg: minBeg), feld: 'avg', format: (v) => zahl(v)),
                LeaderCard(titel: 'Meiste 180er', liste: _top(alle, 's180'), feld: 's180', format: (v) => '$v'),
                LeaderCard(titel: 'Höchstes Finish', liste: _top(alle, 'hf'), feld: 'hf', format: (v) => '$v'),
                LeaderCard(titel: 'Meiste 171er', liste: _top(alle, 's171'), feld: 's171', format: (v) => '$v'),
                LeaderCard(titel: 'Meiste High Finishes', liste: _top(alle, 'hf_anzahl'), feld: 'hf_anzahl', format: (v) => '$v'),
                LeaderCard(titel: 'Meiste Einzelsiege', liste: _top(alle, 'einzel_s'), feld: 'einzel_s', format: (v) => '$v'),
              ]),
              const BlockTitle('Alle Spieler'),
              TextField(
                decoration: deko('Spieler oder Team suchen', suffix: const Icon(Icons.search, color: Pdl.muted)),
                onChanged: (v) => setState(() => _suche = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  const Text('Sortieren: ', style: TextStyle(color: Pdl.muted)),
                  for (final sp in _spalten)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(sp.$2 + (_sort == sp.$1 ? (_absteigend ? ' ↓' : ' ↑') : '')),
                        selected: _sort == sp.$1,
                        showCheckmark: false,
                        selectedColor: Pdl.goldTint,
                        backgroundColor: Pdl.panel,
                        side: BorderSide(color: _sort == sp.$1 ? Pdl.gold : Pdl.line2),
                        labelStyle: TextStyle(color: _sort == sp.$1 ? Pdl.goldHi : Pdl.text2, fontWeight: FontWeight.w700),
                        onSelected: (_) => setState(() {
                          if (_sort == sp.$1) {
                            _absteigend = !_absteigend;
                          } else {
                            _sort = sp.$1;
                            _absteigend = true;
                          }
                        }),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < liste.length; i++) _SpielerZeile(rang: i + 1, s: liste[i], hervor: _sort),
            ],
          ]);
        },
      ),
    );
  }
}

class _SpielerZeile extends StatelessWidget {
  const _SpielerZeile({required this.rang, required this.s, required this.hervor});
  final int rang;
  final Json s;
  final String hervor;
  @override
  Widget build(BuildContext context) {
    Widget wert(String label, String feld, String v) => Padding(
          padding: const EdgeInsets.only(right: 14, top: 4),
          child: RichText(
            text: TextSpan(style: const TextStyle(fontSize: 12.5, color: Pdl.muted), children: [
              TextSpan(text: '$label '),
              TextSpan(text: v, style: TextStyle(color: feld == hervor ? Pdl.goldHi : Pdl.text, fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    return PdlCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      margin: const EdgeInsets.only(bottom: 8),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SpielerScreen(id: toInt(s['id'])))),
      child: Row(children: [
        SizedBox(width: 30, child: Text('$rang.', style: const TextStyle(color: Pdl.muted, fontWeight: FontWeight.w700))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(s['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text(str(s['team']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
            Wrap(children: [
              wert('Avg', 'avg', zahl(s['avg'])),
              wert('180', 's180', '${s['s180']}'),
              wert('171', 's171', '${s['s171']}'),
              wert('140+', 's140', '${s['s140']}'),
              wert('HF', 'hf', toInt(s['hf']) > 0 ? '${s['hf']}' : '–'),
              wert('Einzel', 'einzel_s', '${s['einzel_s']}:${s['einzel_n']}'),
              if (s['short'] != null) wert('Short', 'short', '${s['short']}'),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_right, color: Pdl.muted),
      ]),
    );
  }
}

class LeaderCard extends StatelessWidget {
  const LeaderCard({super.key, required this.titel, required this.liste, required this.feld, required this.format});
  final String titel;
  final List<Json> liste;
  final String feld;
  final String Function(dynamic) format;
  @override
  Widget build(BuildContext context) {
    if (liste.isEmpty) {
      return PdlCard(margin: EdgeInsets.zero, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_kicker(titel), const SizedBox(height: 8), const Text('–', style: TextStyle(color: Pdl.muted))]));
    }
    final top = liste.first;
    return PdlCard(
      margin: EdgeInsets.zero,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SpielerScreen(id: toInt(top['id'])))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _kicker(titel),
        const SizedBox(height: 4),
        GoldTitle(format(top[feld]), size: 40),
        Text(str(top['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(str(top['team']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
        if (liste.length > 1) ...[
          const Divider(height: 18),
          for (var i = 1; i < liste.length && i < 5; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(color: Pdl.muted, fontSize: 13))),
                Expanded(child: Text(str(liste[i]['name']), overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.text2, fontSize: 13))),
                Text(format(liste[i][feld]), style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
        ],
      ]),
    );
  }

  Widget _kicker(String t) => Text(t.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Pdl.gold));
}

class SpielerScreen extends StatelessWidget {
  const SpielerScreen({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SPIELERPROFIL')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('spieler/$id/statistik')),
        builder: (context, d, reload) {
          final g = d['gesamt'] == null ? null : obj(d['gesamt']);
          final verlauf = objs(d['verlauf']);
          return PageList(children: [
            Eyebrow(str(d['team'], 'Spieler')),
            const SizedBox(height: 6),
            GoldTitle(str(d['name']), size: 34),
            if (str(d['funktion']) != 'Spieler') Text(str(d['funktion']), style: const TextStyle(color: Pdl.text2)),
            const SizedBox(height: 14),
            if (g == null)
              const EmptyView('Für diesen Spieler liegen noch keine Statistiken vor.')
            else
              ResponsiveGrid(minBreite: 150, abstand: 10, children: [
                KpiTile(label: 'Average', value: zahl(g['avg'])),
                KpiTile(label: '180er', value: '${g['s180']}'),
                KpiTile(label: 'High Finish', value: toInt(g['hf']) > 0 ? '${g['hf']}' : '–'),
                KpiTile(label: 'Einzel', value: '${g['einzel_s']}:${g['einzel_n']}', sub: g['quote'] != null ? '${g['quote']} % Siegquote' : null),
                KpiTile(label: '171er', value: '${g['s171']}'),
                KpiTile(label: '140+', value: '${g['s140']}'),
                KpiTile(label: 'HF (101+)', value: '${g['hf_anzahl']}'),
                KpiTile(label: 'Short Leg', value: g['short'] != null ? '${g['short']}' : '–', sub: g['short'] != null ? 'Darts' : null),
              ]),
            const BlockTitle('Spiel für Spiel'),
            if (verlauf.isEmpty) const EmptyView('Noch keine Einsätze mit Statistik.'),
            for (final v in verlauf)
              PdlCard(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: toInt(v['begegnung_id'])))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${datum(v['termin'])} · ${str(v['liga'])}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                  Text(str(v['begegnung']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    'Avg ${zahl(v['avg'])} · 180: ${v['s180']} · 171: ${v['s171']} · 140+: ${v['s140']}'
                    '${v['hf'] != null ? ' · HF ${v['hf']}' : ''}${v['short'] != null ? ' · Short ${v['short']}' : ''}',
                    style: const TextStyle(color: Pdl.text2, fontSize: 13),
                  ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
