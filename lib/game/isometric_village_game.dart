import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../state/game_state.dart';
import 'components/asset_cache.dart';
import 'components/bakery_component.dart';
import 'components/building_zone_component.dart';
import 'components/character_component.dart';
import 'components/interactive_farm_component.dart';
import 'components/scene_props_components.dart';
import 'components/village_life_components.dart';

/// Production Flame Component-Based Isometric Engine (World + CameraComponent).
/// All buildings, props, hitboxes, badges, and Y-sorted character live in a fixed
/// 1440x810 virtual world space projected by Flame's CameraComponent — guaranteeing
/// ZERO coordinate/hitbox drift across iPhone, Android, iPad, and Chrome Web!
class IsometricVillageGame extends FlameGame with ScaleDetector, ScrollDetector {
  static const double worldWidth = 1440.0;
  static const double worldHeight = 810.0;

  final GameState gameState;
  final void Function(String zoneKey) onZoneTapped;
  final VoidCallback onCharacterTapped;

  late final VillageAssetCache _assets;
  late final CharacterComponent _character;
  late final HarvestSparklesComponent _harvestSparkles;
  late final InteractiveFarmComponent _interactiveFarm;

  double _baseCoverZoom = 1.0;
  double _userZoom = 1.04;
  double _zoomStart = 1.04;
  int _lastFloatingCount = 0;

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
    _assets = VillageAssetCache(images);

    // 1. Configure Flame Camera centered on the 1440x810 virtual village world
    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.position = Vector2(worldWidth * 0.5, worldHeight * 0.5);
    _recomputeCameraZoom();

    // 2. Mount real Flame World Components (exact 1440x810 coordinates)
    _character = CharacterComponent(
      gameState: gameState,
      assets: _assets,
      onTapped: onCharacterTapped,
    );
    _harvestSparkles = HarvestSparklesComponent(gameState: gameState);
    _interactiveFarm = InteractiveFarmComponent(
      gameState: gameState,
      assets: _assets,
      onFarmTapped: () => onZoneTapped('farm'),
      onPlotHarvested: (pos) => _harvestSparkles.triggerBurst(pos, count: 14),
    );

    world.addAll([
      VillageMapComponent(
        gameState: gameState,
        assets: _assets,
        onGroundTapped: (pos) {
          _character.walkTo(pos);
          world.add(GroundTapRippleComponent(worldPos: pos));
        },
      ),
      BuildingZoneComponent(
        building: BuildingType.farm,
        gameState: gameState,
        assets: _assets,
        position: Vector2(0, 175),
        size: Vector2(512, 288),
        badgeOffset: const Offset(245, 76),
        onTapped: _handleBuildingTap,
        priority: 10,
      ),
      _interactiveFarm,
      BuildingZoneComponent(
        building: BuildingType.houses,
        gameState: gameState,
        assets: _assets,
        position: Vector2(460, 52),
        size: Vector2(448, 252),
        badgeOffset: const Offset(232, 62),
        onTapped: _handleBuildingTap,
        priority: 12,
      ),
      BuildingZoneComponent(
        building: BuildingType.mine,
        gameState: gameState,
        assets: _assets,
        position: Vector2(864, 70),
        size: Vector2(512, 288),
        badgeOffset: const Offset(240, 68),
        onTapped: _handleBuildingTap,
        priority: 14,
      ),
      BuildingZoneComponent(
        building: BuildingType.wood,
        gameState: gameState,
        assets: _assets,
        position: Vector2(992, 215),
        size: Vector2(448, 252),
        badgeOffset: const Offset(224, 72),
        onTapped: _handleBuildingTap,
        priority: 16,
      ),
      BuildingZoneComponent(
        building: BuildingType.market,
        gameState: gameState,
        assets: _assets,
        position: Vector2(0, 386),
        size: Vector2(384, 216),
        badgeOffset: const Offset(194, 52),
        onTapped: _handleBuildingTap,
        priority: 18,
      ),
      BuildingZoneComponent(
        building: BuildingType.depot,
        gameState: gameState,
        assets: _assets,
        position: Vector2(568, 474),
        size: Vector2(448, 252),
        badgeOffset: const Offset(234, 62),
        onTapped: _handleBuildingTap,
        priority: 20,
      ),
      BuildingZoneComponent(
        building: BuildingType.apiary,
        gameState: gameState,
        assets: _assets,
        position: Vector2(1024, 554),
        size: Vector2(416, 234),
        badgeOffset: const Offset(228, 56),
        onTapped: _handleBuildingTap,
        priority: 22,
      ),
      FishingRiverComponent(
        gameState: gameState,
        assets: _assets,
        onTapped: (_) => onZoneTapped('fishing'),
      ),
      CampfireComponent(
        gameState: gameState,
        assets: _assets,
        onTapped: () => onZoneTapped('fire'),
      ),
      BakeryComponent(
        gameState: gameState,
        assets: _assets,
        onTapped: () => onZoneTapped('bakery'),
      ),
      TruckComponent(
        gameState: gameState,
        assets: _assets,
        onTapped: (_) => onZoneTapped('truck'),
      ),
      _character,
      // Living Village Life System (ambient world effects, no extra NPCs)
      ChimneySmokeComponent(gameState: gameState),
      ApiaryBeesComponent(gameState: gameState),
      ConstructionEffectsComponent(gameState: gameState),
      AtmosphericSunbeamComponent(),
      SkyBirdsComponent(),
      _harvestSparkles,
    ]);

