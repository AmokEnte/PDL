import 'package:flutter/material.dart';

/// Farben aus dem Logo: Schwarz · Metallic-Gold · Signalrot
class Pdl {
  static const bg = Color(0xFF0A0A0B);
  static const bg2 = Color(0xFF101012);
  static const panel = Color(0xFF151518);
  static const panel2 = Color(0xFF1B1B20);
  static const panel3 = Color(0xFF23232A);
  static const line = Color(0x14FFFFFF);
  static const line2 = Color(0x24FFFFFF);
  static const lineGold = Color(0x52D6A940);
  static const gold = Color(0xFFD6A940);
  static const goldHi = Color(0xFFF4D47C);
  static const goldLo = Color(0xFFA37722);
  static const red = Color(0xFFC8152F);
  static const redHi = Color(0xFFE8304A);
  static const redLo = Color(0xFF7E0B1C);
  static const text = Color(0xFFECE9E1);
  static const text2 = Color(0xFFC9C5BB);
  static const muted = Color(0xFF8F8B82);
  static const ok = Color(0xFF3FB47A);
  static const goldTint = Color(0x1FD6A940);
  static const redTint = Color(0x29C8152F);

  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFBE7A6), Color(0xFFECC35F), Color(0xFFC8962F), Color(0xFFE9C565)],
    stops: [0, .35, .65, 1],
  );
  static const goldButton = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF6D886), Color(0xFFDCAE47), Color(0xFFB98A2C)],
  );
  static const redGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFD81C38), Color(0xFFA8102A)],
  );

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        onPrimary: Color(0xFF1A1205),
        secondary: red,
        onSecondary: Colors.white,
        surface: panel,
        onSurface: text,
        error: redHi,
      ),
      scaffoldBackgroundColor: bg,
      dividerColor: line,
      splashFactory: InkRipple.splashFactory,
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'Anton', fontSize: 22, letterSpacing: .6, color: goldHi),
      ),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: panel2,
        contentTextStyle: TextStyle(color: text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Überschrift im Stil der Website (Anton, Großbuchstaben, Gold-Verlauf).
class GoldTitle extends StatelessWidget {
  const GoldTitle(this.text, {super.key, this.size = 30, this.align = TextAlign.left});
  final String text;
  final double size;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => Pdl.goldGradient.createShader(Rect.fromLTWH(0, 0, r.width, r.height)),
      child: Text(text.toUpperCase(),
          textAlign: align, style: TextStyle(fontFamily: 'Anton', fontSize: size, height: 1.1, letterSpacing: .4, color: Colors.white)),
    );
  }
}

/// Kleine Überzeile mit rotem Diamanten.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Transform.rotate(angle: .785, child: Container(width: 8, height: 8, color: Pdl.red)),
      const SizedBox(width: 9),
      Flexible(
        child: Text(text.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 2.2, color: Pdl.text2)),
      ),
    ]);
  }
}
