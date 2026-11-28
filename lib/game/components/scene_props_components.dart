import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';

/// Base master map + village plaza upgrade overlay.
/// Handles taps on open village ground so the character walks smoothly to the tapped world spot!
class VillageMapComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final void Function(Vector2 worldPos) onGroundTapped;

  VillageMapComponent({
    required this.gameState,
    required this.assets,
    required this.onGroundTapped,
  }) : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 0);

  @override
  void onTapUp(TapUpEvent event) {
    final p = event.localPosition;
    if (p.x >= 90 && p.x <= 1350 && p.y >= 130 && p.y <= 745) {
      onGroundTapped(p);
    }
  }

  @override
  void render(Canvas canvas) {
    final mapKey = switch (gameState.region) {
      ExileRegion.kazakistan => 'map_kazakistan',
      ExileRegion.ozbekistan => 'map_ozbekistan',
      ExileRegion.kirgizistan => 'map_kirgizistan',
    };
    final im = assets.get(mapKey);
    if (im == null) {
      assets.load(mapKey);
      return;
    }
    paintImageRect(canvas, im, const Rect.fromLTWH(0, 0, 1440, 810));

    // Plaza architectural evolution paired with Village Houses level
    if (gameState.region == ExileRegion.kazakistan) {
      final hLv = gameState.buildingLevel(BuildingType.houses);
      if (hLv >= 5) {
        paintImageRect(canvas, assets.get('patch_kaz_plaza_lv5'), const Rect.fromLTWH(448, 290, 544, 306));
      } else if (hLv >= 3) {
        paintImageRect(canvas, assets.get('patch_kaz_plaza_lv3'), const Rect.fromLTWH(448, 290, 544, 306));
      }
    }
  }
}

/// Self-contained 10-frame volumetric village campfire component.
class CampfireComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final VoidCallback onTapped;
  double _time = 0.0;

  CampfireComponent({
    required this.gameState,
    required this.assets,
    required this.onTapped,
  }) : super(
          position: Vector2(723, 401),
          size: Vector2(80, 86),
          anchor: Anchor.bottomCenter,
          priority: 401,
        );

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void onTapUp(TapUpEvent event) => onTapped();

  @override
  void render(Canvas canvas) {
    if (!gameState.campfireLit) return;
    final flick = 0.85 + sin(_time * 11.0) * 0.15;
    final glowCenter = Offset(size.x * 0.5, size.y - 12);
    canvas.drawCircle(
      glowCenter,
      48 * flick,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x55FF9B26), Color(0x00FF7B00)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: 48 * flick)),
    );
    final idx = (_time * 10.0).floor() % 10;
    final im = assets.get('fire10_$idx') ?? assets.get('fire10_0');
    if (im != null) {
      const fw = 66.0;
      final fh = fw * (im.height / im.width);
      paintImageRect(
        canvas,
        im,
        Rect.fromLTWH((size.x - fw) * 0.5, size.y - fh, fw, fh),
        blend: BlendMode.screen,
      );
    }
  }
}

/// Self-contained 10-stage 1944 Pickup Truck component on the flat hangar driveway.
/// Displays live welding sparks and a world-space progress bar during active repair.
class TruckComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final void Function(Vector2 walkTarget) onTapped;
  double _time = 0.0;

  TruckComponent({
    required this.gameState,
    required this.assets,
    required this.onTapped,
  }) : super(
          position: Vector2(674, 650),
          size: Vector2(140, 96),
          anchor: Anchor.bottomCenter,
          priority: 650,
        );

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void onTapUp(TapUpEvent event) => onTapped(Vector2(600, 660));

  @override
  void render(Canvas canvas) {
    final stage = gameState.completedTruckStages.clamp(0, 9);
    final im = assets.get('truck10_$stage') ?? assets.get('truck10_0');
    if (im == null) return;
    const tw = 122.0;
    final th = tw * (im.height / im.width);
    final topY = size.y - th;

    final repairing = gameState.truckRepairStart != null && gameState.truckRepairEnd != null;
    double repairPct = -1.0;
    if (repairing) {
      final tot = gameState.truckRepairEnd!.difference(gameState.truckRepairStart!).inMilliseconds;
      final el = DateTime.now().difference(gameState.truckRepairStart!).inMilliseconds;
      repairPct = tot > 0 ? (el / tot).clamp(0.0, 1.0) : 1.0;
    }

    // Golden victory aura when 100% restored
    if (gameState.isTruckRestored) {
      final pulse = 0.78 + sin(_time * 3.0) * 0.22;
      final c = Offset(size.x * 0.5, size.y - th * 0.42);
      canvas.drawCircle(
        c,
        58 * pulse,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x44FFE07D), Color(0x00FFE07D)],
          ).createShader(Rect.fromCircle(center: c, radius: 58 * pulse)),
      );
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.x * 0.5, size.y - th * 0.18), width: tw * 0.68, height: th * 0.22),
      Paint()..color = const Color(0x38120A04),
    );
    paintImageRect(canvas, im, Rect.fromLTWH((size.x - tw) * 0.5, topY, tw, th));

    // Live welding & wrench sparks during active truck stage restoration
    if (repairing) {
      final sparkOrigin = Offset(size.x * 0.54, topY + th * 0.46);
      for (int i = 0; i < 6; i++) {
        final phase = (_time * 4.2 + i * 0.31) % 1.0;
        final ang = -pi * 0.85 + (i / 5.0) * pi * 0.7 + sin(_time * 7 + i) * 0.2;
        final dist = phase * 26.0;
        final sx = sparkOrigin.dx + cos(ang) * dist;
        final sy = sparkOrigin.dy + sin(ang) * dist + phase * phase * 10.0;
        canvas.drawCircle(
          Offset(sx, sy),
          2.6 * (1.0 - phase),
          Paint()..color = Color.fromRGBO(255, 222, 110, (1.0 - phase) * 0.95),
        );
      }
    }

    paintWorldPill(
      canvas,
      Offset(size.x * 0.5, topY - 12),
      repairing ? '🔧 Onarılıyor...' : '🛻 %${gameState.truckPercent}',
      progress: repairPct,
      highlight: gameState.isTruckRestored || repairing,
    );
  }
}

