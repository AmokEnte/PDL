import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'news.dart';

class VereinScreen extends StatelessWidget {
  const VereinScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('VEREIN & VORSTAND')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('verein')),
        builder: (context, d, reload) {
          final alle = objs(d['mitglieder']);
          final aktiv = alle.where((m) => m['ehemalig'] != true).toList();
          final ehemalig = alle.where((m) => m['ehemalig'] == true).toList();
          return PageList(children: [
            const Eyebrow('Wer wir sind'),
            const SizedBox(height: 6),
            const GoldTitle('Vorstellung', size: 30),
            const SizedBox(height: 10),
            FormatText(str(d['intro'])),
            if (str(d['sitz']).isNotEmpty)
              PdlCard(
                child: Row(children: [
                  const TeamBadge(name: '◆', kurz: '◆', size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('UNSER SITZ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Pdl.gold)),
                      Text(str(d['sitz']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ]),
                  ),
                ]),
              ),
            const SectionHeader(title: 'Die Liga', eyebrow: 'Darts im Umkreis von 30 km'),
            ResponsiveGrid(minBreite: 220, abstand: 10, children: const [
              KpiTile(label: 'Umkreis', value: '30 KM', sub: 'rund um Schifferstadt'),
              KpiTile(label: 'Disziplinen', value: 'E-DART & STEEL', sub: 'beide werden gespielt'),
              KpiTile(label: 'Mannschaften', value: '4 + 4', sub: '4 Spieler plus 4 Auswechselspieler'),
              KpiTile(label: 'Modus', value: 'LEAGUE', sub: 'Jeder gegen jeden und 4 Doppel'),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Stufe(klein: 'Einstieg', gross: 'C-Liga', rot: false)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.arrow_forward, color: Pdl.redHi)),
              Expanded(child: _Stufe(klein: 'Spitze', gross: 'Bezirksliga', rot: true)),
            ]),
            const SectionHeader(title: 'Vorstand', eyebrow: 'Die Menschen hinter der Liga'),
            if (aktiv.isEmpty) const EmptyView('Die Vorstellung des Vorstands folgt in Kürze.'),
            ResponsiveGrid(minBreite: 170, abstand: 10, children: [for (final m in aktiv) _Mitglied(m: m)]),
            if (ehemalig.isNotEmpty) ...[
              const BlockTitle('Ehemalige Vorstandsmitglieder'),
              ResponsiveGrid(minBreite: 170, abstand: 10, children: [for (final m in ehemalig) _Mitglied(m: m, klein: true)]),
            ],
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Pdl.redLo, Color(0xFFB3132C)]), border: Border.all(color: Pdl.redHi)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('MACH MIT!', style: TextStyle(fontFamily: 'Anton', fontSize: 28)),
                const SizedBox(height: 6),
                Text(str(d['mitmachen']), style: const TextStyle(color: Color(0xFFFFDFE4))),
                const SizedBox(height: 14),
                GoldButton(label: 'Kontakt aufnehmen', icon: Icons.mail_outline, onPressed: () => oeffnen(context, '$apiBase/kontakt.php')),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _Stufe extends StatelessWidget {
  const _Stufe({required this.klein, required this.gross, required this.rot});
  final String klein;
  final String gross;
  final bool rot;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: rot ? Pdl.redTint : Pdl.goldTint, border: Border.all(color: rot ? Pdl.redHi : Pdl.lineGold)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(klein.toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Pdl.muted)),
        Text(gross.toUpperCase(), style: const TextStyle(fontFamily: 'Anton', fontSize: 20)),
      ]),
    );
  }
}

class _Mitglied extends StatelessWidget {
  const _Mitglied({required this.m, this.klein = false});
  final Json m;
  final bool klein;
  @override
  Widget build(BuildContext context) {
    final foto = m['foto']?.toString();
    final d = klein ? 64.0 : 96.0;
    return PdlCard(
      margin: EdgeInsets.zero,
      child: Column(children: [
        Container(
          width: d,
          height: d,
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Pdl.goldButton),
          child: ClipOval(
            child: foto != null && foto.isNotEmpty
                ? Image.network(foto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _Kuerzel(str(m['kuerzel'])))
                : _Kuerzel(str(m['kuerzel'])),
          ),
        ),
        const SizedBox(height: 10),
        Text(str(m['name']), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 2),
        Text(str(m['funktion']).toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Pdl.gold)),
        if (!klein && str(m['beschreibung']).isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(str(m['beschreibung']), textAlign: TextAlign.center, style: const TextStyle(color: Pdl.text2, fontSize: 13)),
        ],
        if (!klein && str(m['email']).isNotEmpty)
          TextButton(onPressed: () => oeffnen(context, 'mailto:${m['email']}'), child: Text(str(m['email']), style: const TextStyle(color: Pdl.goldHi, fontSize: 12.5))),
        if (!klein && str(m['telefon']).isNotEmpty)
          TextButton(
              onPressed: () => oeffnen(context, 'tel:${str(m['telefon']).replaceAll(RegExp(r'[^\d+]'), '')}'),
              child: Text(str(m['telefon']), style: const TextStyle(color: Pdl.goldHi, fontSize: 12.5))),
      ]),
    );
  }
}

class _Kuerzel extends StatelessWidget {
  const _Kuerzel(this.k);
  final String k;
  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF16161A),
        alignment: Alignment.center,
        child: Text(k, style: const TextStyle(fontFamily: 'Anton', fontSize: 26, color: Pdl.goldHi)),
      );
}
