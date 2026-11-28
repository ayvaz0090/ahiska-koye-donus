import 'dart:math';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';
import 'building_zone_component.dart';

/// ============================================================================
/// CANLI KÖY YAŞAM SİSTEMİ (Living Village Life System)
/// Native Flame World components living in the fixed 1440x810 virtual space:
///  1. NpcVillagerComponent     — Roaming Y-sorted Ahıska NPC villagers
///  2. ChimneySmokeComponent    — Volumetric rising chimney smoke & embers
///  3. ApiaryBeesComponent      — Buzzing golden bees orbiting the beehives
///  4. SkyBirdsComponent        — Gliding & flapping bird flocks with ground shadows
///  5. HarvestSparklesComponent — Shimmering ready-to-harvest stars & harvest bursts
/// ============================================================================

class _NpcProfile {
  final String name;
  final String genderKey; // 'm' or 'f'
  final int preferredStyle;
  final List<Vector2> waypoints;
  final List<String> quotes;
  final double walkSpeed;
  final int minHousesLevel;

  const _NpcProfile({
    required this.name,
    required this.genderKey,
    required this.preferredStyle,
    required this.waypoints,
    required this.quotes,
    this.walkSpeed = 58.0,
    this.minHousesLevel = 1,
  });
}

/// 1. Dolaşan NPC Köylüler — Y-sorted roaming Ahıska villagers with idle pauses,
///    gentle walk bounce, footstep dust, and occasional warm speech bubbles.
class NpcVillagerComponent extends PositionComponent {
  final GameState gameState;
  final VillageAssetCache assets;
  final _NpcProfile _profile;
  final Random _rng;

  int _waypointIndex = 0;
  Vector2 _target;
  bool _facingLeft = false;
  bool _isWalking = true;
  double _pauseTimer = 0.0;
  double _time = 0.0;
  double _speechCooldown = 0.0;
  double _speechRemaining = 0.0;
  String? _activeQuote;

  NpcVillagerComponent._({
    required this.gameState,
    required this.assets,
    required _NpcProfile profile,
    required int seed,
  })  : _profile = profile,
        _rng = Random(seed),
        _target = profile.waypoints[1 % profile.waypoints.length].clone(),
        super(
          position: profile.waypoints.first.clone(),
          size: Vector2(56, 74),
          anchor: Anchor.bottomCenter,
          priority: profile.waypoints.first.y.round(),
        ) {
    _speechCooldown = 7.0 + _rng.nextDouble() * 14.0;
    _time = _rng.nextDouble() * 10.0;
  }

  /// Creates the default ensemble of roaming Ahıska village NPCs.
  static List<NpcVillagerComponent> createVillageEnsemble({
    required GameState gameState,
    required VillageAssetCache assets,
  }) {
    final profiles = <_NpcProfile>[
      _NpcProfile(
        name: 'Aksakallı Dede',
        genderKey: 'm',
        preferredStyle: 2,
        walkSpeed: 46.0,
        waypoints: [
          Vector2(615, 340),
          Vector2(775, 355),
          Vector2(820, 440),
          Vector2(685, 468),
          Vector2(540, 405),
        ],
        quotes: const [
          'Ocağınız daim olsun!',
          'Bereketli bir gün 🌾',
          'Köyümüz canlanıyor!',
        ],
      ),
      _NpcProfile(
        name: 'Fatma Nine',
        genderKey: 'f',
        preferredStyle: 4,
        walkSpeed: 44.0,
        waypoints: [
          Vector2(455, 455),
          Vector2(365, 515),
          Vector2(495, 535),
          Vector2(575, 455),
        ],
        quotes: const [
          'Taze ekmek kokusu 🍞',
          'Çay demlendi ☕',
          'Allah kolaylık versin',
        ],
      ),
      _NpcProfile(
        name: 'Zeynep',
        genderKey: 'f',
        preferredStyle: 7,
        walkSpeed: 64.0,
        waypoints: [
          Vector2(430, 350),
          Vector2(520, 315),
          Vector2(360, 420),
          Vector2(510, 430),
        ],
        quotes: const [
          'Ekinler boy attı 🌻',
          'Siparişler hazır!',
          'Hava ne güzel ☀️',
        ],
      ),
      _NpcProfile(
        name: 'Yusuf',
        genderKey: 'm',
        preferredStyle: 11,
        walkSpeed: 68.0,
        waypoints: [
          Vector2(930, 415),
          Vector2(1015, 520),
          Vector2(895, 545),
          Vector2(820, 365),
        ],
        quotes: const [
          'Kovanlar doluyor 🍯',
          'Odunlar istiflendi 🪵',
          'Kamyonet yakında hazır!',
        ],
      ),
      _NpcProfile(
        name: 'Mehmet',
        genderKey: 'm',
        preferredStyle: 14,
        walkSpeed: 62.0,
        minHousesLevel: 2,
        waypoints: [
          Vector2(760, 295),
          Vector2(910, 320),
          Vector2(870, 430),
          Vector2(695, 310),
        ],
        quotes: const [
          'Maden ocağı işliyor ⛏️',
          'Komşulara selam!',
          'Birlikte başaracağız',
        ],
      ),
    ];

    return [
      for (int i = 0; i < profiles.length; i++)
        NpcVillagerComponent._(
          gameState: gameState,
          assets: assets,
          profile: profiles[i],
          seed: 1944 + i * 73,
        ),
    ];
  }

