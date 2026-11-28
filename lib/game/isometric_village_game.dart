import 'dart:math';
import 'dart:ui' as ui;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../state/game_state.dart';

class ZoneHit {
  final String key;
  final double u;
  final double v;
  final double radius;
  const ZoneHit(this.key, this.u, this.v, this.radius);
}

/// Real Flame isometric 3D diorama engine for Ahıska: Köye Dönüş.
class IsometricVillageGame extends FlameGame with TapCallbacks, ScaleDetector {
  final GameState gameState;
  final void Function(String zoneKey) onZoneTapped;
  final VoidCallback onCharacterTapped;

  double _time = 0.0;
  double _zoom = 1.04;
  double _zoomStart = 1.04;
  Offset _pan = Offset.zero;

  final Map<String, ui.Image> _imgs = {};

  static const List<ZoneHit> _kazZones = [
    ZoneHit('farm', 0.175, 0.365, 0.095),
    ZoneHit('houses', 0.485, 0.215, 0.082),
    ZoneHit('mine', 0.765, 0.245, 0.085),
    ZoneHit('wood', 0.845, 0.445, 0.085),
    ZoneHit('apiary', 0.875, 0.815, 0.085),
    ZoneHit('depot', 0.560, 0.725, 0.072),
    ZoneHit('truck', 0.468, 0.892, 0.068),
    ZoneHit('market', 0.135, 0.615, 0.068),
    ZoneHit('fishing', 0.185, 0.855, 0.058),
    ZoneHit('fire', 0.502, 0.495, 0.050),
  ];

  IsometricVillageGame({
    required this.gameState,
    required this.onZoneTapped,
    required this.onCharacterTapped,
  });

