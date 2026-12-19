import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// „Scoring am Board“ (ab App 1.1.0): Link für die Schreiber und für die Anzeige am Board – öffnen, kopieren, erneuern.
Future<void> scoringLinkZeigen(BuildContext context, int begegnungId) async {
  Json d;
  try {
    d = obj(await Api.i.get('scoring/$begegnungId'));
  } on ApiException catch (e) {
    if (context.mounted) meldung(context, e.message, fehler: true);
    return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    backgroundColor: Pdl.panel,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      Widget zeile(String titel, String? url, String info) => PdlCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titel, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(info, style: const TextStyle(color: Pdl.text2, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                GoldButton(label: 'Öffnen', icon: Icons.open_in_new, onPressed: url == null ? null : () => oeffnen(c, url)),
                GoldButton(label: 'Link kopieren', icon: Icons.copy, ghost: true, onPressed: url == null ? null : () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (c.mounted) meldung(c, 'Link kopiert.');
                }),
              ]),
            ]),
          );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('SCORING AM BOARD', style: TextStyle(fontFamily: 'Anton', fontSize: 20, color: Pdl.goldHi)),
            Text(str(d['titel']), style: const TextStyle(color: Pdl.muted)),
            const SizedBox(height: 10),
            Text(str(d['hinweis']), style: const TextStyle(color: Pdl.text2)),
            const SizedBox(height: 12),
            if (d['url'] != null) ...[
              zeile('Für die Schreiber', str(d['url']), 'Spiel antippen, Punkte eintragen – 501 mit Rest, Bust und Checkout-Vorschlag. Average, 180er und High Finishes gehen in die Statistik.'),
              zeile('Anzeige für einen Bildschirm am Board', str(d['anzeige']), 'Großer Live-Stand zum Mitschauen, nur lesen.'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.refresh, color: Pdl.goldHi),
                  label: const Text('Neuen Link erzeugen (alter wird ungültig)', style: TextStyle(color: Pdl.goldHi)),
                  onPressed: () async {
                    try {
                      final n = obj(await Api.i.post('scoring/$begegnungId', {'aktion': 'erneuern'}));
                      setState(() => d = n);
                      if (c.mounted) meldung(c, 'Neuer Link erzeugt.');
                    } on ApiException catch (e) {
                      if (c.mounted) meldung(c, e.message, fehler: true);
                    }
                  },
                ),
              ),
            ],
          ]),
        ),
      );
    }),
  );
}