  /// Resolves a sprite key that never duplicates the player's chosen appearance.
  String get _spriteKey {
    final playerGender = gameState.gender == Gender.erkek ? 'm' : 'f';
    int idx = _profile.preferredStyle;
    if (_profile.genderKey == playerGender && idx == gameState.styleIndex) {
      idx = (idx + 3) % 20;
    }
    return 'r3d_${_profile.genderKey}_$idx';
  }

  bool get _isActive => gameState.buildingLevel(BuildingType.houses) >= _profile.minHousesLevel;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (!_isActive) return;

    // Speech bubble lifecycle
    if (_speechRemaining > 0) {
      _speechRemaining -= dt;
      if (_speechRemaining <= 0) {
        _activeQuote = null;
      }
    } else {
      _speechCooldown -= dt;
      if (_speechCooldown <= 0) {
        _activeQuote = _profile.quotes[_rng.nextInt(_profile.quotes.length)];
        _speechRemaining = 3.4;
        _speechCooldown = 16.0 + _rng.nextDouble() * 14.0;
      }
    }

    if (_pauseTimer > 0) {
      _pauseTimer -= dt;
      _isWalking = false;
      if (_pauseTimer <= 0) {
        _waypointIndex = (_waypointIndex + 1) % _profile.waypoints.length;
        final next = _profile.waypoints[_waypointIndex];
        // Add tiny organic offset so routes feel natural
        _target = Vector2(
          (next.x + (_rng.nextDouble() - 0.5) * 26.0).clamp(160.0, 1280.0),
          (next.y + (_rng.nextDouble() - 0.5) * 20.0).clamp(210.0, 700.0),
        );
        _isWalking = true;
      }
    } else {
      final delta = _target - position;
      final dist = delta.length;
      if (dist > 3.5) {
        _isWalking = true;
        if (delta.x.abs() > 1.5) _facingLeft = delta.x < 0;
        final step = min(dist, dt * _profile.walkSpeed);
        position.add(delta.normalized() * step);
      } else {
        position.setFrom(_target);
        _isWalking = false;
        _pauseTimer = 2.4 + _rng.nextDouble() * 3.8;
      }
    }