    // 3. Load immediate first-frame assets (instant startup + Pixar-3D bakery & farm beds!)
    final g = gameState.gender == Gender.erkek ? 'm' : 'f';
    final mapKey = switch (gameState.region) {
      ExileRegion.kazakistan => 'map_kazakistan',
      ExileRegion.ozbekistan => 'map_ozbekistan',
      ExileRegion.kirgizistan => 'map_kirgizistan',
    };
    await Future.wait([
      _assets.load(mapKey),
      _assets.load('r3d_${g}_${gameState.styleIndex}'),
      _assets.load('tea_${g}_0'),
      _assets.load('bakery_lv1'),
      _assets.load('bakery_3d'),
      _assets.load('bakery_lv5'),
      _assets.load('patch_kaz_farm_empty'),
      _assets.load('patch_kaz_farm_s2_sprouts'),
      _assets.load('patch_kaz_farm_s4_ripening'),
      _assets.load('patch_kaz_farm_golden'),
      _assets.load('fire10_0'),
      _assets.load('truck10_${gameState.completedTruckStages.clamp(0, 9)}'),
      _assets.load('patch_kaz_fishing_dock'),
    ]);
    _streamRemainingAssets(g);
  }

  void _handleBuildingTap(BuildingType b, Vector2 walkTarget) {
    // Character stays comfortably on the bench unless the player taps open ground!
    onZoneTapped(b.name);
  }

  void setFarmToolMode(FarmToolMode mode) {
    _interactiveFarm.activeTool = mode;
  }

  Future<void> _streamRemainingAssets(String g) async {
    final keys = <String>[
      for (int i = 0; i < 10; i++) 'tea_${g}_$i',
      for (int i = 0; i < 5; i++) 'sit_${g}_$i',
      for (int i = 0; i < 10; i++) 'fire10_$i',
      for (int i = 0; i < 10; i++) 'walk10_m_$i',
      for (int i = 0; i < 5; i++) 'walk_f_$i',
      for (int i = 0; i < 10; i++) 'woodchop10_$i',
      'minecart_3d',
      'minecart_empty_3d',
      'fish_3d',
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
      for (int i = 0; i < 10; i++) 'truck10_$i',
      'char_m_mid',
      'char_m_royal',
      'char_f_mid',
      'char_f_royal',
      'map_kazakistan',
      'map_ozbekistan',
      'map_kirgizistan',
      for (int i = 0; i < 10; i++) 'tea_m_$i',
      for (int i = 0; i < 10; i++) 'tea_f_$i',
    ];
    await _assets.loadBatched(keys, batchSize: 6);
  }

  void _recomputeCameraZoom() {
    if (size.x <= 0 || size.y <= 0) return;
    _baseCoverZoom = max(size.x / worldWidth, size.y / worldHeight);
    camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    _clampCamera();
  }

  void _clampCamera() {
    if (size.x <= 0 || size.y <= 0) return;
    final z = camera.viewfinder.zoom;
    final halfViewW = (size.x * 0.5) / z;
    final halfViewH = (size.y * 0.5) / z;
    final minX = min(worldWidth * 0.5, halfViewW);
    final maxX = max(worldWidth * 0.5, worldWidth - halfViewW);
    final minY = min(worldHeight * 0.5, halfViewH);
    final maxY = max(worldHeight * 0.5, worldHeight - halfViewH);
    final p = camera.viewfinder.position;
    camera.viewfinder.position = Vector2(
      p.x.clamp(minX, maxX),
      p.y.clamp(minY, maxY),
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _recomputeCameraZoom();
  }

  @override
  void onScaleStart(ScaleStartInfo info) {
    _zoomStart = _userZoom;
  }

  @override
  void onScaleUpdate(ScaleUpdateInfo info) {
    if (_interactiveFarm.isDraggingTool) return;
    final sc = info.scale.global.x;
    if (sc != 1.0 && sc > 0.1) {
      _userZoom = (_zoomStart * sc).clamp(1.0, 2.2);
      camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    }
    final z = max(0.01, camera.viewfinder.zoom);
    camera.viewfinder.position -= Vector2(info.delta.global.x / z, info.delta.global.y / z);
    _clampCamera();
  }

  @override
  void onScroll(PointerScrollInfo info) {
    final dy = info.scrollDelta.global.y;
    _userZoom = (_userZoom * (dy > 0 ? 0.94 : 1.06)).clamp(1.0, 2.2);
    camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    _clampCamera();
  }

  void zoomIn() {
    _userZoom = (_userZoom * 1.18).clamp(1.0, 2.2);
    camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    _clampCamera();
  }

  void zoomOut() {
    _userZoom = (_userZoom / 1.18).clamp(1.0, 2.2);
    camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    _clampCamera();
  }

  void focusCharacter() {
    _userZoom = 1.15;
    camera.viewfinder.zoom = _baseCoverZoom * _userZoom;
    camera.viewfinder.position = _character.position.clone();
    _clampCamera();
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Bridge GameState floating reward events into native Flame World components
    if (gameState.floatingEvents.length != _lastFloatingCount) {
      if (gameState.floatingEvents.length > _lastFloatingCount) {
        for (int i = _lastFloatingCount; i < gameState.floatingEvents.length; i++) {
          final ev = gameState.floatingEvents[i];
          final startPos = Vector2(ev.u * worldWidth, ev.v * worldHeight);
          world.add(FloatingRewardComponent(
            text: ev.text,
            startPos: startPos,
          ));
          _harvestSparkles.triggerBurst(startPos, count: 14);
        }
      }
      _lastFloatingCount = gameState.floatingEvents.length;
    }
  }
}
