import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';

/// Y-Sorted Player Character Flame Component.
/// Designed with a clean rig abstraction ready for Rive (.riv) skeletal animation
/// while seamlessly rendering our 40 locked-identity characters, shop outfits,
/// 10-frame walking, and 10-frame bench tea-drinking.
class CharacterComponent extends PositionComponent with TapCallbacks {
  static final Vector2 benchHome = Vector2(660, 382);

  final GameState gameState;
  final VillageAssetCache assets;
  final VoidCallback onTapped;

  Vector2 _target = benchHome.clone();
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
    _target = Vector2(
      worldTarget.x.clamp(110.0, 1330.0),
      worldTarget.y.clamp(160.0, 735.0),
    );
    _isWalking = true;
    _returnBenchCountdown = 4.2;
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

    final delta = _target - position;
    final dist = delta.length;
    if (dist > 4.0) {
      _isWalking = true;
      if (delta.x.abs() > 2.0) _facingLeft = delta.x < 0;
      final walkSpeed = 235.0 * _outfitSpeedMultiplier;
      final step = min(dist, dt * walkSpeed);
      position.add(delta.normalized() * step);
    } else {
      position.setFrom(_target);
      _isWalking = false;
      if (position.distanceTo(benchHome) > 12.0) {
        _returnBenchCountdown -= dt;
        if (_returnBenchCountdown <= 0) {
          _target = benchHome.clone();
        }
      } else {
        _facingLeft = false;
      }
    }

    // Automatic Y-sorting so character naturally passes in front of / behind props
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
      if (gameState.has10FrameTeaSheet) {
        final idx = (_time * 2.2).floor() % 10;
        final tk = 'tea_${g}_$idx';
        if (assets.has(tk)) charKey = tk;
      } else {
        // Universal seated bench posture + gentle breathing sway for all 40 characters
        scaleY = 0.88 + sin(_time * 2.4) * 0.015;
        tiltRad = sin(_time * 1.4) * 0.025;
      }
    }

    final im = assets.get(charKey) ?? assets.get(baseKey);
    if (im == null) return;

    const chH = 78.0;
    final chW = chH * (im.width / im.height);
    final cx = size.x * 0.5;
    final cy = size.y + (atBench && !gameState.has10FrameTeaSheet ? 6.0 : 0.0);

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