    // Automatic Y-sorting alongside the player, campfire, and truck
    priority = position.y.round();
  }

  @override
  void render(Canvas canvas) {
    if (!_isActive) return;

    final key = _spriteKey;
    final im = assets.get(key);
    if (im == null) {
      assets.load(key);
      return;
    }

    const chH = 66.0;
    final chW = chH * (im.width / im.height);
    final cx = size.x * 0.5;
    final cy = size.y;

    double walkBob = 0.0;
    double tiltRad = 0.0;
    double scaleY = 1.0;

    if (_isWalking) {
      walkBob = sin(_time * 10.5).abs() * 4.0;
      tiltRad = sin(_time * 10.5) * 0.055;
      scaleY = 1.0 - sin(_time * 10.5).abs() * 0.025;

      // Subtle footstep dust puff
      final puffT = (_time * 3.2) % 1.0;
      canvas.drawCircle(
        Offset(cx + (_facingLeft ? 8 : -8), cy - 3 - puffT * 6),
        2.6 + puffT * 3.2,
        Paint()..color = Color.fromRGBO(235, 215, 180, (1.0 - puffT) * 0.32),
      );
    } else {
      // Gentle idle breathing
      scaleY = 1.0 + sin(_time * 2.2) * 0.014;
      tiltRad = sin(_time * 1.3) * 0.018;
    }

    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy - 3), width: 28, height: 10),
      Paint()..color = const Color(0x46100904),
    );

    canvas.save();
    canvas.translate(cx, cy - walkBob);
    if (_facingLeft) canvas.scale(-1.0, 1.0);
    canvas.scale(1.0, scaleY);
    if (tiltRad != 0) canvas.rotate(tiltRad);
    paintImageRect(canvas, im, Rect.fromLTWH(-chW * 0.5, -chH, chW, chH));
    canvas.restore();

    // Compact translucent villager nameplate
    _paintNpcTag(canvas, Offset(cx, cy - chH * scaleY - 12 - walkBob), _profile.name);

    // Occasional warm greeting bubble
    if (_activeQuote != null && _speechRemaining > 0) {
      final fade = (_speechRemaining < 0.5 ? _speechRemaining / 0.5 : 1.0).clamp(0.0, 1.0);
      _paintMiniBubble(canvas, Offset(cx, cy - chH * scaleY - 34 - walkBob), _activeQuote!, fade);
    }
  }

  void _paintNpcTag(Canvas canvas, Offset center, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xEEFFF4DD),
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = tp.width + 14;
    final h = 18.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      const Radius.circular(9),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xAA1B1007));
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0x66F0C978),
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }

  void _paintMiniBubble(Canvas canvas, Offset center, String text, double alpha) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Color.fromRGBO(36, 18, 7, alpha),
          fontSize: 11.0,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = max(68.0, tp.width + 16);
    final h = tp.height + 10;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      const Radius.circular(10),
    );
    canvas.drawRRect(rect, Paint()..color = Color.fromRGBO(255, 250, 238, 0.92 * alpha));
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Color.fromRGBO(212, 154, 42, 0.9 * alpha),
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }
}

/// 2. Baca Dumanı — Soft drifting chimney smoke rising from village houses,
///    bakery/market hearth, and glowing embers above the village campfire.
class _SmokePuff {
  double x;
  double y;
  double vx;
  double vy;
  double age;
  double lifetime;
  double startRadius;
  double endRadius;
  double phase;
  bool isEmber;

  _SmokePuff({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.age,
    required this.lifetime,
    required this.startRadius,
    required this.endRadius,
    required this.phase,
    this.isEmber = false,
  });
}

class ChimneySmokeComponent extends PositionComponent {
  final GameState gameState;
  final Random _rng = Random(2026);
  final List<_SmokePuff> _puffs = [];
  double _time = 0.0;
  double _spawnAccum = 0.0;
  double _emberAccum = 0.0;

  static const List<Offset> _chimneys = [
    Offset(624, 128), // Village House left chimney
    Offset(748, 122), // Village House right chimney
    Offset(182, 434), // Market / Bakery hearth chimney
  ];

