import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'building_zone_component.dart';

enum FarmToolMode { seed, sickle }

class _SoilPlot {
  final int row;
  final int col;
  final Offset center; // local coordinates inside InteractiveFarmComponent
  ResourceType? crop;
  DateTime? plantedAt;
  DateTime? readyAt;
  double bounce = 0.0;

  _SoilPlot({
    required this.row,
    required this.col,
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

/// 3D Isometric Interactive Soil Plot Grid with Hay Day-style:
///  - Swipe-to-Harvest with a gleaming 3D curved steel Sickle (Orak) + slash arc
///  - Swipe-to-Plant with a floating Seed Pouch scattering golden seeds
///  - 5 distinct 3D visual growth stages per individual soil plot (empty -> planted -> sprouts -> ripening -> ready)
class InteractiveFarmComponent extends PositionComponent with TapCallbacks, DragCallbacks {
  final GameState gameState;
  final VoidCallback onFarmTapped;
  final void Function(Vector2 worldPos) onPlotHarvested;

  FarmToolMode activeTool = FarmToolMode.seed;
  bool _isDragging = false;
  Offset? _dragPos;
  final List<Offset> _slashTrail = [];
  final List<_FlyingCropParticle> _particles = [];
  final List<_SoilPlot> _plots = [];
  final Random _rng = Random(1944);
  double _time = 0.0;

  static const double _tileHalfW = 38.0;
  static const double _tileHalfH = 20.0;
  static const double _soilDepth = 8.0;

  bool get isDraggingTool => _isDragging;

  int get readyPlotCount {
    final now = DateTime.now();
    return _plots.where((p) => p.isReady(now)).length;
  }

  int get emptyPlotCount => _plots.where((p) => p.isEmpty).length;

  InteractiveFarmComponent({
    required this.gameState,
    required this.onFarmTapped,
    required this.onPlotHarvested,
  }) : super(
          position: Vector2(68, 224),
          size: Vector2(368, 206),
          priority: 28,
        ) {
    _initPlots();
  }

  void _initPlots() {
    // 4x3 isometric diamond grid centered cleanly inside (368 x 206)
    const originX = 184.0;
    const originY = 48.0;
    const stepX = 39.0;
    const stepY = 20.5;
    final now = DateTime.now();

    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 4; c++) {
        final cx = originX + (c - r) * stepX - 18.0;
        final cy = originY + (c + r) * stepY;
        final plot = _SoilPlot(row: r, col: c, center: Offset(cx, cy));
        // Pre-seed 4 ripe wheat plots on the left row so the player can immediately try the Sickle!
        if (r == 0) {
          plot.crop = ResourceType.wheat;
          plot.plantedAt = now.subtract(const Duration(seconds: 20));
          plot.readyAt = now.subtract(const Duration(seconds: 1));
        }
        _plots.add(plot);
      }
    }
  }

  /// Syncs unlocked plot count with Farm building level (8 at Sv.1, 10 at Sv.2, 12 at Sv.3+).
  int get _unlockedPlotCount {
    final lv = gameState.buildingLevel(BuildingType.farm);
    if (lv >= 3) return 12;
    if (lv == 2) return 10;
    return 8;
  }

  _SoilPlot? _hitPlot(Offset local) {
    final unlocked = _unlockedPlotCount;
    for (int i = 0; i < min(unlocked, _plots.length); i++) {
      final p = _plots[i];
      final dx = (local.dx - p.center.dx).abs() / (_tileHalfW * 1.05);
      final dy = (local.dy - p.center.dy).abs() / (_tileHalfH * 1.08);
      if (dx + dy <= 1.0) return p;
    }
    return null;
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    return _hitPlot(Offset(point.x, point.y)) != null ||
        Rect.fromCenter(center: Offset(size.x * 0.5, 22), width: 120, height: 38)
            .contains(Offset(point.x, point.y));
  }

  @override
  void onTapUp(TapUpEvent event) {
    final local = Offset(event.localPosition.x, event.localPosition.y);
    final plot = _hitPlot(local);
    if (plot != null) {
      final now = DateTime.now();
      if (plot.isReady(now)) {
        _harvestPlot(plot, now);
      } else if (plot.isEmpty && activeTool == FarmToolMode.seed) {
        _plantPlot(plot, now);
      }
    }
    onFarmTapped();
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    final local = Offset(event.localPosition.x, event.localPosition.y);
    final plot = _hitPlot(local);
    if (plot != null) {
      final now = DateTime.now();
      // Auto-select the intuitive tool for what the player starts dragging on!
      if (plot.isReady(now)) {
        activeTool = FarmToolMode.sickle;
      } else if (plot.isEmpty) {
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
    final plot = _hitPlot(local);
    if (plot == null) return;
    final now = DateTime.now();
    if (activeTool == FarmToolMode.sickle && plot.isReady(now)) {
      _harvestPlot(plot, now);
    } else if (activeTool == FarmToolMode.seed && plot.isEmpty) {
      _plantPlot(plot, now);
    }
  }

  void _plantPlot(_SoilPlot plot, DateTime now) {
    final crop = gameState.selectedSeed;
    if (!gameState.plantSinglePlot(crop, nowOverride: now)) return;
    final def = kCropDefs.firstWhere((c) => c.resource == crop, orElse: () => kCropDefs.first);
    final lv = gameState.buildingLevel(BuildingType.farm);
    final speedFactor = max(0.55, 1.0 - (lv - 1) * 0.10);
    final dur = Duration(milliseconds: (def.growDuration.inMilliseconds * speedFactor).round());
    plot.crop = crop;
    plot.plantedAt = now;
    plot.readyAt = now.add(dur);
    plot.bounce = 1.0;

    // Scatter falling seed particles into the soil
    for (int i = 0; i < 6; i++) {
      _particles.add(_FlyingCropParticle(
        x: plot.center.dx + (_rng.nextDouble() - 0.5) * 26.0,
        y: plot.center.dy - 14.0 - _rng.nextDouble() * 10.0,
        vx: (_rng.nextDouble() - 0.5) * 18.0,
        vy: 28.0 + _rng.nextDouble() * 24.0,
        age: 0.0,
        lifetime: 0.42,
        color: const Color(0xFFFFDE7A),
        size: 2.8,
      ));
    }
  }

  void _harvestPlot(_SoilPlot plot, DateTime now) {
    final crop = plot.crop ?? ResourceType.wheat;
    final worldX = position.x + plot.center.dx;
    final worldY = position.y + plot.center.dy;
    plot.crop = null;
    plot.plantedAt = null;
    plot.readyAt = null;
    plot.bounce = 1.0;

    gameState.harvestSinglePlot(crop, worldX / 1440.0, worldY / 810.0, nowOverride: now);
    onPlotHarvested(Vector2(worldX, worldY));

    // Flying harvested sheaves & golden cut particles
    final cropColor = _cropReadyColor(crop);
    for (int i = 0; i < 10; i++) {
      final ang = -pi * 0.9 + _rng.nextDouble() * pi * 0.8;
      final spd = 42.0 + _rng.nextDouble() * 68.0;
      _particles.add(_FlyingCropParticle(
        x: plot.center.dx + (_rng.nextDouble() - 0.5) * 22.0,
        y: plot.center.dy - 6.0,
        vx: cos(ang) * spd,
        vy: sin(ang) * spd - 30.0,
        age: 0.0,
        lifetime: 0.65 + _rng.nextDouble() * 0.25,
        color: i.isEven ? cropColor : const Color(0xFFFFF2B2),
        size: 4.0 + _rng.nextDouble() * 2.5,
      ));
    }
  }

  Color _cropReadyColor(ResourceType crop) => switch (crop) {
        ResourceType.wheat => const Color(0xFFF5C443),
        ResourceType.corn => const Color(0xFFFFD84D),
        ResourceType.sunflower => const Color(0xFFFFB703),
        ResourceType.apple => const Color(0xFFE63946),
        _ => const Color(0xFFF5C443),
      };

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    for (final p in _plots) {
      if (p.bounce > 0) {
        p.bounce = max(0.0, p.bounce - dt * 4.5);
      }
    }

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
    final unlocked = _unlockedPlotCount;

    // 1. Render all 3D isometric soil plots back-to-front
    for (int i = 0; i < min(unlocked, _plots.length); i++) {
      _renderSoilPlot(canvas, _plots[i], now);
    }

    // 2. Render flying harvested crop sheaves / falling seeds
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
    final lv = gameState.buildingLevel(BuildingType.farm);
    final label = readyCount > 0
        ? '🌾 Orakla Biç ($readyCount)'
        : '🌾 Tarla Sv.$lv';
    paintWorldPill(
      canvas,
      Offset(size.x * 0.5, 20),
      label,
      highlight: readyCount > 0,
    );
  }

  void _renderSoilPlot(Canvas canvas, _SoilPlot plot, DateTime now) {
    final c = plot.center;
    final prog = plot.progress(now);
    final hasCrop = !plot.isEmpty;
    final ready = plot.isReady(now);

    final top = Offset(c.dx, c.dy - _tileHalfH);
    final right = Offset(c.dx + _tileHalfW, c.dy);
    final bottom = Offset(c.dx, c.dy + _tileHalfH);
    final left = Offset(c.dx - _tileHalfW, c.dy);

    // 3D Soil Block Left Bevel (sunlit earth edge)
    final leftSide = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + _soilDepth)
      ..lineTo(left.dx, left.dy + _soilDepth)
      ..close();
    canvas.drawPath(leftSide, Paint()..color = const Color(0xFF5C3A21));

    // 3D Soil Block Right Bevel (shaded earth edge)
    final rightSide = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + _soilDepth)
      ..lineTo(bottom.dx, bottom.dy + _soilDepth)
      ..close();
    canvas.drawPath(rightSide, Paint()..color = const Color(0xFF3E2412));

    // Top Isometric Diamond Soil Surface (richer/darker when watered/planted)
    final diamond = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();

    final soilColor = !hasCrop
        ? const Color(0xFF7B5030)
        : (prog < 0.35 ? const Color(0xFF5D3A1F) : const Color(0xFF694324));
    canvas.drawPath(diamond, Paint()..color = soilColor);

    // Plowed soil furrows inside the diamond
    final furrowPaint = Paint()
      ..color = const Color(0x55331C0C)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int f = -1; f <= 1; f++) {
      final ox = f * 10.0;
      final oy = f * 5.2;
      canvas.drawLine(
        Offset(c.dx - 14 + ox, c.dy + 7 + oy),
        Offset(c.dx + 14 + ox, c.dy - 7 + oy),
        furrowPaint,
      );
    }

