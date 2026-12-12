import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DOWNLOADS')),
      body: DataView<List<Json>>(
        load: () async => objs(await Api.i.get('downloads')),
        builder: (context, liste, reload) {
          final gruppen = <String, List<Json>>{};
          for (final d in liste) {
            gruppen.putIfAbsent(str(d['kategorie'], 'Sonstiges'), () => []).add(d);
          }
          return PageList(children: [
            if (!session.angemeldet)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Weitere Dokumente für Kapitäne nach dem Login.', style: TextStyle(color: Pdl.muted)),
              ),
            if (gruppen.isEmpty) const EmptyView('Aktuell stehen keine Downloads bereit.', icon: Icons.folder_open),
            for (final e in gruppen.entries) ...[
              BlockTitle(e.key),
              ResponsiveGrid(minBreite: 340, children: [
                for (final d in e.value)
                  PdlCard(
                    margin: EdgeInsets.zero,
                    onTap: () => oeffnen(context, str(d['url'])),
                    child: Row(children: [
                      _DateiIcon(str(d['typ'])),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(str(d['titel']), style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (str(d['beschreibung']).isNotEmpty) Text(str(d['beschreibung']), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.text2, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text('${str(d['typ']).toUpperCase()} · ${groesse(toInt(d['groesse']))} · ${datum(d['datum'])}${d['intern'] == true ? ' · intern' : ''}',
                              style: const TextStyle(color: Pdl.muted, fontSize: 12)),
                        ]),
                      ),
                      const Icon(Icons.download_rounded, color: Pdl.goldHi),
                    ]),
                  ),
              ]),
            ],
          ]);
        },
      ),
    );
  }
}

class _DateiIcon extends StatelessWidget {
  const _DateiIcon(this.typ);
  final String typ;
  @override
  Widget build(BuildContext context) {
    final farbe = typ == 'pdf'
        ? Pdl.red
        : (['xlsx', 'xls', 'csv', 'ods'].contains(typ) ? const Color(0xFF2E9A66) : (['docx', 'doc', 'odt'].contains(typ) ? const Color(0xFF3D6FD1) : Pdl.panel3));
    return Container(
      width: 44,
      height: 52,
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(color: Pdl.panel3, borderRadius: const BorderRadius.only(topRight: Radius.circular(14), topLeft: Radius.circular(6), bottomLeft: Radius.circular(6), bottomRight: Radius.circular(6)), border: Border.all(color: farbe)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(color: farbe, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(5))),
        child: Text(typ.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
      ),
    );
  }
}
