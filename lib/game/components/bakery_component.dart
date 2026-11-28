import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';

/// 3D Pixar-Style Isometric Ahıska Stone Bakery (Taş Fırın) Component.
/// Renders the native `bakery_3d.webp` sprite with grounded isometric contact shadow,
/// animated wood-fired hearth glow, drifting chimney smoke, and live baking progress bar.
class BakeryComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final VoidCallback onTapped;
  double _time = 0.0;

  BakeryComponent({
    required this.gameState,
    required this.assets,
    required this.onTapped,
  }) : super(
          position: Vector2(475, 488),
          size: Vector2(126, 148),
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
    final lv = gameState.buildingLevel(BuildingType.bakery);
    final activeC = gameState.constructions.where((c) => c.building == BuildingType.bakery).firstOrNull;
    final spriteKey = lv >= 5
        ? 'bakery_lv5'
        : (lv >= 3 ? 'bakery_3d' : 'bakery_lv1');
    final im = assets.get(spriteKey) ?? assets.get('bakery_3d');
    if (im == null) {
      assets.load(spriteKey);
      return;
    }

    final cx = size.x * 0.5;
    final baseY = size.y - 8.0;
    final baking = gameState.activeCraft != null;
    double barPct = -1.0;
    if (activeC != null) {
      barPct = activeC.progress(DateTime.now());
    } else if (baking && gameState.craftStartedAt != null && gameState.craftReadyAt != null) {
      final tot = gameState.craftReadyAt!.difference(gameState.craftStartedAt!).inMilliseconds;
      final el = DateTime.now().difference(gameState.craftStartedAt!).inMilliseconds;
      barPct = tot > 0 ? (el / tot).clamp(0.0, 1.0) : 1.0;
    }

    final bw = lv >= 5 ? 124.0 : (lv >= 3 ? 114.0 : 102.0);
    final bh = bw * (im.height / im.width);
    final topY = baseY - bh;

    // 1. Soft isometric ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 2, baseY - 6), width: bw * 0.88, height: 34),
      Paint()..color = const Color(0x4A120904),
    );

    // 2. Native Pixar-3D Stone Bakery Sprite (Sv.1-2 -> Sv.3-4 -> Sv.5)
    paintImageRect(canvas, im, Rect.fromLTWH(cx - bw * 0.5, topY, bw, bh));

    // 3. Warm animated firelight pulse on the oven mouth (brighter while baking)
    final flick = 0.85 + sin(_time * (baking ? 13.0 : 6.5)) * 0.15;
    final mouthCenter = Offset(cx + (lv >= 3 ? 12 : -8), topY + bh * 0.52);
    canvas.drawCircle(
      mouthCenter,
      (baking ? 28.0 : 16.0) * flick,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 198, 68, baking ? 0.52 : 0.24),
            const Color(0x00FF7B00),
          ],
        ).createShader(Rect.fromCircle(center: mouthCenter, radius: 30)),
    );

    // 4. Soft chimney smoke drifting from the oven/chimney top
    final smokeCount = baking ? 4 : 2;
    for (int i = 0; i < smokeCount; i++) {
      final p = (_time * (baking ? 0.65 : 0.40) + i / smokeCount) % 1.0;
      final sx = cx + (lv >= 3 ? 16 : 4) + p * 18 + sin(_time * 2.4 + i) * 3.5;
      final sy = topY + 6 - p * 32;
      canvas.drawCircle(
        Offset(sx, sy),
        4.5 + p * 9.5,
        Paint()..color = Color.fromRGBO(245, 238, 226, (1.0 - p) * (baking ? 0.44 : 0.24)),
      );
    }

    // 5. Rising fresh bread aroma steam when crafting
    if (baking) {
      for (int i = 0; i < 3; i++) {
        final sp = (_time * 0.8 + i * 0.33) % 1.0;
        final ax = cx + 12 + (i - 1) * 9 + sin(_time * 3.0 + i) * 3.0;
        final ay = topY + bh * 0.46 - sp * 28;
        canvas.drawCircle(
          Offset(ax, ay),
          2.6 + sp * 4.5,
          Paint()..color = Color.fromRGBO(255, 245, 214, (1.0 - sp) * 0.48),
        );
      }
    }

    // 6. Crisp World Badge Pill (Sv.1–5, Construction, or Live Baking)
    final label = activeC != null
        ? '🏗️ Sv.${activeC.targetLevel}'
        : (baking
            ? '🔥 ${gameState.activeCraft!.output.icon} Sv.$lv'
            : '🍞 Fırın Sv.$lv');
    paintWorldPill(
      canvas,
      Offset(cx, topY - 10),
      label,
      progress: barPct,
      highlight: baking || activeC != null,
    );
  }
}
