import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';
import 'news.dart';
import 'statistik.dart';
import 'tabelle.dart';
import 'turniere.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({super.key, required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: DataView<Json>(
          load: () async => obj(await Api.i.get('start')),
          builder: (context, d, reload) {
            final saison = obj(d['saison']);
            final naechste = objs(d['naechste']);
            final letzte = objs(d['letzte']);
            final live = objs(d['live']);
            final news = objs(d['news']);
            final tab = d['tabelle'] == null ? null : obj(d['tabelle']);
            final zahlen = obj(d['zahlen']);
            final top = obj(d['top']);
            final turniere = objs(d['turniere']);
            final tablet = istTablet(context);
            void begegnung(Json b) => Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: toInt(b['id']))));

            final spiele = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader(title: 'Nächste Spiele', eyebrow: 'Termine', action: 'Spielplan', onAction: () => onTab(2)),
              if (naechste.isEmpty) const EmptyView('Aktuell sind keine Begegnungen angesetzt.'),
              for (final b in naechste.take(4)) MatchTile(b: b, zeigeLiga: true, onTap: () => begegnung(b)),
            ]);
            final ergebnisse = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionHeader(title: 'Letzte Ergebnisse', eyebrow: 'Ergebnisse'),
              if (letzte.isEmpty) const EmptyView('Noch keine Ergebnisse in dieser Saison.'),
              for (final b in letzte.take(4)) MatchTile(b: b, zeigeLiga: true, onTap: () => begegnung(b)),
            ]);
            final tabelle = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader(title: tab == null ? 'Tabelle' : str(obj(tab['liga'])['name']), eyebrow: 'Tabelle', action: 'Komplett', onAction: () => onTab(1)),
              if (tab == null) const EmptyView('Noch keine Liga angelegt.') else TabelleKompakt(zeilen: objs(tab['zeilen'])),
            ]);

            return PageList(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              _Hero(saison: str(saison['name']), text: str(d['hero_text']), zahlen: zahlen),
              if (live.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Row(children: [LiveBadge(), SizedBox(width: 10), Text('JETZT GESPIELT', style: TextStyle(fontFamily: 'Anton', fontSize: 18, color: Pdl.goldHi, letterSpacing: .5))]),
                const SizedBox(height: 8),
                ResponsiveGrid(minBreite: 340, children: [for (final b in live) MatchTile(b: b, zeigeLiga: true, onTap: () => begegnung(b))]),
              ],
              if (tablet)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(children: [tabelle, ergebnisse])),
                  const SizedBox(width: 20),
                  Expanded(child: spiele),
                ])
              else ...[spiele, tabelle, ergebnisse],
              SectionHeader(
                  title: 'Aktuelles',
                  eyebrow: 'News',
                  action: 'Alle',
                  onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewsListScreen()))),
              if (news.isEmpty) const EmptyView('Noch keine Neuigkeiten.'),
              ResponsiveGrid(minBreite: 330, children: [for (final n in news) NewsCard(n: n)]),
              if (objs(top['s180']).isNotEmpty || objs(top['siege']).isNotEmpty) ...[
                SectionHeader(title: 'Top-Spieler', eyebrow: 'Statistiken', action: 'Alle', onAction: () => onTab(3)),
                ResponsiveGrid(minBreite: 260, children: [
                  LeaderCard(titel: 'Meiste Einzelsiege', liste: objs(top['siege']), feld: 'einzel_s', format: (v) => '$v'),
                  LeaderCard(titel: 'Meiste 180er', liste: objs(top['s180']), feld: 's180', format: (v) => '$v'),
                  LeaderCard(titel: 'Höchstes Finish', liste: objs(top['hf']), feld: 'hf', format: (v) => '$v'),
                ]),
              ],
              if (turniere.isNotEmpty) ...[
                SectionHeader(
                    title: 'Turniere',
                    eyebrow: 'Demnächst',
                    action: 'Alle',
                    onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TurniereScreen()))),
                for (final t in turniere)
                  PdlCard(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TurniereScreen())),
                    child: Row(children: [
                      DatumKachel(datum: parseDt(t['datum'])),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(str(t['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text([if (str(t['beginn']).isNotEmpty) '${t['beginn']} Uhr', str(t['ort'])].where((e) => e.isNotEmpty).join(' · '),
                              style: const TextStyle(color: Pdl.muted)),
                        ]),
                      ),
                    ]),
                  ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.saison, required this.text, required this.zahlen});
  final String saison;
  final String text;
  final Json zahlen;

  @override
  Widget build(BuildContext context) {
    final tablet = istTablet(context);
    final texte = Column(crossAxisAlignment: tablet ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
      if (saison.isNotEmpty)
        ClipPath(
          clipper: _RibbonClipper(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
            decoration: const BoxDecoration(gradient: Pdl.goldButton),
            child: Text('SAISON $saison', style: const TextStyle(color: Color(0xFF1A1205), fontWeight: FontWeight.w900, letterSpacing: 2.4, fontSize: 11.5)),
          ),
        ),
      const SizedBox(height: 12),
      GoldTitle('Pfalz Dart Liga', size: tablet ? 54 : 40, align: tablet ? TextAlign.left : TextAlign.center),
      Text('E.V. · SCHIFFERSTADT', style: TextStyle(fontFamily: 'Anton', fontSize: tablet ? 20 : 16, letterSpacing: 3, color: Pdl.text2)),
      if (text.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(text, textAlign: tablet ? TextAlign.left : TextAlign.center, style: const TextStyle(color: Pdl.text2, fontSize: 15.5, height: 1.45)),
      ],
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: _Fakt(wert: '${zahlen['teams'] ?? '–'}', label: 'Mannschaften')),
        Expanded(child: _Fakt(wert: '${zahlen['spieler'] ?? '–'}', label: 'Spieler')),
        Expanded(child: _Fakt(wert: '${zahlen['locations'] ?? '–'}', label: 'Spielorte')),
        const Expanded(child: _Fakt(wert: '30 km', label: 'Umkreis')),
      ]),
    ]);
    final logo = SizedBox(width: tablet ? 300 : 230, height: tablet ? 300 : 230, child: const DartWurfLogo());
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const RadialGradient(center: Alignment(.6, -.4), radius: 1.2, colors: [Color(0x40D6A940), Color(0x00000000)]),
        border: Border.all(color: Pdl.line),
      ),
      child: tablet ? Row(children: [Expanded(child: texte), const SizedBox(width: 24), logo]) : Column(children: [logo, const SizedBox(height: 10), texte]),
    );
  }
}

