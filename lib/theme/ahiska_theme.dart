import 'package:flutter/material.dart';

class AhiskaColors {
  static const Color walnutDark = Color(0xFF2E1A0F);
  static const Color walnut = Color(0xFF4A2B18);
  static const Color walnutLight = Color(0xFF6B4226);
  static const Color brassGold = Color(0xFFE5B454);
  static const Color brassDeep = Color(0xFFB57A24);
  static const Color kilimCrimson = Color(0xFF8F1D21);
  static const Color emerald = Color(0xFF2B7A4B);
  static const Color emeraldBright = Color(0xFF39A063);
  static const Color parchment = Color(0xFFF6ECDA);
  static const Color parchmentDark = Color(0xFFE5D4B3);
  static const Color inkDark = Color(0xFF26160C);
}

class AhiskaTheme {
  static TextStyle titleStyle({
    Color color = AhiskaColors.inkDark,
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w700,
    double letterSpacing = 0.5,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: 'Georgia',
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      shadows: shadows,
    );
  }

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AhiskaColors.emerald,
        brightness: Brightness.light,
        primary: AhiskaColors.emerald,
        secondary: AhiskaColors.brassGold,
        surface: AhiskaColors.parchment,
      ),
      scaffoldBackgroundColor: AhiskaColors.walnutDark,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AhiskaColors.inkDark,
        displayColor: AhiskaColors.inkDark,
      ),
    );
  }
}

class WoodButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final bool compact;

  const WoodButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.primary = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = primary
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AhiskaColors.emeraldBright, AhiskaColors.emerald],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AhiskaColors.walnutLight, AhiskaColors.walnut],
          );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 22,
            vertical: compact ? 10 : 14,
          ),
          decoration: BoxDecoration(
            gradient: onTap == null
                ? LinearGradient(
                    colors: [Colors.grey.shade600, Colors.grey.shade700],
                  )
                : gradient,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AhiskaColors.brassGold,
              width: 2.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: AhiskaColors.parchment, size: compact ? 18 : 22),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: AhiskaTheme.titleStyle(
                  color: AhiskaColors.parchment,
                  fontSize: compact ? 13 : 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  shadows: const [
                    Shadow(color: Colors.black54, offset: Offset(0, 1.5), blurRadius: 2),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ParchmentCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ParchmentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AhiskaColors.parchment,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AhiskaColors.brassDeep, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}
