import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';

/// Pokal im K.O.-System (ab App 1.1.0): Runden, Spiele, Freilose und Pokalsieger.
class PokalScreen extends StatefulWidget {
  const PokalScreen({super.key});
  @override
  State<PokalScreen> createState() => _PokalScreenState();
}

class _PokalScreenState extends State<PokalScreen> {
  int? saison;
  final _key = GlobalKey<DataViewState<Json>>();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('POKAL')),
        body: DataView<Json>(
          key: _key,
          load: () async => obj(await Api.i.get('pokal', saison != null ? {'saison': '$saison'} : null)),
          builder: (context, d, reload) {
            final p = d['pokal'] == null ? null : obj(d['pokal']);
            if (p == null) return const PageList(children: [EmptyView('Zurzeit gibt es keinen Pokal.', icon: Icons.emoji_events_outlined)]);
            final saisons = objs(d['saisons']);
            final runden = objs(p['runden']);
            return PageList(children: [
              if (saisons.length > 1)
                DropdownButtonFormField<int>(
                  value: toInt(p['saison_id']),
                  decoration: deko('Saison'),
                  dropdownColor: Pdl.panel2,
                  items: [for (final s in saisons) DropdownMenuItem(value: toInt(s['id']), child: Text(str(s['name'])))],
                  onChanged: (v) => setState(() {
                    saison = v;
                    _key.currentState?.reload();
                  }),
                ),
              const SizedBox(height: 8),
              Text(str(p['name']), style: const TextStyle(fontFamily: 'Anton', fontSize: 24, color: Pdl.goldHi)),
              Text('${toInt(p['teilnehmer'])} Mannschaften · ${str(p['heimrecht'])}', style: const TextStyle(color: Pdl.muted)),
              if (str(p['sieger']).isNotEmpty)
                PdlCard(
                  color: const Color(0xFF1E1A10),
                  margin: const EdgeInsets.only(top: 12),
                  child: Row(children: [
                    const Icon(Icons.emoji_events, color: Pdl.goldHi, size: 32),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Pokalsieger: ${p['sieger']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  ]),
                ),
              if (runden.isEmpty) const EmptyView('Die Auslosung der 1. Runde folgt.', icon: Icons.shuffle),
              for (final r in runden.reversed) ...[
                BlockTitle('${str(r['name'])}${str(r['termin']).isNotEmpty ? ' · ${datum(r['termin'])}' : ''}'),
                for (final s in objs(r['spiele']))
                  PdlCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: toInt(s['id'])))),
                    child: Column(children: [
                      Row(children: [
                        Expanded(child: Text(s['termin'] != null ? terminText(s['termin']) : 'Termin offen', style: const TextStyle(color: Pdl.muted, fontSize: 12))),
                        if (s['live'] == true) const LiveBadge(),
                      ]),
                      const SizedBox(height: 6),
                      for (final seite in ['heim', 'gast'])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [
                            Expanded(
                              child: Text('${str(s[seite])}${seite == 'heim' ? '  (H)' : ''}',
                                  style: TextStyle(fontWeight: toInt(s['sieger_id']) == toInt(s['${seite}_id']) ? FontWeight.w800 : FontWeight.w500, color: toInt(s['sieger_id']) == toInt(s['${seite}_id']) ? Pdl.goldHi : Pdl.text)),
                            ),
                            Text(s[seite == 'heim' ? 'sh' : 'sg'] == null ? '' : zahl(s[seite == 'heim' ? 'sh' : 'sg'], 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                          ]),
                        ),
                    ]),
                  ),
                for (final f in objs(r['freilose']))
                  PdlCard(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Text('Freilos: ${str(f['name'])}', style: const TextStyle(color: Pdl.text2))),
              ],
              const SizedBox(height: 8),
              Center(child: TextButton(onPressed: () => oeffnen(context, str(p['web'])), child: const Text('Pokalbaum auf der Website', style: TextStyle(color: Pdl.goldHi)))),
            ]);
          },
        ),
      );
}
