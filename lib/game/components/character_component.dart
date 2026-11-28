import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';
import 'village_navigation.dart';

/// Y-Sorted Player Character Flame Component.
/// Uses 3D isometric obstacle-avoidance pathfinding ([VillageNavigation]) so the
/// character naturally walks around the campfire, bakery, truck, and buildings,
/// and sits drinking hot tea on the village bench when idle!
class CharacterComponent extends PositionComponent with TapCallbacks {
  static final Vector2 benchHome = Vector2(656, 380);

  final GameState gameState;
  final VillageAssetCache assets;
  final VoidCallback onTapped;

  final List<Vector2> _waypoints = [];
  bool _facingLeft = false;
  bool _isWalking = false;
  double _returnBenchCountdown = 0.0;
  double _time = 0.0;

  CharacterComponent({
    required this.gameState,
    required this.assets,
    required this.onTapped,
  }) : super(
          position: benchHome.clone(),
          size: Vector2(66, 86),
          anchor: Anchor.bottomCenter,
          priority: benchHome.y.round(),
        );

  void walkTo(Vector2 worldTarget) {
    final path = VillageNavigation.findPath(position, worldTarget);
    _waypoints
      ..clear()
      ..addAll(path);
    _isWalking = _waypoints.isNotEmpty;
    _returnBenchCountdown = 5.5;
  }

  @override
  void onTapUp(TapUpEvent event) => onTapped();