  ChimneySmokeComponent({required this.gameState})
      : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 405) {
    // Pre-seed smoke plumes so they are immediately visible on first frame
    for (int i = 0; i < 24; i++) {
      _spawnChimneyPuff(initialAgeFrac: _rng.nextDouble());
    }
  }

  void _spawnChimneyPuff({double initialAgeFrac = 0.0}) {
    final c = _chimneys[_rng.nextInt(_chimneys.length)];
    final life = 3.2 + _rng.nextDouble() * 1.8;
    final age = initialAgeFrac * life;
    final vx = 10.0 + _rng.nextDouble() * 8.0;
    final vy = -(18.0 + _rng.nextDouble() * 10.0);
    _puffs.add(_SmokePuff(
      x: c.dx + (_rng.nextDouble() - 0.5) * 6.0 + vx * age,
      y: c.dy + vy * age,
      vx: vx,
      vy: vy,
      age: age,
      lifetime: life,
      startRadius: 5.5 + _rng.nextDouble() * 3.0,
      endRadius: 20.0 + _rng.nextDouble() * 10.0,
      phase: _rng.nextDouble() * pi * 2,
    ));
  }

  void _spawnCampfireEmber() {
    final life = 1.6 + _rng.nextDouble() * 1.1;
    _puffs.add(_SmokePuff(
      x: 723.0 + (_rng.nextDouble() - 0.5) * 20.0,
      y: 374.0 + (_rng.nextDouble() - 0.5) * 8.0,
      vx: 6.0 + (_rng.nextDouble() - 0.3) * 14.0,
      vy: -(28.0 + _rng.nextDouble() * 20.0),
      age: 0.0,
      lifetime: life,
      startRadius: 2.2,
      endRadius: 0.6,
      phase: _rng.nextDouble() * pi * 2,
      isEmber: true,
    ));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    _spawnAccum += dt;
    if (_spawnAccum >= 0.28) {
      _spawnAccum = 0.0;
      if (_puffs.length < 64) {
        _spawnChimneyPuff();
      }
    }

    if (gameState.campfireLit) {
      _emberAccum += dt;
      if (_emberAccum >= 0.22) {
        _emberAccum = 0.0;
        if (_puffs.length < 72) {
          _spawnCampfireEmber();
        }
      }
    }

    for (int i = _puffs.length - 1; i >= 0; i--) {
      final p = _puffs[i];
      p.age += dt;
      if (p.age >= p.lifetime) {
        _puffs.removeAt(i);
        continue;
      }
      final sway = sin(_time * (p.isEmber ? 4.5 : 1.7) + p.phase) * (p.isEmber ? 14.0 : 7.0);
      p.x += (p.vx + sway) * dt;
      p.y += p.vy * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    for (final p in _puffs) {
      final t = (p.age / p.lifetime).clamp(0.0, 1.0);
      final r = p.startRadius + (p.endRadius - p.startRadius) * t;
      if (p.isEmber) {
        final alpha = (1.0 - t) * 0.92;
        canvas.drawCircle(
          Offset(p.x, p.y),
          r,
          Paint()..color = Color.fromRGBO(255, 196, 72, alpha),
        );
      } else {
        // Smooth fade-in then long gentle fade-out
        final fadeIn = (t / 0.18).clamp(0.0, 1.0);
        final fadeOut = (1.0 - t) * (1.0 - t);
        final alpha = fadeIn * fadeOut * 0.44;
        if (alpha <= 0.01) continue;
        final center = Offset(p.x, p.y);
        canvas.drawCircle(
          center,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [
                Color.fromRGBO(248, 244, 236, alpha),
                Color.fromRGBO(228, 222, 212, alpha * 0.45),
                Color.fromRGBO(220, 214, 204, 0.0),
              ],
              stops: const [0.0, 0.55, 1.0],
            ).createShader(Rect.fromCircle(center: center, radius: r)),
        );
      }
    }
  }
}

/// 3. Kovan Arıları — Golden striped bees buzzing in organic Lissajous loops
///    around the village apiary hives.
class _BeeAgent {
  final double offsetX;
  final double offsetY;
  final double radiusX;
  final double radiusY;
  final double speedX;
  final double speedY;
  final double phase;
  final double size;

  const _BeeAgent({
    required this.offsetX,
    required this.offsetY,
    required this.radiusX,
    required this.radiusY,
    required this.speedX,
    required this.speedY,
    required this.phase,
    required this.size,
  });
}

class ApiaryBeesComponent extends PositionComponent {
  final GameState gameState;
  double _time = 0.0;
  late final List<_BeeAgent> _bees;

  ApiaryBeesComponent({required this.gameState})
      : super(
          position: Vector2(1024, 554),
          size: Vector2(416, 234),
          priority: 690,
        ) {
    final rng = Random(4407);
    _bees = List.generate(11, (i) {
      return _BeeAgent(
        offsetX: 165.0 + (rng.nextDouble() - 0.5) * 145.0,
        offsetY: 112.0 + (rng.nextDouble() - 0.5) * 72.0,
        radiusX: 18.0 + rng.nextDouble() * 34.0,
        radiusY: 10.0 + rng.nextDouble() * 20.0,
        speedX: 1.5 + rng.nextDouble() * 1.6,
        speedY: 2.2 + rng.nextDouble() * 2.1,
        phase: rng.nextDouble() * pi * 2,
        size: 3.0 + (i % 3) * 0.55,
      );
    });
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final lv = gameState.buildingLevel(BuildingType.apiary);
    final isReady = gameState.apiarySlot.status == ProdStatus.ready;
    final isWorking = gameState.apiarySlot.status == ProdStatus.working;
    final activeCount = (6 + lv + (isReady || isWorking ? 2 : 0)).clamp(6, _bees.length);
    final speedBoost = isWorking ? 1.25 : 1.0;

    final bodyPaint = Paint()..color = const Color(0xFFFFC928);
    final stripePaint = Paint()
      ..color = const Color(0xFF2B1B0A)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < activeCount; i++) {
      final b = _bees[i];
      final t = _time * speedBoost;
      final bx = b.offsetX + sin(t * b.speedX + b.phase) * b.radiusX;
      final by = b.offsetY + sin(t * b.speedY + b.phase * 1.7) * b.radiusY;
      final vx = cos(t * b.speedX + b.phase) * b.radiusX * b.speedX;
      final facingLeft = vx < 0;

      canvas.save();
      canvas.translate(bx, by);
      if (facingLeft) canvas.scale(-1.0, 1.0);

      // Rapidly fluttering translucent wings
      final wingLift = sin(_time * 52.0 + i * 1.9) * 2.4;
      final wingPaint = Paint()..color = const Color(0xBBFFFFFF);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-0.8, -b.size * 0.8 - wingLift * 0.4), width: b.size * 1.1, height: b.size * 0.85),
        wingPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(1.0, -b.size * 0.7 + wingLift * 0.4), width: b.size * 0.95, height: b.size * 0.75),
        wingPaint,
      );

      // Golden bee body + dark stripe
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: b.size * 1.9, height: b.size * 1.25),
        bodyPaint,
      );
      canvas.drawLine(Offset(-0.4, -b.size * 0.55), Offset(-0.4, b.size * 0.55), stripePaint);
      canvas.drawLine(Offset(1.3, -b.size * 0.45), Offset(1.3, b.size * 0.45), stripePaint);

      // Subtle golden pollen shimmer when honey is ready
      if (isReady && (i % 2 == 0)) {
        final glow = 0.25 + 0.25 * sin(_time * 6.0 + i);
        canvas.drawCircle(
          Offset.zero,
          b.size * 2.1,
          Paint()..color = Color.fromRGBO(255, 224, 96, glow),
        );
      }
      canvas.restore();
    }
  }
}