/// Self-contained Bridge Fishing Dock + natural-scale swimming 3D trout + water ripples.
class FishingRiverComponent extends PositionComponent with TapCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final void Function(Vector2 walkTarget) onTapped;
  double _time = 0.0;

  FishingRiverComponent({
    required this.gameState,
    required this.assets,
    required this.onTapped,
  }) : super(position: Vector2(150, 585), size: Vector2(230, 161), priority: 25);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void onTapUp(TapUpEvent event) => onTapped(Vector2(305, 680));

  @override
  void render(Canvas canvas) {
    if (gameState.region == ExileRegion.kazakistan) {
      paintImageRect(canvas, assets.get('patch_kaz_fishing_dock'), Rect.fromLTWH(0, 0, size.x, size.y));
    }

    // Gentle animated river water ripples
    for (int r = 0; r < 3; r++) {
      final rp = (_time * 0.45 + r * 0.33) % 1.0;
      final center = Offset(72.0 + r * 44.0, 92.0 + (r % 2) * 26.0);
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 12.0 + rp * 34.0, height: 4.0 + rp * 11.0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = Color.fromRGBO(210, 240, 255, (1.0 - rp) * 0.38),
      );
    }

    final fishIm = assets.get('fish_3d');
    if (fishIm != null) {
      // Natural small trout swimming strictly in the left bridge/fishing river channel
      const pts = [
        Offset(-120, -195),
        Offset(50, -165),
        Offset(195, -115),
        Offset(265, -35),
        Offset(210, 45),
        Offset(95, 125),
        Offset(-5, 205),
      ];
      for (int fi = 0; fi < 3; fi++) {
        final prog = (_time * (0.042 + fi * 0.007) + fi * 0.33) % 1.0;
        if (prog > 0.50 && prog < 0.66) continue;
        final seg = prog * (pts.length - 1);
        final i = seg.floor().clamp(0, pts.length - 2);
        final lt = seg - i;
        final a = pts[i], b = pts[i + 1];
        final px = a.dx + (b.dx - a.dx) * lt;
        final py = a.dy + (b.dy - a.dy) * lt;
        final ang = atan2(b.dy - a.dy, b.dx - a.dx) + sin(_time * 7 + fi * 2) * 0.12;
        final fw = 14.0 + (fi % 2) * 3.0;
        final fh = fw * (fishIm.height / fishIm.width);
        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(ang);
        paintImageRect(canvas, fishIm, Rect.fromLTWH(-fw * 0.5, -fh * 0.5, fw, fh), alpha: sin(prog * pi) * 0.70);
        canvas.restore();
      }
    }
    paintWorldPill(canvas, const Offset(115, 42), '🎣 Balık');
  }
}

/// Self-contained rising floating reward text component spawned on harvest/craft/quest rewards.
class FloatingRewardComponent extends PositionComponent {
  final String text;
  double _elapsed = 0.0;
  static const double _duration = 1.55;

  FloatingRewardComponent({
    required this.text,
    required Vector2 startPos,
  }) : super(position: startPos, priority: 2000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= dt * 36.0;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final t = (_elapsed / _duration).clamp(0.0, 1.0);
    final alpha = t < 0.68 ? 1.0 : (1.0 - (t - 0.68) / 0.32).clamp(0.0, 1.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Color.fromRGBO(255, 240, 175, alpha),
          fontSize: 16.0,
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(
              color: Color.fromRGBO(20, 10, 4, alpha * 0.9),
              offset: const Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
  }
}