  double get _outfitSpeedMultiplier {
    final outfit = kOutfits
        .where((o) => o.gender == gameState.gender && o.id == gameState.equippedOutfitId)
        .firstOrNull;
    final bonusPct = outfit?.speedBonusPct ?? 0;
    return 1.0 + (bonusPct / 100.0);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    if (_waypoints.isNotEmpty) {
      final currentTarget = _waypoints.first;
      final delta = currentTarget - position;
      final dist = delta.length;
      if (dist > 4.0) {
        _isWalking = true;
        if (delta.x.abs() > 2.0) _facingLeft = delta.x < 0;
        final walkSpeed = 235.0 * _outfitSpeedMultiplier;
        final step = min(dist, dt * walkSpeed);
        position.add(delta.normalized() * step);
      } else {
        position.setFrom(currentTarget);
        _waypoints.removeAt(0);
        if (_waypoints.isEmpty) {
          _isWalking = false;
        }
      }
    } else {
      _isWalking = false;
      if (position.distanceTo(benchHome) > 12.0) {
        _returnBenchCountdown -= dt;
        if (_returnBenchCountdown <= 0) {
          final backPath = VillageNavigation.findPath(position, benchHome);
          _waypoints
            ..clear()
            ..addAll(backPath);
        }
      } else {
        _facingLeft = false;
      }
    }

    // Automatic Y-sorting so character naturally passes in front of / behind 3D props
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    final g = gameState.gender == Gender.erkek ? 'm' : 'f';
    final atBench = !_isWalking && position.distanceTo(benchHome) < 15.0;

    final baseKey = gameState.equippedOutfitId == 'base'
        ? 'r3d_${g}_${gameState.styleIndex}'
        : 'char_${g}_${gameState.equippedOutfitId}';
    if (!assets.has(baseKey)) {
      assets.load(baseKey);
    }

    String charKey = baseKey;
    double walkBob = 0.0;
    double tiltRad = 0.0;
    double scaleY = 1.0;

    if (_isWalking) {
      if (gameState.has10FrameWalkSheet && assets.has('walk10_m_0')) {
        final idx = (_time * 10.0 * _outfitSpeedMultiplier).floor() % 10;
        charKey = 'walk10_m_$idx';
      } else if (gameState.equippedOutfitId == 'base' &&
          gameState.gender == Gender.kadin &&
          gameState.styleIndex == 1 &&
          assets.has('walk_f_0')) {
        final idx = (_time * 8.0).floor() % 5;
        charKey = 'walk_f_$idx';
      } else {
        // Universal smooth stride animation for all 40 characters & shop outfits
        final strideFreq = 13.0 * _outfitSpeedMultiplier;
        walkBob = sin(_time * strideFreq).abs() * 5.5;
        tiltRad = sin(_time * strideFreq) * 0.065;
        scaleY = 1.0 - sin(_time * strideFreq).abs() * 0.03;
      }
    } else if (atBench) {
      // ALWAYS sit on the bench and play the 10-frame tea-drinking animation!
      final teaIdx = (_time * 2.6).floor() % 10;
      final tk = 'tea_${g}_$teaIdx';
      final sitIdx = (_time * 2.0).floor() % 5;
      final sk = 'sit_${g}_$sitIdx';
      if (assets.has(tk)) {
        charKey = tk;
      } else if (assets.has('tea_${g}_0')) {
        assets.load(tk);
        charKey = 'tea_${g}_0';
      } else if (assets.has(sk)) {
        assets.load('tea_${g}_0');
        charKey = sk;
      } else {
        assets.load('tea_${g}_0');
        scaleY = 0.86 + sin(_time * 2.4) * 0.015;
        tiltRad = sin(_time * 1.4) * 0.025;
      }
    }

    final im = assets.get(charKey) ?? assets.get(baseKey);
    if (im == null) return;

    const chH = 78.0;
    final chW = chH * (im.width / im.height);
    final cx = size.x * 0.5;
    final cy = size.y + (atBench ? 4.0 : 0.0);

    // Subtle footstep dust puffs & golden outfit speed shimmer while walking
    if (_isWalking) {
      final puffT = (_time * 4.0) % 1.0;
      final isBoosted = gameState.equippedOutfitId != 'base';
      canvas.drawCircle(
        Offset(cx + (_facingLeft ? 10 : -10), cy - 4 - puffT * 8),
        3.5 + puffT * 4.5,
        Paint()
          ..color = isBoosted
              ? Color.fromRGBO(255, 224, 118, (1.0 - puffT) * 0.52)
              : Color.fromRGBO(235, 215, 180, (1.0 - puffT) * 0.42),
      );
    }

    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy - 4), width: 34, height: 12),
      Paint()..color = const Color(0x50100904),
    );

    canvas.save();
    canvas.translate(cx, cy - walkBob);
    if (_facingLeft) canvas.scale(-1.0, 1.0);
    canvas.scale(1.0, scaleY);
    if (tiltRad != 0) canvas.rotate(tiltRad);
    paintImageRect(canvas, im, Rect.fromLTWH(-chW * 0.5, -chH, chW, chH));
    canvas.restore();

    // Gentle rising hot tea steam wisps while seated at the bench
    if (atBench) {
      for (int i = 0; i < 2; i++) {
        final sp = (_time * 0.85 + i * 0.5) % 1.0;
        final sx = cx + 10.0 + sin(_time * 3.2 + i * 2.0) * 3.0;
        final sy = cy - chH * 0.54 - sp * 18.0;
        canvas.drawCircle(
          Offset(sx, sy),
          2.2 + sp * 3.2,
          Paint()..color = Color.fromRGBO(255, 248, 230, (1.0 - sp) * 0.55),
        );
      }
    }

    // Name pill
    paintWorldPill(canvas, Offset(cx, cy - chH * scaleY - 16 - walkBob), gameState.displayName);

    // Overhead speech bubble
    final now = DateTime.now();
    if (gameState.speechBubbleText != null &&
        gameState.speechBubbleUntil != null &&
        now.isBefore(gameState.speechBubbleUntil!)) {
      _paintSpeechBubble(canvas, Offset(cx, cy - chH * scaleY - 44 - walkBob), gameState.speechBubbleText!);
    }
  }

  void _paintSpeechBubble(Canvas canvas, Offset center, String text) {
    final clean = text.length > 42 ? '${text.substring(0, 40)}…' : text;
    final tp = TextPainter(
      text: TextSpan(
        text: clean,
        style: const TextStyle(color: Color(0xFF241207), fontSize: 13.0, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = max(84.0, tp.width + 22);
    final h = tp.height + 14;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      const Radius.circular(13),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xF8FFFAEE));
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFFD49A2A),
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }
}