/// 4. Uçan Kuşlar — Peaceful gliding & flapping bird flocks soaring across the
///    village sky with subtle isometric ground shadows.
class _BirdAgent {
  double x;
  double y;
  double speedX;
  double speedY;
  double scale;
  double flapPhase;
  double flapSpeed;
  double altitude;

  _BirdAgent({
    required this.x,
    required this.y,
    required this.speedX,
    required this.speedY,
    required this.scale,
    required this.flapPhase,
    required this.flapSpeed,
    required this.altitude,
  });
}

class SkyBirdsComponent extends PositionComponent {
  final Random _rng = Random(7711);
  final List<_BirdAgent> _birds = [];
  double _time = 0.0;

  SkyBirdsComponent() : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 1500) {
    // Flock 1 (gliding right across upper village)
    _spawnFlock(startX: 180, startY: 135, goingRight: true, count: 3);
    // Flock 2 (gliding left across lower-mid sky)
    _spawnFlock(startX: 1180, startY: 295, goingRight: false, count: 2);
  }

  void _spawnFlock({
    required double startX,
    required double startY,
    required bool goingRight,
    required int count,
  }) {
    final baseSpeed = (goingRight ? 1.0 : -1.0) * (38.0 + _rng.nextDouble() * 20.0);
    final driftY = (_rng.nextDouble() - 0.5) * 10.0;
    for (int i = 0; i < count; i++) {
      _birds.add(_BirdAgent(
        x: startX - (goingRight ? 1 : -1) * i * (26.0 + _rng.nextDouble() * 14.0),
        y: startY + (i.isEven ? -1 : 1) * (i * 12.0 + _rng.nextDouble() * 8.0),
        speedX: baseSpeed * (0.94 + _rng.nextDouble() * 0.12),
        speedY: driftY + (_rng.nextDouble() - 0.5) * 3.0,
        scale: 0.78 + _rng.nextDouble() * 0.36,
        flapPhase: _rng.nextDouble() * pi * 2,
        flapSpeed: 5.5 + _rng.nextDouble() * 2.0,
        altitude: 95.0 + _rng.nextDouble() * 45.0,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    for (final b in _birds) {
      b.x += b.speedX * dt;
      b.y += (b.speedY + sin(_time * 1.1 + b.flapPhase) * 6.0) * dt;

      // Wrap seamlessly across sky boundaries
      if (b.speedX > 0 && b.x > 1540) {
        b.x = -90 - _rng.nextDouble() * 140;
        b.y = 75 + _rng.nextDouble() * 340;
      } else if (b.speedX < 0 && b.x < -100) {
        b.x = 1530 + _rng.nextDouble() * 140;
        b.y = 95 + _rng.nextDouble() * 360;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    for (final b in _birds) {
      // Periodic flap-flap-glide cadence
      final cycle = (_time * 0.6 + b.flapPhase) % 2.4;
      final flap = cycle < 1.35 ? sin(_time * b.flapSpeed + b.flapPhase) : -0.18;
      final wingSpan = 11.5 * b.scale;
      final wingTipY = flap * 6.5 * b.scale;
      final goingLeft = b.speedX < 0;

      // Soft isometric ground shadow far below the bird
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(b.x + 18, b.y + b.altitude),
          width: 14.0 * b.scale,
          height: 5.5 * b.scale,
        ),
        Paint()..color = const Color(0x1E120A04),
      );

      canvas.save();
      canvas.translate(b.x, b.y);
      if (goingLeft) canvas.scale(-1.0, 1.0);

      final wingPath = Path()
        ..moveTo(-wingSpan, wingTipY)
        ..quadraticBezierTo(-wingSpan * 0.45, -3.8 * b.scale + wingTipY * 0.3, 0, 0)
        ..quadraticBezierTo(wingSpan * 0.45, -3.8 * b.scale + wingTipY * 0.3, wingSpan, wingTipY);

      // Subtle warm sunlight rim on upper edge + dark crisp silhouette
      canvas.drawPath(
        wingPath,
        Paint()
          ..color = const Color(0xD82B1F16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * b.scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawCircle(
        Offset(1.5 * b.scale, 0.3 * b.scale),
        1.7 * b.scale,
        Paint()..color = const Color(0xE02B1F16),
      );
      canvas.restore();
    }
  }
}

/// 5. Hasat Parıltıları — Shimmering 4-point golden star sparkles over every
///    production zone that is ready to harvest, plus celebratory radial bursts
///    whenever the player harvests or collects a reward!
class _SparkleBurstParticle {
  double x;
  double y;
  double vx;
  double vy;
  double age;
  double lifetime;
  double size;
  Color color;

  _SparkleBurstParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.age,
    required this.lifetime,
    required this.size,
    required this.color,
  });
}

class HarvestSparklesComponent extends PositionComponent {
  final GameState gameState;
  final Random _rng = Random(9901);
  final List<_SparkleBurstParticle> _bursts = [];
  final Map<BuildingType, DateTime?> _seenEmptying = {};
  double _time = 0.0;

  static const Map<BuildingType, Rect> _zoneSparkleBounds = {
    BuildingType.farm: Rect.fromLTWH(95, 245, 310, 145),
    BuildingType.mine: Rect.fromLTWH(965, 140, 290, 130),
    BuildingType.wood: Rect.fromLTWH(1070, 275, 270, 135),
    BuildingType.apiary: Rect.fromLTWH(1100, 610, 260, 120),
  };

  HarvestSparklesComponent({required this.gameState})
      : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 900);

  /// Spawns a celebratory golden/emerald sparkle burst at [worldPos].
  void triggerBurst(Vector2 worldPos, {int count = 16}) {
    const palette = [
      Color(0xFFFFE97F),
      Color(0xFFFFC93C),
      Color(0xFFFFF8D6),
      Color(0xFF7CF2A5),
    ];
    for (int i = 0; i < count; i++) {
      final angle = (i / count) * pi * 2 + (_rng.nextDouble() - 0.5) * 0.4;
      final speed = 38.0 + _rng.nextDouble() * 78.0;
      _bursts.add(_SparkleBurstParticle(
        x: worldPos.x + (_rng.nextDouble() - 0.5) * 28.0,
        y: worldPos.y + (_rng.nextDouble() - 0.5) * 20.0,
        vx: cos(angle) * speed,
        vy: sin(angle) * speed - 42.0,
        age: 0.0,
        lifetime: 0.75 + _rng.nextDouble() * 0.55,
        size: 5.0 + _rng.nextDouble() * 6.0,
        color: palette[i % palette.length],
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    // Auto-detect fresh harvest wipe transitions on any production building
    for (final entry in _zoneSparkleBounds.entries) {
      final b = entry.key;
      final until = gameState.emptyingUntil[b];
      if (until != null && until != _seenEmptying[b]) {
        _seenEmptying[b] = until;
        final c = entry.value.center;
        triggerBurst(Vector2(c.dx, c.dy), count: 18);
      }
    }

    for (int i = _bursts.length - 1; i >= 0; i--) {
      final p = _bursts[i];
      p.age += dt;
      if (p.age >= p.lifetime) {
        _bursts.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 65.0 * dt; // gentle gravity arc
      p.vx *= 0.97;
    }
  }

  @override
  void render(Canvas canvas) {
    // 1. Ambient twinkling stars on every ready-to-harvest zone
    _renderZoneReadySparkles(canvas, BuildingType.farm, gameState.farmSlot);
    _renderZoneReadySparkles(canvas, BuildingType.mine, gameState.mineSlot);
    _renderZoneReadySparkles(canvas, BuildingType.wood, gameState.woodSlot);
    _renderZoneReadySparkles(canvas, BuildingType.apiary, gameState.apiarySlot);

    // 2. Celebratory harvest bursts
    for (final p in _bursts) {
      final t = (p.age / p.lifetime).clamp(0.0, 1.0);
      final alpha = (1.0 - t * t).clamp(0.0, 1.0);
      final r = p.size * (1.0 - t * 0.45);
      _drawFourPointStar(canvas, Offset(p.x, p.y), r, p.color.withValues(alpha: alpha));
    }
  }

  void _renderZoneReadySparkles(Canvas canvas, BuildingType b, ProductionSlot slot) {
    if (slot.status != ProdStatus.ready) return;
    final rect = _zoneSparkleBounds[b];
    if (rect == null) return;

    const sparkleCount = 6;
    final seedBase = b.index * 37;
    for (int i = 0; i < sparkleCount; i++) {
      final phase = _time * (1.8 + (i % 3) * 0.45) + i * 1.15 + seedBase;
      final pulse = (sin(phase) + 1.0) * 0.5; // 0..1
      if (pulse < 0.25) continue;

      final normX = ((i * 0.29 + 0.13 + (seedBase % 7) * 0.05) % 0.84) + 0.08;
      final normY = ((i * 0.41 + 0.19) % 0.78) + 0.11;
      final floatY = -((phase * 0.35) % 1.0) * 18.0;
      final center = Offset(
        rect.left + rect.width * normX,
        rect.top + rect.height * normY + floatY,
      );

      final intensity = ((pulse - 0.25) / 0.75).clamp(0.0, 1.0);
      final starSize = (4.5 + (i % 3) * 2.2) * (0.65 + intensity * 0.55);

      // Soft warm halo
      canvas.drawCircle(
        center,
        starSize * 1.5,
        Paint()..color = Color.fromRGBO(255, 224, 102, intensity * 0.28),
      );
      _drawFourPointStar(
        canvas,
        center,
        starSize,
        Color.fromRGBO(255, 248, 200, intensity * 0.95),
      );
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset center, double radius, Color color) {
    final inner = radius * 0.24;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + inner, center.dy - inner)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + inner, center.dy + inner)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - inner, center.dy + inner)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - inner, center.dy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }
}

/// 6. İnşaat Unsurları — Live animated scaffolding, rising sawdust/stone dust,
///    rhythmic hammer sparks, and world-space radial progress ring over any
///    building currently under construction (all 3 exile regions!).
class ConstructionEffectsComponent extends PositionComponent {
  final GameState gameState;
  double _time = 0.0;

  static const Map<BuildingType, Offset> _buildingCenters = {
    BuildingType.farm: Offset(256, 325),
    BuildingType.houses: Offset(684, 185),
    BuildingType.mine: Offset(1120, 220),
    BuildingType.wood: Offset(1216, 345),
    BuildingType.market: Offset(192, 495),
    BuildingType.depot: Offset(792, 600),
    BuildingType.apiary: Offset(1232, 670),
  };

  ConstructionEffectsComponent({required this.gameState})
      : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 860);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (gameState.constructions.isEmpty) return;
    final now = DateTime.now();

    for (final c in gameState.constructions) {
      final center = _buildingCenters[c.building];
      if (center == null) continue;
      final prog = c.progress(now);

      // 1. Timber scaffolding frame outline
      final scaffoldRect = Rect.fromCenter(center: center, width: 126, height: 74);
      final beamPaint = Paint()
        ..color = const Color(0xBB8D5A2B)
        ..strokeWidth = 3.2
        ..style = PaintingStyle.stroke;
      canvas.drawRect(scaffoldRect, beamPaint);
      // Cross braces
      canvas.drawLine(scaffoldRect.topLeft, scaffoldRect.bottomRight,
          beamPaint..strokeWidth = 1.6);
      canvas.drawLine(scaffoldRect.topRight, scaffoldRect.bottomLeft, beamPaint);

      // 2. Rising construction dust puffs
      for (int i = 0; i < 4; i++) {
        final phase = (_time * 0.9 + i * 0.25) % 1.0;
        final dx = center.dx + sin(i * 2.1 + _time) * 38.0;
        final dy = center.dy + 26.0 - phase * 42.0;
        canvas.drawCircle(
          Offset(dx, dy),
          8.0 + phase * 14.0,
          Paint()..color = Color.fromRGBO(228, 206, 174, (1.0 - phase) * 0.34),
        );
      }

      // 3. Rhythmic golden hammer sparks
      final strike = (_time * 2.6) % 1.0;
      if (strike < 0.45) {
        final f = strike / 0.45;
        for (int s = 0; s < 5; s++) {
          final ang = -pi * 0.9 + (s / 4.0) * pi * 0.8;
          final r = f * 24.0;
          canvas.drawCircle(
            Offset(center.dx + cos(ang) * r, center.dy - 12.0 + sin(ang) * r),
            2.5 * (1.0 - f),
            Paint()..color = Color.fromRGBO(255, 224, 112, (1.0 - f) * 0.95),
          );
        }
      }

      // 4. World-space radial progress medallion
      final ringCenter = Offset(center.dx, center.dy - 48);
      canvas.drawCircle(ringCenter, 17, Paint()..color = const Color(0xDD1C0F08));
      canvas.drawCircle(
        ringCenter,
        15,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..color = const Color(0x44FFFFFF),
      );
      canvas.drawArc(
        Rect.fromCircle(center: ringCenter, radius: 15),
        -pi / 2,
        pi * 2 * prog.clamp(0.05, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF62E693),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '${(prog * 100).round()}%',
          style: const TextStyle(
            color: Color(0xFFFFF3DC),
            fontSize: 9.0,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(ringCenter.dx - tp.width * 0.5, ringCenter.dy - tp.height * 0.5));
    }
  }
}

/// 7. Fırın Ocağı Parıltısı & Ekmek Buharı — Warm hearth glow and rising aroma
///    wisps on the Village Market/Bakery whenever Ahıska Kitchen is crafting!
class BakeryOvenAuraComponent extends PositionComponent {
  final GameState gameState;
  double _time = 0.0;

  BakeryOvenAuraComponent({required this.gameState})
      : super(position: Vector2(188, 488), size: Vector2(120, 120), anchor: Anchor.center, priority: 496);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (gameState.activeCraft == null) return;
    final flick = 0.84 + sin(_time * 8.5) * 0.16;
    final center = Offset(size.x * 0.5, size.y * 0.58);

    // Warm golden-orange bakery oven glow
    canvas.drawCircle(
      center,
      46 * flick,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x55FFAE36), Color(0x00FF7B00)],
        ).createShader(Rect.fromCircle(center: center, radius: 46 * flick)),
    );

    // Rising fresh-bread aroma steam waves
    for (int i = 0; i < 3; i++) {
      final p = (_time * 0.7 + i * 0.33) % 1.0;
      final sx = center.dx + (i - 1) * 14.0 + sin(_time * 3.0 + i) * 5.0;
      final sy = center.dy - 14.0 - p * 44.0;
      canvas.drawCircle(
        Offset(sx, sy),
        4.0 + p * 8.0,
        Paint()..color = Color.fromRGBO(255, 244, 214, (1.0 - p) * 0.42),
      );
    }
  }
}