class _RibbonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width - 10, s.height / 2)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..lineTo(10, s.height / 2)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _Fakt extends StatelessWidget {
  const _Fakt({required this.wert, required this.label});
  final String wert;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(wert, style: const TextStyle(fontFamily: 'Anton', fontSize: 22, color: Pdl.goldHi)),
      Text(label, style: const TextStyle(fontSize: 11.5, color: Pdl.muted)),
    ]);
  }
}

/// Logo mit Animation: Beim Antippen holt der Löwe aus und wirft den Pfeil – Spitze voran – auf den Betrachter.
class DartWurfLogo extends StatefulWidget {
  const DartWurfLogo({super.key});
  @override
  State<DartWurfLogo> createState() => _DartWurfLogoState();
}

class _DartWurfLogoState extends State<DartWurfLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!_c.isAnimating) _c.forward(from: 0);
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // Ausholen (0–0,2) · Wurf (0,2–0,32) · Zurückfedern
          double rot = 0, scale = 1;
          if (t > 0 && t < .2) {
            final k = Curves.easeOut.transform(_seg(t, 0, .2));
            rot = -.09 * k;
            scale = 1 - .04 * k;
          } else if (t >= .2 && t < .32) {
            final k = Curves.easeIn.transform(_seg(t, .2, .32));
            rot = -.09 + .14 * k;
            scale = .96 + .085 * k;
          } else if (t >= .32 && t < 1) {
            final k = Curves.easeOut.transform(_seg(t, .32, 1));
            rot = .05 * (1 - k);
            scale = 1.045 - .045 * k;
          }
          // Pfeilflug: aus der Pranke (72 % / 25 %) zur Mitte, immer größer
          final f = Curves.easeIn.transform(_seg(t, .28, .9));
          final sichtbar = t > .28 && t < 1;
          final opacity = t > .9 ? (1 - _seg(t, .9, 1)) : 1.0;
          final pos = Alignment(_lerp(.44, -.1, f), _lerp(-.5, .15, f));
          final groesse = _lerp(.06, .95, f * f);
          final blitz = t > .26 && t < .46 ? math.sin(_seg(t, .26, .46) * math.pi) : 0.0;
          return LayoutBuilder(builder: (context, c) {
            final s = c.maxWidth;
            return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Container(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Pdl.gold.withAlpha(70), blurRadius: 60, spreadRadius: -10)]),
              ),
              Transform.rotate(
                angle: rot,
                child: Transform.scale(scale: scale, child: ClipOval(child: Image.asset('assets/img/logo.jpg', width: s, height: s, fit: BoxFit.cover))),
              ),
              if (blitz > 0)
                Align(
                  alignment: const Alignment(.44, -.5),
                  child: Container(
                    width: s * .3,
                    height: s * .3,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Color.fromARGB((230 * blitz).round(), 255, 240, 190), const Color(0x00C8152F)]),
                    ),
                  ),
                ),
              if (sichtbar)
                Align(
                  alignment: pos,
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0).toDouble(),
                    child: Transform.rotate(
                      angle: f * 1.2,
                      child: SizedBox(width: s * groesse, height: s * groesse, child: CustomPaint(painter: _DartFrontal())),
                    ),
                  ),
                ),
            ]);
          });
        },
      ),
    );
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// Pfeil frontal (Spitze zum Betrachter): Flights hinten, Barrel, silberne Spitze vorne.
class _DartFrontal extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final flight = Paint()..color = const Color(0xFF8F6418);
    final kante = Paint()
      ..color = const Color(0xFF4A320A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .03;
    for (var i = 0; i < 4; i++) {
      final a = math.pi / 4 + i * math.pi / 2;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - .14) * r * .95, c.dy + math.sin(a - .14) * r * .95)
        ..lineTo(c.dx + math.cos(a + .14) * r * .95, c.dy + math.sin(a + .14) * r * .95)
        ..close();
      canvas.drawPath(p, flight);
      canvas.drawPath(p, kante);
    }
    final barrel = Paint()
      ..shader = const RadialGradient(center: Alignment(-.3, -.35), colors: [Color(0xFFFFF1BF), Color(0xFFD6A940), Color(0xFF5A3D0C)])
          .createShader(Rect.fromCircle(center: c, radius: r * .58));
    canvas.drawCircle(c, r * .56, barrel);
    final ring = Paint()
      ..color = const Color(0xFF6E4C10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .035;
    canvas.drawCircle(c, r * .46, ring);
    canvas.drawCircle(c, r * .36, ring);
    final spitze = Paint()
      ..shader = const RadialGradient(center: Alignment(-.3, -.35), colors: [Colors.white, Color(0xFFC9CED4), Color(0xFF4B5056)])
          .createShader(Rect.fromCircle(center: c, radius: r * .3));
    canvas.drawCircle(c, r * .28, spitze);
    canvas.drawCircle(c, r * .06, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Kalenderblatt (Monat / Tag / Jahr)
class DatumKachel extends StatelessWidget {
  const DatumKachel({super.key, required this.datum});
  final DateTime? datum;
  @override
  Widget build(BuildContext context) {
    final d = datum;
    return Container(
      width: 62,
      decoration: BoxDecoration(color: const Color(0xFF0C0C0E), borderRadius: BorderRadius.circular(12), border: Border.all(color: Pdl.lineGold)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 3),
          decoration: const BoxDecoration(gradient: Pdl.redGradient),
          child: Text(d == null ? '–' : monatKurz(d).toUpperCase(),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
        ),
        Text(d == null ? '?' : '${d.day}', style: const TextStyle(fontFamily: 'Anton', fontSize: 26)),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(d == null ? '' : '${d.year}', style: const TextStyle(fontSize: 11, color: Pdl.muted)),
        ),
      ]),
    );
  }
}