    // Crisp wooden/golden rim border
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ready ? 1.8 : 1.1
        ..color = ready ? const Color(0xFFFFDE70) : const Color(0xAA4A2C16),
    );

    if (!hasCrop) return;

    // 5-Stage Crop Visuals!
    final sway = sin(_time * 2.8 + plot.row * 1.1 + plot.col * 0.7) * 2.2;
    if (prog < 0.33) {
      // STAGE 1: Planted seeds nestled in moist soil
      final seedPaint = Paint()..color = const Color(0xFFF3CE6B);
      for (int s = -2; s <= 2; s++) {
        canvas.drawCircle(Offset(c.dx + s * 6.5, c.dy + (s.isEven ? -2.0 : 2.5)), 2.1, seedPaint);
      }
    } else if (prog < 0.66) {
      // STAGE 2: Fresh green 3D sprouts swaying gently
      final stemPaint = Paint()
        ..color = const Color(0xFF4CAF50)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (int s = -2; s <= 2; s++) {
        final bx = c.dx + s * 7.5;
        final by = c.dy + (s.isEven ? -3.0 : 3.0);
        canvas.drawLine(Offset(bx, by), Offset(bx + sway * 0.5, by - 9.0), stemPaint);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(bx - 3 + sway * 0.5, by - 8), width: 6, height: 3),
          Paint()..color = const Color(0xFF7AD96E),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(bx + 3 + sway * 0.5, by - 8), width: 6, height: 3),
          Paint()..color = const Color(0xFF66C95B),
        );
      }
    } else if (prog < 1.0) {
      // STAGE 3: Ripening tall crop stalks
      _renderCropStalks(canvas, c, plot.crop!, sway, height: 17.0, ripe: false);
    } else {
      // STAGE 4: Full lush 3D ripe crop + subtle golden gleam
      _renderCropStalks(canvas, c, plot.crop!, sway, height: 24.0, ripe: true);
    }
  }

  void _renderCropStalks(
    Canvas canvas,
    Offset c,
    ResourceType crop,
    double sway, {
    required double height,
    required bool ripe,
  }) {
    final stalkColor = ripe
        ? (crop == ResourceType.wheat ? const Color(0xFFDDA22E) : const Color(0xFF3E8E41))
        : const Color(0xFF55A64B);
    final headColor = ripe ? _cropReadyColor(crop) : const Color(0xFFC5D86D);

    final stalkPaint = Paint()
      ..color = stalkColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    const offsets = [
      Offset(-16, 1),
      Offset(-8, -5),
      Offset(0, 2),
      Offset(9, -4),
      Offset(16, 1),
      Offset(-4, 6),
      Offset(7, 5),
    ];

    for (final o in offsets) {
      final bx = c.dx + o.dx;
      final by = c.dy + o.dy;
      final tx = bx + sway;
      final ty = by - height;
      canvas.drawLine(Offset(bx, by), Offset(tx, ty), stalkPaint);

      if (crop == ResourceType.sunflower) {
        canvas.drawCircle(Offset(tx, ty), ripe ? 5.2 : 3.5, Paint()..color = headColor);
        if (ripe) {
          canvas.drawCircle(Offset(tx, ty), 2.3, Paint()..color = const Color(0xFF4A2511));
        }
      } else if (crop == ResourceType.apple) {
        canvas.drawCircle(Offset(tx, ty - 2), ripe ? 6.5 : 4.8, Paint()..color = const Color(0xFF3B8A42));
        if (ripe) {
          canvas.drawCircle(Offset(tx + 2, ty - 1), 2.6, Paint()..color = const Color(0xFFE63946));
        }
      } else if (crop == ResourceType.corn) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(tx, ty + 3), width: 4.5, height: ripe ? 9.5 : 6.5),
          Paint()..color = headColor,
        );
      } else {
        // Golden Wheat ear
        canvas.drawOval(
          Rect.fromCenter(center: Offset(tx, ty + 1), width: 4.6, height: ripe ? 10.5 : 7.0),
          Paint()..color = headColor,
        );
      }
    }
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
            ..color = Color.fromRGBO(255, 232, 130, t * 0.78)
            ..strokeWidth = 2.0 + t * 5.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(-0.45 + sin(_time * 18.0) * 0.22);

    // Wooden handle
    canvas.drawLine(
      const Offset(0, 6),
      const Offset(0, 24),
      Paint()
        ..color = const Color(0xFF8A4F24)
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    // Brass ferrule
    canvas.drawCircle(const Offset(0, 6), 4.0, Paint()..color = const Color(0xFFE8B956));

    // Curved crescent steel blade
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

    // Burlap seed pouch
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 26, height: 22),
      Paint()..color = const Color(0xFFC99B5B),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 26, height: 22),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF5A3718),
    );

    final tp = TextPainter(
      text: TextSpan(
        text: gameState.selectedSeed.icon,
        style: const TextStyle(fontSize: 14),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
    canvas.restore();
  }
}
