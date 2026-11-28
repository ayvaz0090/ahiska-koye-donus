import 'dart:math';
import 'dart:ui' as ui;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../state/game_state.dart';
import 'asset_cache.dart';

/// Shared pill badge painter used by buildings, truck, dock, and character components.
void paintWorldPill(
  Canvas canvas,
  Offset center,
  String text, {
  double progress = -1,
  bool highlight = false,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        color: Color(0xFFFFF8EB),
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = tp.width + 22;
  final h = progress >= 0 ? 30.0 : 24.0;
  final rect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: center, width: w, height: h),
    const Radius.circular(12),
  );
  canvas.drawRRect(
    rect,
    Paint()..color = highlight ? const Color(0xEEB87610) : const Color(0xD81A0E06),
  );
  canvas.drawRRect(
    rect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlight ? 2.0 : 1.2
      ..color = highlight ? const Color(0xFFFFE88C) : const Color(0x99F6CA5D),
  );
  tp.paint(
    canvas,
    Offset(center.dx - tp.width * 0.5, center.dy - (progress >= 0 ? 12.0 : tp.height * 0.5)),
  );
  if (progress >= 0) {
    final bw = w - 16;
    final bx = center.dx - bw * 0.5;
    final by = center.dy + 6.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw, 4.5), const Radius.circular(2.5)),
      Paint()..color = const Color(0x70000000),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, by, bw * progress.clamp(0.06, 1.0), 4.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = const Color(0xFF62E693),
    );
  }
}

void paintImageRect(Canvas canvas, ui.Image? im, Rect dst, {double alpha = 1.0, BlendMode? blend}) {
  if (im == null || alpha <= 0.01) return;
  final src = Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble());
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (alpha < 0.999) {
    paint.color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
  }
  if (blend != null) paint.blendMode = blend;
  canvas.drawImageRect(im, src, dst, paint);
}

/// Self-contained Flame PositionComponent for each of the 7 village buildings.
/// Lives in exact 1440x810 world coordinates so hitboxes & badges NEVER drift across devices!
class BuildingZoneComponent extends PositionComponent with TapCallbacks {
  final BuildingType building;
  final GameState gameState;
  final VillageAssetCache assets;
  final Offset badgeOffset;
  final void Function(BuildingType b, Vector2 walkTarget) onTapped;

  double _time = 0.0;
  double _tapPulse = 0.0;

