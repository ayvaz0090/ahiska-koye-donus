import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'building_zone_component.dart';

/// 3D Isometric Ahıska Stone Bakery (Taş Fırın) Component.
/// Lives on the village plaza with true Y-sorting (`priority: 488`),
/// animated wood-fired hearth glow, chimney smoke, stacked firewood,
/// golden loaves on the side rack, and live baking progress bar.
class BakeryComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VoidCallback onTapped;
  double _time = 0.0;

  BakeryComponent({
    required this.gameState,
    required this.onTapped,
  }) : super(
          position: Vector2(475, 488),
          size: Vector2(132, 128),
          anchor: Anchor.bottomCenter,
          priority: 488,
        );

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    final rect = Rect.fromLTWH(8, 12, size.x - 16, size.y - 12);
    return rect.contains(Offset(point.x, point.y));
  }

  @override
  void onTapUp(TapUpEvent event) => onTapped();

  @override
  void render(Canvas canvas) {
    final cx = size.x * 0.5;
    final baseY = size.y - 12.0;
    final baking = gameState.activeCraft != null;
    double craftPct = -1.0;
    if (baking && gameState.craftStartedAt != null && gameState.craftReadyAt != null) {
      final tot = gameState.craftReadyAt!.difference(gameState.craftStartedAt!).inMilliseconds;
      final el = DateTime.now().difference(gameState.craftStartedAt!).inMilliseconds;
      craftPct = tot > 0 ? (el / tot).clamp(0.0, 1.0) : 1.0;
    }

    // 1. Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 4, baseY + 2), width: 112, height: 42),
      Paint()..color = const Color(0x55120904),
    );

    // 2. Isometric 3D Stone Pedestal Base (Left sunlit face + Right shaded face)
    final leftFace = Path()
      ..moveTo(cx - 48, baseY - 12)
      ..lineTo(cx, baseY + 10)
      ..lineTo(cx, baseY - 26)
      ..lineTo(cx - 48, baseY - 46)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = const Color(0xFF9C846B));
    canvas.drawPath(
      leftFace,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF4A3524),
    );

    final rightFace = Path()
      ..moveTo(cx, baseY + 10)
      ..lineTo(cx + 48, baseY - 12)
      ..lineTo(cx + 48, baseY - 46)
      ..lineTo(cx, baseY - 26)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = const Color(0xFF745D49));
    canvas.drawPath(
      rightFace,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF3E2B1C),
    );

    // 3. Firewood alcove under left base + logs
    final alcove = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx - 24, baseY - 10), width: 26, height: 18),
      const Radius.circular(6),
    );
    canvas.drawRRect(alcove, Paint()..color = const Color(0xFF28160C));
    for (int i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(cx - 31 + i * 5.2, baseY - 6 - (i % 2) * 4),
        3.2,
        Paint()..color = const Color(0xFFA66A38),
      );
      canvas.drawCircle(
        Offset(cx - 31 + i * 5.2, baseY - 6 - (i % 2) * 4),
        1.5,
        Paint()..color = const Color(0xFFD9A36C),
      );
    }

    // 4. Timber top slab ledge
    final slabTop = Path()
      ..moveTo(cx, baseY - 24)
      ..lineTo(cx + 52, baseY - 46)
      ..lineTo(cx, baseY - 68)
      ..lineTo(cx - 52, baseY - 46)
      ..close();
    canvas.drawPath(slabTop, Paint()..color = const Color(0xFFC29E78));
    canvas.drawPath(
      slabTop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF5A3D26),
    );

    // 5. Rear Brick Chimney + soft rising wood-smoke
    final chimRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx + 12, baseY - 106, 17, 42),
      const Radius.circular(3),
    );
    canvas.drawRRect(chimRect, Paint()..color = const Color(0xFF8C4532));
    canvas.drawRRect(
      chimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF421D14),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx + 9, baseY - 109, 23, 6),
      Paint()..color = const Color(0xFF6B3122),
    );

    // Chimney smoke puffs (thicker & faster while baking)
    final smokeCount = baking ? 4 : 2;
    for (int i = 0; i < smokeCount; i++) {
      final p = (_time * (baking ? 0.65 : 0.42) + i / smokeCount) % 1.0;
      final sx = cx + 21 + p * 18 + sin(_time * 2.5 + i) * 4.0;
      final sy = baseY - 112 - p * 34;
      canvas.drawCircle(
        Offset(sx, sy),
        5.0 + p * 10.0,
        Paint()..color = Color.fromRGBO(245, 238, 226, (1.0 - p) * (baking ? 0.46 : 0.28)),
      );
    }

    // 6. Vaulted 3D Clay/Stone Oven Dome
    final domeRect = Rect.fromCenter(center: Offset(cx - 2, baseY - 56), width: 78, height: 68);
    canvas.drawArc(
      domeRect,
      pi,
      pi,
      true,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45),
          radius: 0.9,
          colors: [Color(0xFFD9945E), Color(0xFFA85A34), Color(0xFF6E351C)],
        ).createShader(domeRect),
    );
    canvas.drawArc(
      domeRect,
      pi,
      pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFF472010),
    );

    // 7. Brick Arch Oven Mouth & Live Flickering Wood Fire
    final mouthCenter = Offset(cx - 8, baseY - 46);
    final mouthRect = Rect.fromCenter(center: mouthCenter, width: 32, height: 28);
    canvas.drawArc(mouthRect, pi, pi, true, Paint()..color = const Color(0xFF2B1208));
    canvas.drawArc(
      mouthRect,
      pi,
      pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = const Color(0xFF8A3E25),
    );

    // Warm animated fire inside hearth
    final flick = 0.84 + sin(_time * (baking ? 13.0 : 7.0)) * 0.16;
    canvas.drawCircle(
      Offset(mouthCenter.dx, mouthCenter.dy - 4),
      (baking ? 22.0 : 14.0) * flick,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 200, 72, baking ? 0.85 : 0.55),
            const Color(0x00FF7B00),
          ],
        ).createShader(Rect.fromCircle(center: Offset(mouthCenter.dx, mouthCenter.dy - 4), radius: 24)),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(mouthCenter.dx, mouthCenter.dy - 3),
        width: (baking ? 14.0 : 10.0) * flick,
        height: (baking ? 11.0 : 7.0) * flick,
      ),
      Paint()..color = const Color(0xFFFFB830),
    );

    // 8. Golden Ahıska Bread Loaves on the right shelf + Wooden Bread Peel
    for (int i = 0; i < 2; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + 26 + i * 11, baseY - 34 + i * 4), width: 13, height: 8),
        Paint()..color = const Color(0xFFE09F42),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + 26 + i * 11, baseY - 35 + i * 4), width: 9, height: 4),
        Paint()..color = const Color(0xFFF6CA6E),
      );
    }
    // Wooden bread peel handle leaning against the oven
    canvas.drawLine(
      Offset(cx - 46, baseY - 10),
      Offset(cx - 32, baseY - 62),
      Paint()
        ..color = const Color(0xFF9C6635)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // 9. Rising fresh bread aroma steam when crafting
    if (baking) {
      for (int i = 0; i < 3; i++) {
        final sp = (_time * 0.8 + i * 0.33) % 1.0;
        final ax = cx - 8 + (i - 1) * 10 + sin(_time * 3.0 + i) * 3.5;
        final ay = baseY - 58 - sp * 32;
        canvas.drawCircle(
          Offset(ax, ay),
          3.0 + sp * 5.0,
          Paint()..color = Color.fromRGBO(255, 245, 214, (1.0 - sp) * 0.52),
        );
      }
    }

    // 10. Crisp World Badge Pill
    paintWorldPill(
      canvas,
      Offset(cx, baseY - 118),
      baking ? '🔥 ${gameState.activeCraft!.output.icon} Pişiyor' : '🍞 Taş Fırın',
      progress: craftPct,
      highlight: baking,
    );
  }
}