/// 8. Zemin Dokunma Dalgası — Tactile golden ripple ring when tapping ground to walk.
class GroundTapRippleComponent extends PositionComponent {
  double _elapsed = 0.0;
  static const double _duration = 0.55;

  GroundTapRippleComponent({required Vector2 worldPos})
      : super(position: worldPos, priority: 35);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final t = (_elapsed / _duration).clamp(0.0, 1.0);
    final alpha = (1.0 - t) * 0.85;
    final rx = 8.0 + t * 28.0;
    final ry = 4.0 + t * 13.0;
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * (1.0 - t * 0.5)
        ..color = Color.fromRGBO(255, 224, 122, alpha),
    );
  }
}

/// 9. Atmosferik Gün Işığı — Gentle golden-hour sunbeams & warm ambient glow
///    giving the entire 1440x810 isometric village rich cinematic depth.
class AtmosphericSunbeamComponent extends PositionComponent {
  double _time = 0.0;

  AtmosphericSunbeamComponent()
      : super(position: Vector2.zero(), size: Vector2(1440, 810), priority: 1450);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final sway = sin(_time * 0.35) * 18.0;
    // Soft diagonal warm morning/golden-hour sunbeams from top-left
    for (int i = 0; i < 3; i++) {
      final bx = 180.0 + i * 390.0 + sway;
      final path = Path()
        ..moveTo(bx, 0)
        ..lineTo(bx + 145, 0)
        ..lineTo(bx + 365, 810)
        ..lineTo(bx + 170, 810)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x14FFE6A8),
              Color(0x08FFD97D),
              Color(0x00FFD97D),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 1440, 810)),
      );
    }
  }
}