  @override
  Color backgroundColor() => const Color(0xFF120905);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    images.prefix = '';
    await _preloadEssentialAssets();
  }

  Future<void> _loadImg(String key) async {
    if (_imgs.containsKey(key)) return;
    try {
      final im = await images.load('assets/pixar3d/$key.webp');
      _imgs[key] = im;
    } catch (_) {
      // Gracefully skip optional assets if absent
    }
  }

  Future<void> _preloadEssentialAssets() async {
    final keys = <String>[
      'map_kazakistan',
      'map_ozbekistan',
      'map_kirgizistan',
      'patch_kaz_farm_lv1',
      'patch_kaz_farm_lv1_ready',
      'patch_kaz_farm_lv2',
      'patch_kaz_farm_lv2_ready',
      'patch_kaz_farm_empty',
      'patch_kaz_farm_s2_sprouts',
      'patch_kaz_farm_s4_ripening',
      'patch_kaz_farm_golden',
      'patch_kaz_farm_lv5_empty',
      'patch_kaz_farm_lv5_ready',
      'patch_kaz_farm_build',
      'patch_kaz_wood_lv1',
      'patch_kaz_wood_lv1_noaxe',
      'patch_kaz_wood_lv2',
      'patch_kaz_wood_empty',
      'patch_kaz_wood_ready',
      'patch_kaz_wood_lv5_empty',
      'patch_kaz_wood_lv5_ready',
      'patch_kaz_wood_build',
      'patch_kaz_mine_lv1',
      'patch_kaz_mine_lv1_nocart',
      'patch_kaz_mine_lv2',
      'patch_kaz_mine_empty',
      'patch_kaz_mine_ready',
      'patch_kaz_mine_lv5_empty',
      'patch_kaz_mine_lv5_nocart',
      'patch_kaz_mine_lv5_ready',
      'patch_kaz_mine_build',
      'patch_kaz_apiary_lv1',
      'patch_kaz_apiary_lv2',
      'patch_kaz_apiary_empty',
      'patch_kaz_apiary_ready',
      'patch_kaz_apiary_lv5_empty',
      'patch_kaz_apiary_lv5_ready',
      'patch_kaz_apiary_build',
      'patch_kaz_house_lv3',
      'patch_kaz_house_lv5',
      'patch_kaz_houses_build',
      'patch_kaz_plaza_lv3',
      'patch_kaz_plaza_lv5',
      'patch_kaz_depot_lv3',
      'patch_kaz_depot_lv5',
      'patch_kaz_depot_build',
      'patch_kaz_market_lv5',
      'patch_kaz_market_build',
      'patch_kaz_fishing_dock',
      'minecart_3d',
      'minecart_empty_3d',
      'fish_3d',
      'char_m_mid',
      'char_m_royal',
      'char_f_mid',
      'char_f_royal',
      for (int i = 0; i < 10; i++) 'fire10_$i',
      for (int i = 0; i < 10; i++) 'truck10_$i',
      for (int i = 0; i < 10; i++) 'woodchop10_$i',
      for (int i = 0; i < 10; i++) 'tea_m_$i',
      for (int i = 0; i < 10; i++) 'tea_f_$i',
      for (int i = 0; i < 20; i++) 'r3d_m_$i',
      for (int i = 0; i < 20; i++) 'r3d_f_$i',
    ];
    await Future.wait(keys.map(_loadImg));
  }

  Rect _mapRect() {
    final w = size.x;
    final h = size.y;
    const ratio = 16.0 / 9.0;
    double mw, mh;
    if (w / max(1.0, h) > ratio) {
      mw = w * _zoom;
      mh = mw / ratio;
    } else {
      mh = h * _zoom;
      mw = mh * ratio;
    }
    final maxPanX = max(0.0, (mw - w) * 0.5);
    final maxPanY = max(0.0, (mh - h) * 0.5);
    _pan = Offset(
      _pan.dx.clamp(-maxPanX, maxPanX),
      _pan.dy.clamp(-maxPanY, maxPanY),
    );
    return Rect.fromLTWH((w - mw) * 0.5 + _pan.dx, (h - mh) * 0.5 + _pan.dy, mw, mh);
  }

  Offset _uvToScreen(double u, double v, Rect r) => Offset(r.left + u * r.width, r.top + v * r.height);

  @override
  void onScaleStart(ScaleStartInfo info) {
    _zoomStart = _zoom;
  }

  @override
  void onScaleUpdate(ScaleUpdateInfo info) {
    final sc = info.scale.global.x;
    if (sc != 1.0 && sc > 0.1) {
      _zoom = (_zoomStart * sc).clamp(1.0, 1.75);
    }
    _pan += Offset(info.delta.global.x, info.delta.global.y);
  }

  @override
  void onTapUp(TapUpEvent event) {
    final r = _mapRect();
    final pt = event.canvasPosition;
    final u = (pt.x - r.left) / max(1.0, r.width);
    final v = (pt.y - r.top) / max(1.0, r.height);

    // Check tap directly on seated character (top-left bench)
    if (hypot(u - 0.458, (v - 0.435) * 0.85) < 0.044) {
      onCharacterTapped();
      return;
    }

    for (final z in _kazZones) {
      if (hypot(u - z.u, (v - z.v) * 0.72) < z.radius) {
        onZoneTapped(z.key);
        return;
      }
    }
  }

  double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  void _drawImgRect(Canvas canvas, String key, Rect dst, {double alpha = 1.0, BlendMode? blend}) {
    final im = _imgs[key];
    if (im == null || alpha <= 0.01) return;
    final src = Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (alpha < 0.999) paint.color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
    if (blend != null) paint.blendMode = blend;
    canvas.drawImageRect(im, src, dst, paint);
  }

  void _drawPatch(Canvas canvas, Rect r, String key, double x0, double y0, double pw, double ph, {double alpha = 1.0}) {
    final dst = Rect.fromLTWH(
      r.left + (x0 / 1440.0) * r.width,
      r.top + (y0 / 810.0) * r.height,
      (pw / 1440.0) * r.width,
      (ph / 810.0) * r.height,
    );
    _drawImgRect(canvas, key, dst, alpha: alpha);
  }

  void _drawPatchWipe(Canvas canvas, Rect r, String key, double x0, double y0, double pw, double ph, double remainFrac) {
    if (remainFrac <= 0.01) return;
    final dx = r.left + (x0 / 1440.0) * r.width;
    final dy = r.top + (y0 / 810.0) * r.height;
    final dw = (pw / 1440.0) * r.width;
    final dh = (ph / 810.0) * r.height;
    final cutX = dx + dw * (1.0 - remainFrac);
    canvas.save();
    final path = Path()
      ..moveTo(cutX, dy)
      ..lineTo(dx + dw, dy)
      ..lineTo(dx + dw, dy + dh)
      ..lineTo(cutX - dw * 0.14, dy + dh)
      ..close();
    canvas.clipPath(path);
    _drawImgRect(canvas, key, Rect.fromLTWH(dx, dy, dw, dh));
    canvas.restore();
  }

  double _emptyRemain(BuildingType b, DateTime now) {
    final end = gameState.emptyingUntil[b];
    if (end == null || !now.isBefore(end)) return 0.0;
    return (end.difference(now).inMilliseconds / 900.0).clamp(0.0, 1.0);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final r = _mapRect();
    final sc = r.width / 1440.0;
    final now = DateTime.now();

    // 1. Base Stylized 3D Master Map
    final mapKey = switch (gameState.region) {
      ExileRegion.kazakistan => 'map_kazakistan',
      ExileRegion.ozbekistan => 'map_ozbekistan',
      ExileRegion.kirgizistan => 'map_kirgizistan',
    };
    _drawImgRect(canvas, mapKey, r);

    // 2. Kazakhstan In-Place Solid 5-Level Architecture + 3D Construction Sites
    if (gameState.region == ExileRegion.kazakistan) {
      _renderKazakhstanPatches(canvas, r, sc, now);
    }

    // 3. 10-Frame Volumetric Campfire
    if (gameState.campfireLit) {
      final fp = _uvToScreen(0.502, 0.495, r);
      final fIdx = (_time * 10.0).floor() % 10;
      final im = _imgs['fire10_$fIdx'];
      if (im != null) {
        final fw = 68.0 * sc;
        final fh = fw * (im.height / im.width);
        _drawImgRect(
          canvas,
          'fire10_$fIdx',
          Rect.fromLTWH(fp.dx - fw * 0.5, fp.dy - fh * 0.78, fw, fh),
          blend: BlendMode.screen,
        );
      }
    }

    // 4. 10-Stage 1944 Pickup Truck on Flat Hangar Driveway
    final tk = _uvToScreen(0.468, 0.892, r);
    final tStage = gameState.completedTruckStages.clamp(0, 9);
    final tIm = _imgs['truck10_$tStage'];
    if (tIm != null) {
      final tw = 122.0 * sc;
      final th = tw * (tIm.height / tIm.width);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(tk.dx, tk.dy - 2 * sc), width: tw * 0.72, height: th * 0.26),
        Paint()..color = const Color(0x42120A04),
      );
      _drawImgRect(canvas, 'truck10_$tStage', Rect.fromLTWH(tk.dx - tw * 0.5, tk.dy - th * 0.76, tw, th));
    }

    // 5. Locked-Identity Seated Character on Top-Left Bench (+ 10-Frame Tea Drinking!)
    _renderCharacter(canvas, r, sc, now);

    // 6. Minimal Clean Zone Level Pills
    _renderZoneBadges(canvas, r, sc, now);
  }

  void _renderKazakhstanPatches(Canvas canvas, Rect r, double sc, DateTime now) {
    final buildingUnderConst = {for (final c in gameState.constructions) c.building};

    // A) Farm
    final fLv = gameState.buildingLevel(BuildingType.farm);
    final fProg = gameState.farmSlot.progress(now);
    final fMow = _emptyRemain(BuildingType.farm, now);
    if (buildingUnderConst.contains(BuildingType.farm)) {
      _drawPatch(canvas, r, 'patch_kaz_farm_build', 0, 175, 512, 288);
    } else if (fLv == 1) {
      _drawPatch(canvas, r, 'patch_kaz_farm_lv1', 0, 175, 512, 288);
      if (fMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_farm_lv1_ready', 0, 175, 512, 288, fMow);
      } else if (fProg >= 0.99) {
        _drawPatch(canvas, r, 'patch_kaz_farm_lv1_ready', 0, 175, 512, 288);
      }
    } else if (fLv == 2) {
      _drawPatch(canvas, r, 'patch_kaz_farm_lv2', 0, 175, 512, 288);
      if (fMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_farm_lv2_ready', 0, 175, 512, 288, fMow);
      } else if (fProg >= 0.99) {
        _drawPatch(canvas, r, 'patch_kaz_farm_lv2_ready', 0, 175, 512, 288);
      }
    } else if (fLv == 3) {
      if (fMow > 0) {
        _drawPatch(canvas, r, 'patch_kaz_farm_empty', 0, 175, 512, 288);
        _drawPatchWipe(canvas, r, 'patch_kaz_farm_golden', 0, 175, 512, 288, fMow);
      } else if (fProg <= 0.01) {
        _drawPatch(canvas, r, 'patch_kaz_farm_empty', 0, 175, 512, 288);
      } else if (fProg < 0.35) {
        _drawPatch(canvas, r, 'patch_kaz_farm_s2_sprouts', 0, 175, 512, 288);
      } else if (fProg < 0.72) {
        // Base map leafy sprouts
      } else if (fProg < 0.99) {
        _drawPatch(canvas, r, 'patch_kaz_farm_s4_ripening', 0, 175, 512, 288);
      } else {
        _drawPatch(canvas, r, 'patch_kaz_farm_golden', 0, 175, 512, 288);
      }
    } else {
      _drawPatch(canvas, r, 'patch_kaz_farm_lv5_empty', 0, 175, 512, 288);
      if (fMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_farm_lv5_ready', 0, 175, 512, 288, fMow);
      } else if (fProg >= 0.99) {
        _drawPatch(canvas, r, 'patch_kaz_farm_lv5_ready', 0, 175, 512, 288);
      }
    }

    // B) Village Square & Houses (upgraded together!)
    final hLv = gameState.buildingLevel(BuildingType.houses);
    if (hLv >= 5) {
      _drawPatch(canvas, r, 'patch_kaz_plaza_lv5', 448, 290, 544, 306);
    } else if (hLv >= 3) {
      _drawPatch(canvas, r, 'patch_kaz_plaza_lv3', 448, 290, 544, 306);
    }
    if (buildingUnderConst.contains(BuildingType.houses)) {
      _drawPatch(canvas, r, 'patch_kaz_houses_build', 460, 52, 448, 252);
    } else if (hLv >= 5) {
      _drawPatch(canvas, r, 'patch_kaz_house_lv5', 460, 52, 448, 252);
    } else if (hLv >= 3) {
      _drawPatch(canvas, r, 'patch_kaz_house_lv3', 460, 52, 448, 252);
    }

    // C) Depot
    final dLv = gameState.buildingLevel(BuildingType.depot);
    if (buildingUnderConst.contains(BuildingType.depot)) {
      _drawPatch(canvas, r, 'patch_kaz_depot_build', 568, 474, 448, 252);
    } else if (dLv >= 5) {
      _drawPatch(canvas, r, 'patch_kaz_depot_lv5', 568, 474, 448, 252);
    } else if (dLv >= 3) {
      _drawPatch(canvas, r, 'patch_kaz_depot_lv3', 568, 474, 448, 252);
    }

    // D) Market
    final mkLv = gameState.buildingLevel(BuildingType.market);
    if (buildingUnderConst.contains(BuildingType.market)) {
      _drawPatch(canvas, r, 'patch_kaz_market_build', 0, 386, 384, 216);
    } else if (mkLv >= 3) {
      _drawPatch(canvas, r, 'patch_kaz_market_lv5', 0, 386, 384, 216);
    }

    // E) Mine (Empty-In / Full-Out 3D Minecart on clean empty tracks!)
    final mLv = gameState.buildingLevel(BuildingType.mine);
    final mSt = gameState.mineSlot.status;
    final mMow = _emptyRemain(BuildingType.mine, now);
    if (buildingUnderConst.contains(BuildingType.mine)) {
      _drawPatch(canvas, r, 'patch_kaz_mine_build', 864, 70, 512, 288);
    } else if (mSt == ProdStatus.working) {
      _drawPatch(canvas, r, mLv >= 4 ? 'patch_kaz_mine_lv5_nocart' : 'patch_kaz_mine_lv1_nocart', 864, 70, 512, 288);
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
      if (cartKey != null && _imgs[cartKey] != null) {
        final im = _imgs[cartKey]!;
        final cp = _uvToScreen(0.786 - railPos * 0.098, 0.240 + railPos * 0.082, r);
        final cw = 48.0 * sc * (0.86 + railPos * 0.16);
        final ch = cw * (im.height / im.width);
        _drawImgRect(canvas, cartKey, Rect.fromLTWH(cp.dx - cw * 0.5, cp.dy - ch * 0.52, cw, ch), alpha: vis);
      }
    } else if (mLv == 1) {
      _drawPatch(canvas, r, 'patch_kaz_mine_lv1', 864, 70, 512, 288);
    } else if (mLv == 2) {
      _drawPatch(canvas, r, 'patch_kaz_mine_lv2', 864, 70, 512, 288);
    } else if (mLv == 3) {
      _drawPatch(canvas, r, 'patch_kaz_mine_empty', 864, 70, 512, 288);
      if (mSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_mine_ready', 864, 70, 512, 288);
      } else if (mMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_mine_ready', 864, 70, 512, 288, mMow);
      }
    } else {
      _drawPatch(canvas, r, 'patch_kaz_mine_lv5_empty', 864, 70, 512, 288);
      if (mSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_mine_lv5_ready', 864, 70, 512, 288);
      } else if (mMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_mine_lv5_ready', 864, 70, 512, 288, mMow);
      }
    }

    // F) Woodcutter (10-frame drawn chopping cycle on clean stump!)
    final wLv = gameState.buildingLevel(BuildingType.wood);
    final wSt = gameState.woodSlot.status;
    final wMow = _emptyRemain(BuildingType.wood, now);
    if (buildingUnderConst.contains(BuildingType.wood)) {
      _drawPatch(canvas, r, 'patch_kaz_wood_build', 992, 215, 448, 252);
    } else if (wLv == 1) {
      _drawPatch(canvas, r, wSt == ProdStatus.working ? 'patch_kaz_wood_lv1_noaxe' : 'patch_kaz_wood_lv1', 992, 215, 448, 252);
    } else if (wLv == 2) {
      _drawPatch(canvas, r, 'patch_kaz_wood_lv2', 992, 215, 448, 252);
    } else if (wLv == 3) {
      _drawPatch(canvas, r, 'patch_kaz_wood_empty', 992, 215, 448, 252);
      if (wSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_wood_ready', 992, 215, 448, 252);
      } else if (wMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_wood_ready', 992, 215, 448, 252, wMow);
      }
    } else {
      _drawPatch(canvas, r, 'patch_kaz_wood_lv5_empty', 992, 215, 448, 252);
      if (wSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_wood_lv5_ready', 992, 215, 448, 252);
      } else if (wMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_wood_lv5_ready', 992, 215, 448, 252, wMow);
      }
    }
    if (wSt == ProdStatus.working && !buildingUnderConst.contains(BuildingType.wood)) {
      final idx = (_time * 7.5).floor() % 10;
      final im = _imgs['woodchop10_$idx'];
      if (im != null) {
        final wp = _uvToScreen(wLv == 1 ? 0.878 : 0.862, wLv == 1 ? 0.428 : 0.432, r);
        final ww = 72.0 * sc;
        final wh = ww * (im.height / im.width);
        _drawImgRect(canvas, 'woodchop10_$idx', Rect.fromLTWH(wp.dx - ww * 0.5, wp.dy - wh * 0.58, ww, wh));
      }
    }

    // G) Apiary
    final aLv = gameState.buildingLevel(BuildingType.apiary);
    final aSt = gameState.apiarySlot.status;
    final aMow = _emptyRemain(BuildingType.apiary, now);
    if (buildingUnderConst.contains(BuildingType.apiary)) {
      _drawPatch(canvas, r, 'patch_kaz_apiary_build', 1024, 554, 416, 234);
    } else if (aLv == 1) {
      _drawPatch(canvas, r, 'patch_kaz_apiary_lv1', 1024, 554, 416, 234);
    } else if (aLv == 2) {
      _drawPatch(canvas, r, 'patch_kaz_apiary_lv2', 1024, 554, 416, 234);
    } else if (aLv == 3) {
      _drawPatch(canvas, r, 'patch_kaz_apiary_empty', 1024, 554, 416, 234);
      if (aSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_apiary_ready', 1024, 554, 416, 234);
      } else if (aMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_apiary_ready', 1024, 554, 416, 234, aMow);
      }
    } else {
      _drawPatch(canvas, r, 'patch_kaz_apiary_lv5_empty', 1024, 554, 416, 234);
      if (aSt == ProdStatus.ready) {
        _drawPatch(canvas, r, 'patch_kaz_apiary_lv5_ready', 1024, 554, 416, 234);
      } else if (aMow > 0) {
        _drawPatchWipe(canvas, r, 'patch_kaz_apiary_lv5_ready', 1024, 554, 416, 234, aMow);
      }
    }

    // H) Bridge Fishing Dock + Natural-Scale Swimming 3D Trout (Fishing Side Only!)
    _drawPatch(canvas, r, 'patch_kaz_fishing_dock', 150, 585, 230, 161);
    final fishIm = _imgs['fish_3d'];
    if (fishIm != null) {
      const pts = [
        Offset(0.02, 0.48),
        Offset(0.14, 0.52),
        Offset(0.24, 0.58),
        Offset(0.29, 0.68),
        Offset(0.25, 0.78),
        Offset(0.17, 0.88),
        Offset(0.10, 0.98),
      ];
      for (int fi = 0; fi < 3; fi++) {
        final prog = (_time * (0.042 + fi * 0.007) + fi * 0.33) % 1.0;
        if (prog > 0.50 && prog < 0.66) continue;
        final seg = prog * (pts.length - 1);
        final i = seg.floor().clamp(0, pts.length - 2);
        final lt = seg - i;
        final a = pts[i], b = pts[i + 1];
        final sp = _uvToScreen(a.dx + (b.dx - a.dx) * lt, a.dy + (b.dy - a.dy) * lt, r);
        final ang = atan2((b.dy - a.dy) * r.height, (b.dx - a.dx) * r.width) + sin(_time * 7 + fi * 2) * 0.12;
        final fw = (14.0 + (fi % 2) * 3.0) * sc;
        final fh = fw * (fishIm.height / fishIm.width);
        canvas.save();
        canvas.translate(sp.dx, sp.dy);
        canvas.rotate(ang);
        _drawImgRect(canvas, 'fish_3d', Rect.fromLTWH(-fw * 0.5, -fh * 0.5, fw, fh), alpha: sin(prog * pi) * 0.68);
        canvas.restore();
      }
    }
  }

  void _renderCharacter(Canvas canvas, Rect r, double sc, DateTime now) {
    final cp = _uvToScreen(0.458, 0.472, r);
    final g = gameState.gender == Gender.erkek ? 'm' : 'f';
    String charKey;
    if (gameState.has10FrameTeaSheet) {
      final idx = (_time * 2.2).floor() % 10;
      charKey = 'tea_${g}_$idx';
    } else if (gameState.equippedOutfitId == 'base') {
      charKey = 'r3d_${g}_${gameState.styleIndex}';
    } else {
      charKey = 'char_${g}_${gameState.equippedOutfitId}';
    }
    final im = _imgs[charKey] ?? _imgs['r3d_${g}_0'];
    if (im == null) return;
    final chH = 74.0 * sc;
    final chW = chH * (im.width / im.height);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cp.dx, cp.dy + 2 * sc), width: 34 * sc, height: 14 * sc),
      Paint()..color = const Color(0x55100904),
    );
    _drawImgRect(canvas, charKey, Rect.fromLTWH(cp.dx - chW * 0.5, cp.dy - chH + 8 * sc, chW, chH));

    // Name pill
    _drawPill(canvas, Offset(cp.dx, cp.dy - chH - 12 * sc), gameState.displayName, sc, highlight: false);

    // Overhead Speech Bubble
    if (gameState.speechBubbleText != null &&
        gameState.speechBubbleUntil != null &&
        now.isBefore(gameState.speechBubbleUntil!)) {
      _drawSpeechBubble(canvas, Offset(cp.dx, cp.dy - chH - 38 * sc), gameState.speechBubbleText!, sc);
    }
  }

  void _renderZoneBadges(Canvas canvas, Rect r, double sc, DateTime now) {
    final labels = <String, (String, double, bool)>{
      'farm': (
        '🌾 Sv.${gameState.buildingLevel(BuildingType.farm)}',
        gameState.farmSlot.status == ProdStatus.working ? gameState.farmSlot.progress(now) : -1,
        gameState.farmSlot.status == ProdStatus.ready,
      ),
      'wood': (
        '🪵 Sv.${gameState.buildingLevel(BuildingType.wood)}',
        gameState.woodSlot.status == ProdStatus.working ? gameState.woodSlot.progress(now) : -1,
        gameState.woodSlot.status == ProdStatus.ready,
      ),
      'mine': (
        '⛏️ Sv.${gameState.buildingLevel(BuildingType.mine)}',
        gameState.mineSlot.status == ProdStatus.working ? gameState.mineSlot.progress(now) : -1,
        gameState.mineSlot.status == ProdStatus.ready,
      ),
      'apiary': (
        '🐝 Sv.${gameState.buildingLevel(BuildingType.apiary)}',
        gameState.apiarySlot.status == ProdStatus.working ? gameState.apiarySlot.progress(now) : -1,
        gameState.apiarySlot.status == ProdStatus.ready,
      ),
      'houses': ('🏠 Sv.${gameState.buildingLevel(BuildingType.houses)}', -1, false),
      'depot': ('🏚️ Sv.${gameState.buildingLevel(BuildingType.depot)}', -1, false),
      'market': ('🏪 Sv.${gameState.buildingLevel(BuildingType.market)}', -1, false),
      'truck': ('🛻 %${gameState.truckPercent}', -1, gameState.isTruckRestored),
      'fishing': ('🎣 Balık', -1, false),
    };

    for (final z in _kazZones) {
      final info = labels[z.key];
      if (info == null) continue;
      final sp = _uvToScreen(z.u, z.v, r);
      _drawPill(canvas, Offset(sp.dx, sp.dy - 42 * sc), info.$1, sc, progress: info.$2, highlight: info.$3);
    }
  }

  void _drawPill(Canvas canvas, Offset center, String text, double sc, {double progress = -1, bool highlight = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0xFFFFF8EB),
          fontSize: max(10.0, 10.5 * sc),
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = tp.width + 18;
    final h = progress >= 0 ? 25.0 : 20.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = highlight ? const Color(0xEEB87610) : const Color(0xD41A0E06),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 1.6 : 1.0
        ..color = highlight ? const Color(0xFFFFE88C) : const Color(0x8CF6CA5D),
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - (progress >= 0 ? 10.0 : tp.height * 0.5)));
    if (progress >= 0) {
      final bw = w - 14;
      final bx = center.dx - bw * 0.5;
      final by = center.dy + 5.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw, 3.5), const Radius.circular(2)),
        Paint()..color = const Color(0x70000000),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw * progress.clamp(0.06, 1.0), 3.5), const Radius.circular(2)),
        Paint()..color = const Color(0xFF62E693),
      );
    }
  }

  void _drawSpeechBubble(Canvas canvas, Offset center, String text, double sc) {
    final clean = text.length > 42 ? '${text.substring(0, 40)}…' : text;
    final tp = TextPainter(
      text: TextSpan(
        text: clean,
        style: TextStyle(color: const Color(0xFF241207), fontSize: max(11.0, 11.2 * sc), fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = max(72.0, tp.width + 20);
    final h = tp.height + 12;
    final rect = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: w, height: h), const Radius.circular(12));
    canvas.drawRRect(rect, Paint()..color = const Color(0xF8FFFAEE));
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFD49A2A),
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }
}
