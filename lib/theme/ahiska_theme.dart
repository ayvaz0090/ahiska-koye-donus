import 'dart:ui';
import 'package:flutter/material.dart';

class AhiskaColors {
  static const Color obsidian = Color(0xFF120905);
  static const Color walnutDeep = Color(0xFF1C0F08);
  static const Color walnutDark = Color(0xFF2B170D);
  static const Color walnut = Color(0xFF422515);
  static const Color walnutLight = Color(0xFF633B22);
  static const Color brassGold = Color(0xFFE8B956);
  static const Color brassBright = Color(0xFFFFDE8A);
  static const Color brassDeep = Color(0xFFB57A24);
  static const Color kilimCrimson = Color(0xFF9C2327);
  static const Color emerald = Color(0xFF2B7A4B);
  static const Color emeraldBright = Color(0xFF3CAE6B);
  static const Color parchment = Color(0xFFF7EEDD);
  static const Color parchmentSoft = Color(0xFFDDC59E);
  static const Color parchmentDark = Color(0xFFE5D4B3);
  static const Color inkDark = Color(0xFF241309);
}

class AhiskaTheme {
  static TextStyle titleStyle({
    Color color = AhiskaColors.parchment,
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w800,
    double letterSpacing = 0.4,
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
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AhiskaColors.brassGold,
        brightness: Brightness.dark,
        primary: AhiskaColors.brassGold,
        onPrimary: AhiskaColors.inkDark,
        secondary: AhiskaColors.emeraldBright,
        onSecondary: Colors.white,
        surface: AhiskaColors.walnutDark,
        onSurface: AhiskaColors.parchment,
      ),
      scaffoldBackgroundColor: AhiskaColors.obsidian,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AhiskaColors.parchment,
        displayColor: AhiskaColors.parchment,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AhiskaColors.walnutDeep,
        labelStyle: const TextStyle(
          color: AhiskaColors.brassGold,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: const TextStyle(
          color: Color(0x88DDC59E),
          fontSize: 13,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0x66E8B956), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AhiskaColors.brassBright, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AhiskaColors.emerald,
          foregroundColor: AhiskaColors.parchment,
          disabledBackgroundColor: const Color(0xFF3E342D),
          disabledForegroundColor: const Color(0x88DDC59E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0x88E8B956), width: 1.2),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AhiskaColors.brassBright,
          side: const BorderSide(color: Color(0x99E8B956), width: 1.3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AhiskaColors.walnutDark,
        contentTextStyle: const TextStyle(
          color: AhiskaColors.parchment,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AhiskaColors.brassGold, width: 1.2),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class WoodButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final bool gold;
  final bool compact;

  const WoodButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.primary = false,
    this.gold = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = gold
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF5C85E), Color(0xFFD69828)],
          )
        : primary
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

    final textColor = gold ? AhiskaColors.inkDark : AhiskaColors.parchment;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 20,
            vertical: compact ? 9 : 13,
          ),
          decoration: BoxDecoration(
            gradient: onTap == null
                ? const LinearGradient(
                    colors: [Color(0xFF4A423C), Color(0xFF352F2B)],
                  )
                : gradient,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: gold ? const Color(0xFFFFF0B8) : AhiskaColors.brassGold,
              width: 1.8,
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
                Icon(icon, color: textColor, size: compact ? 17 : 20),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: AhiskaTheme.titleStyle(
                  color: textColor,
                  fontSize: compact ? 13 : 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  shadows: gold
                      ? null
                      : const [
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

class AhiskaGlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color borderColor;
  final Color backgroundColor;

  const AhiskaGlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.borderRadius = 20,
    this.borderColor = const Color(0x99E8B956),
    this.backgroundColor = const Color(0xD2201108),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.3),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: child,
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
