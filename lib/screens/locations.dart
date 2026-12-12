import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'mannschaften.dart';

class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LOCATIONS')),
      body: DataView<List<Json>>(
        load: () async => objs(await Api.i.get('locations')),
        builder: (context, locs, reload) => PageList(children: [
          if (locs.isEmpty) const EmptyView('Noch keine Spielorte eingetragen.'),
          ResponsiveGrid(minBreite: 330, children: [for (final l in locs) _LocationKarte(l: l)]),
        ]),
      ),
    );
  }
}

class _LocationKarte extends StatelessWidget {
  const _LocationKarte({required this.l});
  final Json l;
  @override
  Widget build(BuildContext context) {
    final teams = objs(l['teams']);
    Widget zeile(IconData i, String t, {VoidCallback? onTap}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(i, size: 17, color: Pdl.gold),
              const SizedBox(width: 10),
              Expanded(child: Text(t, style: TextStyle(color: onTap != null ? Pdl.goldHi : Pdl.text2))),
            ]),
          ),
        );
    return PdlCard(
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(str(l['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        Text('${str(l['strasse'])}\n${str(l['plz'])} ${str(l['ort'])}'.trim(), style: const TextStyle(color: Pdl.text2)),
        const SizedBox(height: 8),
        if (str(l['ansprechpartner']).isNotEmpty) zeile(Icons.person_outline, str(l['ansprechpartner'])),
        if (str(l['telefon']).isNotEmpty)
          zeile(Icons.phone_outlined, str(l['telefon']), onTap: () => oeffnen(context, 'tel:${str(l['telefon']).replaceAll(RegExp(r'[^\d+]'), '')}')),
        if (str(l['email']).isNotEmpty) zeile(Icons.mail_outline, str(l['email']), onTap: () => oeffnen(context, 'mailto:${l['email']}')),
        if (str(l['oeffnungszeiten']).isNotEmpty) zeile(Icons.schedule, str(l['oeffnungszeiten'])),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (toInt(l['boards_steel']) > 0) StatusBadge('${l['boards_steel']} × Steeldart'),
          if (toInt(l['boards_edart']) > 0) StatusBadge('${l['boards_edart']} × E-Dart', color: Pdl.red),
        ]),
        if (teams.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in teams)
              ActionChip(
                label: Text(str(t['name'])),
                backgroundColor: Pdl.panel3,
                side: const BorderSide(color: Pdl.line2),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MannschaftScreen(id: toInt(t['id'])))),
              ),
          ]),
        ],
        if (str(l['bemerkung']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(str(l['bemerkung']), style: const TextStyle(color: Pdl.muted, fontSize: 13))),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GoldButton(label: 'Route / Karte', icon: Icons.map_outlined, ghost: true, onPressed: () => oeffnen(context, str(l['karte']))),
          if (l['website'] != null) GoldButton(label: 'Website', icon: Icons.open_in_new, ghost: true, onPressed: () => oeffnen(context, str(l['website']))),
        ]),
      ]),
    );
  }
}