  BuildingZoneComponent({
    required this.building,
    required this.gameState,
    required this.assets,
    required Vector2 position,
    required Vector2 size,
    required this.badgeOffset,
    required this.onTapped,
    int priority = 10,
  }) : super(position: position, size: size, priority: priority);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (_tapPulse > 0) {
      _tapPulse = max(0.0, _tapPulse - dt * 5.0);
    }
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    final cx = size.x * 0.5;
    final cy = size.y * 0.52;
    final rx = size.x * 0.34;
    final ry = size.y * 0.36;
    final dx = (point.x - cx) / rx;
    final dy = (point.y - cy) / ry;
    return (dx * dx + dy * dy) <= 1.0;
  }

  @override
  void onTapUp(TapUpEvent event) {
    _tapPulse = 1.0;
    final walkX = (position.x + size.x * 0.5 + (position.x < 720 ? 75 : -75)).clamp(110.0, 1330.0);
    final walkY = (position.y + size.y * 0.62).clamp(180.0, 720.0);
    onTapped(building, Vector2(walkX, walkY));
  }

  double _emptyRemain(DateTime now) {
    final end = gameState.emptyingUntil[building];
    if (end == null || !now.isBefore(end)) return 0.0;
    return (end.difference(now).inMilliseconds / 900.0).clamp(0.0, 1.0);
  }

  void _drawFull(Canvas canvas, String key) {
    paintImageRect(canvas, assets.get(key), Rect.fromLTWH(0, 0, size.x, size.y));
  }

  void _drawWipe(Canvas canvas, String key, double remainFrac) {
    if (remainFrac <= 0.01) return;
    final im = assets.get(key);
    if (im == null) return;
    final cutX = size.x * (1.0 - remainFrac);
    canvas.save();
    final path = Path()
      ..moveTo(cutX, 0)
      ..lineTo(size.x, 0)
      ..lineTo(size.x, size.y)
      ..lineTo(cutX - size.x * 0.14, size.y)
      ..close();
    canvas.clipPath(path);
    paintImageRect(canvas, im, Rect.fromLTWH(0, 0, size.x, size.y));
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    final now = DateTime.now();
    final underConst = gameState.constructions.any((c) => c.building == building);
    final lv = gameState.buildingLevel(building);
    final mow = _emptyRemain(now);

    if (gameState.region != ExileRegion.kazakistan) {
      // Full interactive animations & visual feedback for Özbekistan & Kırgızistan too!
      _renderNonKazakhstanOverlays(canvas, lv, underConst);
      _renderBadgeOnly(canvas, now);
      return;
    }

    // Subtle tap bounce feedback
    if (_tapPulse > 0) {
      final s = 1.0 + sin(_tapPulse * pi) * 0.025;
      canvas.save();
      canvas.translate(size.x * 0.5, size.y * 0.5);
      canvas.scale(s, s);
      canvas.translate(-size.x * 0.5, -size.y * 0.5);
    }

    switch (building) {
      case BuildingType.farm:
        final prog = gameState.farmSlot.progress(now);
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_farm_build');
        } else if (lv == 1) {
          _drawFull(canvas, 'patch_kaz_farm_lv1');
          if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_farm_lv1_ready', mow);
          } else if (prog >= 0.99) {
            _drawFull(canvas, 'patch_kaz_farm_lv1_ready');
          }
        } else if (lv == 2) {
          _drawFull(canvas, 'patch_kaz_farm_lv2');
          if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_farm_lv2_ready', mow);
          } else if (prog >= 0.99) {
            _drawFull(canvas, 'patch_kaz_farm_lv2_ready');
          }
        } else if (lv == 3) {
          if (mow > 0) {
            _drawFull(canvas, 'patch_kaz_farm_empty');
            _drawWipe(canvas, 'patch_kaz_farm_golden', mow);
          } else if (prog <= 0.01) {
            _drawFull(canvas, 'patch_kaz_farm_empty');
          } else if (prog < 0.35) {
            _drawFull(canvas, 'patch_kaz_farm_s2_sprouts');
          } else if (prog < 0.72) {
            // Base map leafy sprouts
          } else if (prog < 0.99) {
            _drawFull(canvas, 'patch_kaz_farm_s4_ripening');
          } else {
            _drawFull(canvas, 'patch_kaz_farm_golden');
          }
        } else {
          _drawFull(canvas, 'patch_kaz_farm_lv5_empty');
          if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_farm_lv5_ready', mow);
          } else if (prog >= 0.99) {
            _drawFull(canvas, 'patch_kaz_farm_lv5_ready');
          }
        }
        break;

      case BuildingType.houses:
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_houses_build');
        } else if (lv >= 5) {
          _drawFull(canvas, 'patch_kaz_house_lv5');
        } else if (lv >= 3) {
          _drawFull(canvas, 'patch_kaz_house_lv3');
        }
        break;

      case BuildingType.depot:
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_depot_build');
        } else if (lv >= 5) {
          _drawFull(canvas, 'patch_kaz_depot_lv5');
        } else if (lv >= 3) {
          _drawFull(canvas, 'patch_kaz_depot_lv3');
        }
        break;

      case BuildingType.market:
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_market_build');
        } else if (lv >= 3) {
          _drawFull(canvas, 'patch_kaz_market_lv5');
        }
        break;

      case BuildingType.mine:
        final st = gameState.mineSlot.status;
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_mine_build');
        } else if (st == ProdStatus.working) {
          _drawFull(canvas, lv >= 4 ? 'patch_kaz_mine_lv5_nocart' : 'patch_kaz_mine_lv1_nocart');
          final phase = (_time * 0.36) % 1.0;
          String? cartKey;
          double railPos = 0.0, vis = 1.0;
          if (phase < 0.44) {
            final f = phase / 0.44;
            railPos = 1.0 - f;
            cartKey = 'minecart_empty_3d';
            vis = min(1.0, (1.0 - f) * 5.0);
          } else if (phase > 0.56) {
            final f = (phase - 0.56) / 0.44;
            railPos = f;
            cartKey = 'minecart_3d';
            vis = min(1.0, f * 5.0);
          }
          if (cartKey != null) {
            final im = assets.get(cartKey);
            if (im != null) {
              final cx = 268.0 - railPos * 141.0;
              final cy = 124.0 + railPos * 66.0;
              final cw = 48.0 * (0.86 + railPos * 0.16);
              final ch = cw * (im.height / im.width);
              paintImageRect(canvas, im, Rect.fromLTWH(cx - cw * 0.5, cy - ch * 0.52, cw, ch), alpha: vis);
            }
          }
        } else if (lv == 1) {
          _drawFull(canvas, 'patch_kaz_mine_lv1');
        } else if (lv == 2) {
          _drawFull(canvas, 'patch_kaz_mine_lv2');
        } else if (lv == 3) {
          _drawFull(canvas, 'patch_kaz_mine_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_mine_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_mine_ready', mow);
          }
        } else {
          _drawFull(canvas, 'patch_kaz_mine_lv5_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_mine_lv5_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_mine_lv5_ready', mow);
          }
        }
        break;

      case BuildingType.wood:
        final st = gameState.woodSlot.status;
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_wood_build');
        } else if (lv == 1) {
          _drawFull(canvas, st == ProdStatus.working ? 'patch_kaz_wood_lv1_noaxe' : 'patch_kaz_wood_lv1');
        } else if (lv == 2) {
          _drawFull(canvas, 'patch_kaz_wood_lv2');
        } else if (lv == 3) {
          _drawFull(canvas, 'patch_kaz_wood_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_wood_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_wood_ready', mow);
          }
        } else {
          _drawFull(canvas, 'patch_kaz_wood_lv5_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_wood_lv5_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_wood_lv5_ready', mow);
          }
        }
        if (st == ProdStatus.working && !underConst) {
          final idx = (_time * 7.5).floor() % 10;
          final im = assets.get('woodchop10_$idx');
          if (im != null) {
            final wx = lv == 1 ? 272.0 : 249.0;
            final wy = lv == 1 ? 132.0 : 135.0;
            const ww = 72.0;
            final wh = ww * (im.height / im.width);
            paintImageRect(canvas, im, Rect.fromLTWH(wx - ww * 0.5, wy - wh * 0.58, ww, wh));
          }
        }
        break;

      case BuildingType.apiary:
        final st = gameState.apiarySlot.status;
        if (underConst) {
          _drawFull(canvas, 'patch_kaz_apiary_build');
        } else if (lv == 1) {
          _drawFull(canvas, 'patch_kaz_apiary_lv1');
        } else if (lv == 2) {
          _drawFull(canvas, 'patch_kaz_apiary_lv2');
        } else if (lv == 3) {
          _drawFull(canvas, 'patch_kaz_apiary_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_apiary_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_apiary_ready', mow);
          }
        } else {
          _drawFull(canvas, 'patch_kaz_apiary_lv5_empty');
          if (st == ProdStatus.ready) {
            _drawFull(canvas, 'patch_kaz_apiary_lv5_ready');
          } else if (mow > 0) {
            _drawWipe(canvas, 'patch_kaz_apiary_lv5_ready', mow);
          }
        }
        break;
    }

    if (_tapPulse > 0) canvas.restore();
    _renderBadgeOnly(canvas, now);
  }

  void _renderNonKazakhstanOverlays(Canvas canvas, int lv, bool underConst) {
    if (underConst) return;
    final center = Offset(size.x * 0.5, size.y * 0.54);
    final slot = switch (building) {
      BuildingType.farm => gameState.farmSlot,
      BuildingType.wood => gameState.woodSlot,
      BuildingType.mine => gameState.mineSlot,
      BuildingType.apiary => gameState.apiarySlot,
      _ => null,
    };

    if (slot != null && slot.status == ProdStatus.ready) {
      final pulse = 0.78 + sin(_time * 3.4) * 0.22;
      canvas.drawOval(
        Rect.fromCenter(center: center, width: size.x * 0.42 * pulse, height: size.y * 0.34 * pulse),
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x44FFE07D), Color(0x00FFE07D)],
          ).createShader(
            Rect.fromCenter(center: center, width: size.x * 0.46, height: size.y * 0.38),
          ),
      );
    }

    if (building == BuildingType.wood && gameState.woodSlot.status == ProdStatus.working) {
      final idx = (_time * 7.5).floor() % 10;
      final im = assets.get('woodchop10_$idx');
      if (im != null) {
        const ww = 72.0;
        final wh = ww * (im.height / im.width);
        paintImageRect(canvas, im, Rect.fromLTWH(center.dx - ww * 0.5, center.dy - wh * 0.58, ww, wh));
      }
    } else if (building == BuildingType.mine && gameState.mineSlot.status == ProdStatus.working) {
      final phase = (_time * 0.36) % 1.0;
      final railPos = phase < 0.5 ? (1.0 - phase * 2.0) : (phase - 0.5) * 2.0;
      final im = assets.get(phase < 0.5 ? 'minecart_empty_3d' : 'minecart_3d');
      if (im != null) {
        final cx = center.dx + 40.0 - railPos * 90.0;
        final cy = center.dy - 15.0 + railPos * 42.0;
        const cw = 46.0;
        final ch = cw * (im.height / im.width);
        paintImageRect(canvas, im, Rect.fromLTWH(cx - cw * 0.5, cy - ch * 0.52, cw, ch));
      }
    }
  }

  void _renderBadgeOnly(Canvas canvas, DateTime now) {
    final lv = gameState.buildingLevel(building);
    final slot = switch (building) {
      BuildingType.farm => gameState.farmSlot,
      BuildingType.wood => gameState.woodSlot,
      BuildingType.mine => gameState.mineSlot,
      BuildingType.apiary => gameState.apiarySlot,
      _ => null,
    };
    final activeC = gameState.constructions.where((c) => c.building == building).firstOrNull;
    final progress = activeC != null
        ? activeC.progress(now)
        : (slot != null && slot.status == ProdStatus.working ? slot.progress(now) : -1.0);
    final highlight = slot != null && slot.status == ProdStatus.ready;
    final label = activeC != null
        ? '🏗️ Sv.${activeC.targetLevel}'
        : '${building.icon} Sv.$lv';
    paintWorldPill(canvas, badgeOffset, label, progress: progress, highlight: highlight);
  }
}
