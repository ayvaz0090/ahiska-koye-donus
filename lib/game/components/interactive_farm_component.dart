import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';

enum FarmToolMode { seed, sickle }

class _FarmBed {
  final int index;
  final List<Offset> polygon; // 4 exact corners of the Pixar-3D wooden soil bed (in 512x288 coords)
  final Offset center;
  ResourceType? crop;
  DateTime? plantedAt;
  DateTime? readyAt;

  _FarmBed({
    required this.index,
    required this.polygon,
    required this.center,
  });

  bool get isEmpty => crop == null;

  double progress(DateTime now) {
    if (crop == null || plantedAt == null || readyAt == null) return 0.0;
    final tot = readyAt!.difference(plantedAt!).inMilliseconds;
    if (tot <= 0) return 1.0;
    return (now.difference(plantedAt!).inMilliseconds / tot).clamp(0.0, 1.0);
  }

  bool isReady(DateTime now) => crop != null && progress(now) >= 1.0;

  /// Exact point-in-polygon hit test matching the wooden soil bed.
  bool contains(Offset p) {
    bool inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final xi = polygon[i].dx, yi = polygon[i].dy;
      final xj = polygon[j].dx, yj = polygon[j].dy;
      final intersect = ((yi > p.dy) != (yj > p.dy)) &&
          (p.dx < (xj - xi) * (p.dy - yi) / ((yj - yi) == 0 ? 0.0001 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  /// Clip path expanded slightly upward so tall golden wheat stalks peek naturally over the wooden frame.
  Path buildClipPath({double topLift = 24.0}) {
    final path = Path();
    for (int i = 0; i < polygon.length; i++) {
      final p = polygon[i];
      final lift = (i == 0) ? topLift : (i == 1 || i == polygon.length - 1 ? topLift * 0.45 : -2.0);
      final x = p.dx;
      final y = p.dy - lift;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }
}

class _FlyingCropParticle {
  double x;
  double y;
  double vx;
  double vy;
  double age;
  double lifetime;
  Color color;
  double size;

  _FlyingCropParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.age,
    required this.lifetime,
    required this.color,
    required this.size,
  });
}

/// 100% Native Pixar-3D Interactive Farm Component.
/// Aligns pixel-for-pixel with the 4 wooden-framed soil beds inside `patch_kaz_farm_empty.webp`
/// (`position: (0, 175), size: (512, 288)`), clipping the real Pixar-3D stage sprites
/// (`s2_sprouts`, `s4_ripening`, `golden`) per bed — ZERO flat brown boxes!
/// Supports Hay Day-style swipe-to-harvest with a curved steel Sickle (Orak) and swipe-to-plant Seed Pouch!
class InteractiveFarmComponent extends PositionComponent with TapCallbacks, DragCallbacks {
  final GameState gameState;
  final VillageAssetCache assets;
  final VoidCallback onFarmTapped;
  final void Function(Vector2 worldPos) onPlotHarvested;

  FarmToolMode activeTool = FarmToolMode.seed;
  bool _isDragging = false;
  Offset? _dragPos;
  final List<Offset> _slashTrail = [];
  final List<_FlyingCropParticle> _particles = [];
  final List<_FarmBed> _beds = [];
  final Random _rng = Random(1944);
  double _time = 0.0;

  bool get isDraggingTool => _isDragging;

  int get readyPlotCount {
    final now = DateTime.now();
    return _beds.where((b) => b.isReady(now)).length;
  }

  InteractiveFarmComponent({
    required this.gameState,
    required this.assets,
    required this.onFarmTapped,
    required this.onPlotHarvested,
  }) : super(
          position: Vector2(0, 175),
          size: Vector2(512, 288),
          priority: 28,
        ) {
    _initBeds();
  }

  void _initBeds() {
    // Exact pixel coordinates of the 4 Pixar-3D wooden-framed soil beds in 512x288 patch_kaz_farm_empty.webp
    final defs = <List<Offset>>[
      // Bed 0: Top-Center wooden bed
      const [Offset(206, 56), Offset(300, 92), Offset(209, 132), Offset(115, 92)],
      // Bed 1: Left wooden bed
      const [Offset(100, 100), Offset(194, 138), Offset(113, 171), Offset(22, 131)],
      // Bed 2: Right wooden bed
      const [Offset(329, 100), Offset(441, 142), Offset(376, 172), Offset(266, 129)],
      // Bed 3: Bottom-Center L-shaped wooden bed (exact 6-point contour!)
      const [
        Offset(251, 133),
        Offset(366, 178),
        Offset(310, 207),
        Offset(255, 181),
        Offset(213, 204),
        Offset(156, 176),
      ],
    ];

    final now = DateTime.now();
    for (int i = 0; i < defs.length; i++) {
      final poly = defs[i];
      double sx = 0, sy = 0;
      for (final p in poly) {
        sx += p.dx;
        sy += p.dy;
      }
      final bed = _FarmBed(index: i, polygon: poly, center: Offset(sx / poly.length, sy / poly.length));
      // Pre-seed 2 beds ready to harvest on start so player can immediately swipe the Sickle!
      if (i == 0 || i == 1) {
        bed.crop = ResourceType.wheat;
        bed.plantedAt = now.subtract(const Duration(seconds: 20));
        bed.readyAt = now.subtract(const Duration(seconds: 1));
      }
      _beds.add(bed);
    }
  }

  _FarmBed? _hitBed(Offset local) {
    for (final bed in _beds) {
      if (bed.contains(local)) return bed;
    }
    return null;
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    final local = Offset(point.x, point.y);
    if (_hitBed(local) != null) return true;
    // Also allow tapping the floating farm badge pill directly
    return Rect.fromCenter(center: const Offset(245, 76), width: 140, height: 42).contains(local);
  }

  @override
  void onTapUp(TapUpEvent event) {
    final local = Offset(event.localPosition.x, event.localPosition.y);
    final bed = _hitBed(local);
    if (bed != null) {
      final now = DateTime.now();
      if (bed.isReady(now)) {
        _harvestBed(bed, now);
      } else if (bed.isEmpty && activeTool == FarmToolMode.seed) {
        _plantBed(bed, now);
      }
    }
    onFarmTapped();
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    final local = Offset(event.localPosition.x, event.localPosition.y);
    final bed = _hitBed(local);
    if (bed != null) {
      final now = DateTime.now();
      if (bed.isReady(now)) {
        activeTool = FarmToolMode.sickle;
      } else if (bed.isEmpty) {
        activeTool = FarmToolMode.seed;
      }
    }
    _isDragging = true;
    _dragPos = local;
    _slashTrail
      ..clear()
      ..add(local);
    _applyDragToolAt(local);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    if (!_isDragging) return;
    final local = Offset(event.localEndPosition.x, event.localEndPosition.y);
    _dragPos = local;
    _slashTrail.add(local);
    if (_slashTrail.length > 14) {
      _slashTrail.removeAt(0);
    }
    _applyDragToolAt(local);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _isDragging = false;
    _dragPos = null;
    _slashTrail.clear();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _isDragging = false;
    _dragPos = null;
    _slashTrail.clear();
  }

  void _applyDragToolAt(Offset local) {
    final bed = _hitBed(local);
    if (bed == null) return;
    final now = DateTime.now();
    if (activeTool == FarmToolMode.sickle && bed.isReady(now)) {
      _harvestBed(bed, now);
    } else if (activeTool == FarmToolMode.seed && bed.isEmpty) {
      _plantBed(bed, now);
    }
  }

  void _plantBed(_FarmBed bed, DateTime now) {
    final crop = gameState.selectedSeed;
    if (!gameState.plantSinglePlot(crop, nowOverride: now)) return;
    final def = kCropDefs.firstWhere((c) => c.resource == crop, orElse: () => kCropDefs.first);
    final lv = gameState.buildingLevel(BuildingType.farm);
    final speedFactor = max(0.55, 1.0 - (lv - 1) * 0.10);
    final dur = Duration(milliseconds: (def.growDuration.inMilliseconds * speedFactor).round());
    bed.crop = crop;
    bed.plantedAt = now;
    bed.readyAt = now.add(dur);

    // Falling golden seeds into the plowed Pixar soil bed
    for (int i = 0; i < 8; i++) {
      _particles.add(_FlyingCropParticle(
        x: bed.center.dx + (_rng.nextDouble() - 0.5) * 64.0,
        y: bed.center.dy - 18.0 - _rng.nextDouble() * 14.0,
        vx: (_rng.nextDouble() - 0.5) * 20.0,
        vy: 30.0 + _rng.nextDouble() * 26.0,
        age: 0.0,
        lifetime: 0.45,
        color: const Color(0xFFFFDE7A),
        size: 3.0,
      ));
    }
  }

  void _harvestBed(_FarmBed bed, DateTime now) {
    final crop = bed.crop ?? ResourceType.wheat;
    final worldX = position.x + bed.center.dx;
    final worldY = position.y + bed.center.dy;
    bed.crop = null;
    bed.plantedAt = null;
    bed.readyAt = null;

    gameState.harvestSinglePlot(crop, worldX / 1440.0, worldY / 810.0, nowOverride: now);
    onPlotHarvested(Vector2(worldX, worldY));

    // Celebratory harvested crop sheaves flying upward
    final cropColor = switch (crop) {
      ResourceType.wheat => const Color(0xFFF5C443),
      ResourceType.corn => const Color(0xFFFFD84D),
      ResourceType.sunflower => const Color(0xFFFFB703),
      ResourceType.apple => const Color(0xFFE63946),
      _ => const Color(0xFFF5C443),
    };
    for (int i = 0; i < 14; i++) {
      final ang = -pi * 0.92 + _rng.nextDouble() * pi * 0.84;
      final spd = 46.0 + _rng.nextDouble() * 76.0;
      _particles.add(_FlyingCropParticle(
        x: bed.center.dx + (_rng.nextDouble() - 0.5) * 58.0,
        y: bed.center.dy - 8.0,
        vx: cos(ang) * spd,
        vy: sin(ang) * spd - 34.0,
        age: 0.0,
        lifetime: 0.65 + _rng.nextDouble() * 0.25,
        color: i.isEven ? cropColor : const Color(0xFFFFF4C2),
        size: 4.2 + _rng.nextDouble() * 2.5,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    for (int i = _particles.length - 1; i >= 0; i--) {
      final pt = _particles[i];
      pt.age += dt;
      if (pt.age >= pt.lifetime) {
        _particles.removeAt(i);
        continue;
      }
      pt.x += pt.vx * dt;
      pt.y += pt.vy * dt;
      pt.vy += 120.0 * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final now = DateTime.now();
    final underConst = gameState.constructions.any((c) => c.building == BuildingType.farm);
    final lv = gameState.buildingLevel(BuildingType.farm);
    final fullRect = Rect.fromLTWH(0, 0, size.x, size.y);

    // 1. Per-bed Pixar-3D stage sprite clipping (100% seamless with the map artwork!)
    if (!underConst && gameState.region == ExileRegion.kazakistan) {
      for (final bed in _beds) {
        if (bed.isEmpty) continue;
        final prog = bed.progress(now);

        if (prog < 0.28) {
          // Stage 1: Freshly seeded moist soil shimmer + tiny seeds on the real Pixar soil bed
          for (int s = 0; s < 6; s++) {
            final sx = bed.center.dx + (s - 2.5) * 14.0;
            final sy = bed.center.dy + (s.isEven ? -5.0 : 5.0);
            canvas.drawCircle(
              Offset(sx, sy),
              2.3,
              Paint()..color = const Color(0xDDF6D272),
            );
          }
        } else {
          final stageKey = prog < 0.62
              ? 'patch_kaz_farm_s2_sprouts'
              : (prog < 1.0
                  ? 'patch_kaz_farm_s4_ripening'
                  : (lv >= 4 ? 'patch_kaz_farm_lv5_ready' : 'patch_kaz_farm_golden'));
          final im = assets.get(stageKey);
          if (im != null) {
            canvas.save();
            canvas.clipPath(bed.buildClipPath(topLift: prog >= 0.62 ? 26.0 : 12.0));
            paintImageRect(canvas, im, fullRect);
            canvas.restore();
          } else {
            assets.load(stageKey);
          }
        }

        // Soft warm harvest shimmer motes inside ripe beds (zero harsh lines over wooden frames!)
        if (bed.isReady(now)) {
          for (int k = 0; k < 2; k++) {
            final sp = (_time * 1.1 + bed.index * 0.4 + k * 0.5) % 1.0;
            final gx = bed.center.dx + (k == 0 ? -18.0 : 18.0);
            final gy = bed.center.dy - 8.0 - sp * 18.0;
            canvas.drawCircle(
              Offset(gx, gy),
              2.6 + (1.0 - sp) * 1.8,
              Paint()..color = Color.fromRGBO(255, 244, 175, sin(sp * pi) * 0.85),
            );
          }
        }

        // Subtle crop badge if non-wheat crop (corn, sunflower, apple) is planted
        if (bed.crop != null && bed.crop != ResourceType.wheat) {
          final tp = TextPainter(
            text: TextSpan(text: bed.crop!.icon, style: const TextStyle(fontSize: 15)),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(bed.center.dx - tp.width * 0.5, bed.center.dy - 22));
        }
      }
    }

    // 2. Flying harvested sheaves / falling seeds
    for (final pt in _particles) {
      final t = (pt.age / pt.lifetime).clamp(0.0, 1.0);
      final alpha = (1.0 - t * t).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(pt.x, pt.y),
        pt.size * (1.0 - t * 0.35),
        Paint()..color = pt.color.withValues(alpha: alpha),
      );
    }

    // 3. Active Drag Tool Visual (3D Curved Steel Sickle OR Seed Pouch + Golden Slash Trail!)
    if (_isDragging && _dragPos != null) {
      if (activeTool == FarmToolMode.sickle) {
        _renderSickleDragOverlay(canvas, _dragPos!);
      } else {
        _renderSeedPouchDragOverlay(canvas, _dragPos!);
      }
    }

    // 4. Smart Farm Status Badge
    final readyCount = readyPlotCount;
    final label = readyCount > 0 ? '🌾 Orakla Biç ($readyCount)' : '🌾 Tarla Sv.$lv';
    paintWorldPill(
      canvas,
      const Offset(245, 76),
      label,
      highlight: readyCount > 0,
    );
  }

  /// Gleaming 3D curved steel Sickle (Orak) + golden slash trail while swiping!
  void _renderSickleDragOverlay(Canvas canvas, Offset pos) {
    if (_slashTrail.length >= 2) {
      for (int i = 1; i < _slashTrail.length; i++) {
        final t = i / _slashTrail.length;
        canvas.drawLine(
          _slashTrail[i - 1],
          _slashTrail[i],
          Paint()
            ..color = Color.fromRGBO(255, 232, 130, t * 0.82)
            ..strokeWidth = 2.0 + t * 5.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(-0.45 + sin(_time * 18.0) * 0.22);

    canvas.drawLine(
      const Offset(0, 6),
      const Offset(0, 24),
      Paint()
        ..color = const Color(0xFF8A4F24)
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(0, 6), 4.0, Paint()..color = const Color(0xFFE8B956));

    final blade = Path()
      ..moveTo(0, 5)
      ..quadraticBezierTo(-28, -4, -18, -26)
      ..quadraticBezierTo(-8, -14, 4, -2)
      ..close();
    canvas.drawPath(blade, Paint()..color = const Color(0xFFE6EEF5));
    canvas.drawPath(
      blade,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF5A6B78),
    );
    canvas.restore();
  }

  /// Floating Seed Pouch cursor scattering golden seeds while swiping!
  void _renderSeedPouchDragOverlay(Canvas canvas, Offset pos) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy - 14);
    canvas.rotate(sin(_time * 14.0) * 0.14);

    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 28, height: 24),
      Paint()..color = const Color(0xFFC99B5B),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 28, height: 24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF5A3718),
    );

    final tp = TextPainter(
      text: TextSpan(
        text: gameState.selectedSeed.icon,
        style: const TextStyle(fontSize: 15),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
    canvas.restore();
  }
}
