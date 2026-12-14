import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';
import 'kalender.dart';

class SpielplanScreen extends StatefulWidget {
  const SpielplanScreen({super.key});
  @override
  State<SpielplanScreen> createState() => _SpielplanScreenState();
}

class _SpielplanScreenState extends State<SpielplanScreen> {
  int? _liga;
  int? _team;
  final _key = GlobalKey<DataViewState<Json>>();

  Future<Json> _laden() async {
    final ligen = await LigaCache.ligenAktiv();
    _liga ??= ligen.isNotEmpty ? toInt(ligen.first['id']) : null;
    final d = obj(await Api.i.get('spielplan', {if (_liga != null) 'liga': '$_liga', if (_team != null) 'team': '$_team'}));
    d['_ligen'] = ligen;
    return d;
  }

  void _neu() => _key.currentState?.reload();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SPIELPLAN'), actions: [
        IconButton(
          tooltip: 'Kalender',
          icon: const Icon(Icons.event_note_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KalenderScreen())),
        ),
      ]),
      body: DataView<Json>(
        key: _key,
        load: _laden,
        builder: (context, d, reload) {
          final teams = objs(d['teams']);
          final begs = objs(d['begegnungen']);
          final gruppen = <int, List<Json>>{};
          for (final b in begs) {
            gruppen.putIfAbsent(toInt(b['spieltag']), () => []).add(b);
          }
          // Beim ersten Öffnen zum nächsten offenen Spieltag springen ist auf Handys angenehm – wir markieren ihn.
          int? naechster;
          final jetzt = DateTime.now();
          for (final e in gruppen.entries) {
            if (e.value.any((b) => (parseDt(b['termin']) ?? jetzt).isAfter(jetzt.subtract(const Duration(days: 1))) && b['spiele_heim'] == null)) {
              naechster = e.key;
              break;
            }
          }
          return PageList(children: [
            LigaChips(
              ligen: objs(d['_ligen']),
              aktiv: _liga,
              onChanged: (id) {
                setState(() {
                  _liga = id;
                  _team = null;
                });
                _neu();
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              value: teams.any((t) => toInt(t['id']) == _team) ? _team : null,
              isExpanded: true,
              dropdownColor: Pdl.panel2,
              decoration: deko('Mannschaft'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Alle Mannschaften')),
                for (final t in teams) DropdownMenuItem<int?>(value: toInt(t['id']), child: Text(str(t['name']))),
              ],
              onChanged: (v) {
                setState(() => _team = v);
                _neu();
              },
            ),
            const SizedBox(height: 6),
            if (gruppen.isEmpty) ...[const SizedBox(height: 10), const EmptyView('Noch keine Begegnungen angesetzt.')],
            for (final e in gruppen.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${e.key}. SPIELTAG', style: const TextStyle(fontFamily: 'Anton', fontSize: 22, color: Pdl.goldHi)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_spieltagDatum(e.value), style: const TextStyle(color: Pdl.muted))),
                  if (e.key == naechster) const StatusBadge('nächster', color: Pdl.red),
                ]),
              ),
              ResponsiveGrid(minBreite: 340, children: [
                for (final b in e.value)
                  MatchTile(b: b, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: toInt(b['id']))))),
              ]),
            ],
          ]);
        },
      ),
    );
  }

  String _spieltagDatum(List<Json> list) {
    final ds = list.map((b) => parseDt(b['termin'])).whereType<DateTime>().toList()..sort();
    if (ds.isEmpty) return 'Termin offen';
    final a = ds.first, z = ds.last;
    if (a.year == z.year && a.month == z.month && a.day == z.day) return datumLang(a.toIso8601String());
    return '${datum(a.toIso8601String())} – ${datum(z.toIso8601String())}';
  }
}
