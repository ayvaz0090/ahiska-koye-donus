import 'package:flutter_test/flutter_test.dart';
import 'package:ahiska_koye_donus/data/ahiska_villages.dart';
import 'package:ahiska_koye_donus/models/game_models.dart';
import 'package:ahiska_koye_donus/state/game_state.dart';

void main() {
  group('Ahıska Villages Dataset', () {
    test('contains all 248 historic Ahıska villages and Turkish-aware search works', () {
      expect(kAhiska248Villages.length, 248);
      final azgur = searchAhiskaVillages('azgur');
      expect(azgur.any((v) => v.name == 'Azgur'), isTrue);
      final adigon = searchAhiskaVillages('adigon');
      expect(adigon.isNotEmpty, isTrue);
    });
  });

  group('Sv.1 -> Sv.20 Progression & Hay Day Economy', () {
    test('farming cycle plants, grows deterministically, and harvests with XP', () {
      final gs = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      final beforeWheat = gs.res(ResourceType.wheat);

      gs.interactFarm(nowOverride: t0);
      expect(gs.farmSlot.status, ProdStatus.working);

      gs.tick(t0.add(const Duration(seconds: 10)));
      expect(gs.farmSlot.status, ProdStatus.ready);

      gs.interactFarm(nowOverride: t0.add(const Duration(seconds: 11)));
      expect(gs.farmSlot.status, ProdStatus.idle);
      expect(gs.res(ResourceType.wheat), greaterThan(beforeWheat));
      expect(gs.totalHarvests, 1);
      expect(gs.xp, greaterThan(0));
    });

    test('Ahıska Kitchen crafts bread and awards XP upon completion', () {
      final gs = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      final breadRecipe = kKitchenRecipes.firstWhere((r) => r.output == ResourceType.bread);

      expect(gs.startCrafting(breadRecipe, nowOverride: t0), isTrue);
      expect(gs.activeCraft, isNotNull);

      gs.tick(t0.add(breadRecipe.craftDuration));
      expect(gs.activeCraft, isNull);
      expect(gs.res(ResourceType.bread), 1);
    });

    test('Village Order Board fulfills neighbor order and auto-refills to 3 slots', () {
      final gs = GameState(startTicker: false);
      expect(gs.orders.length, 3);
      final ord = gs.orders.first;
      for (final e in ord.requirements.entries) {
        gs.resources[e.key] = e.value + 5;
      }
      final akceBefore = gs.res(ResourceType.akce);
      expect(gs.fulfillOrder(ord.id), isTrue);
      expect(gs.res(ResourceType.akce), akceBefore + ord.akceReward);
      expect(gs.totalOrdersCompleted, 1);
      expect(gs.orders.length, 3);
    });

    test('5-level building upgrade runs construction timer and increments level', () {
      final gs = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      expect(gs.buildingLevel(BuildingType.farm), 1);

      expect(gs.startBuildingUpgrade(BuildingType.farm, nowOverride: t0), isTrue);
      expect(gs.constructions.length, 1);

      gs.tick(t0.add(const Duration(seconds: 10)));
      expect(gs.constructions, isEmpty);
      expect(gs.buildingLevel(BuildingType.farm), 2);
    });

    test('10-stage 1944 pickup truck enforces building-level gates and resource costs', () {
      final gs = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // Stage 1 requires 250 Akçe, 45 Wood, 40 Stone (initial stone is 35 -> should fail)
      expect(gs.startNextTruckRepair(nowOverride: t0), isFalse);

      gs.resources[ResourceType.stone] = 100;
      gs.resources[ResourceType.wood] = 100;
      gs.resources[ResourceType.akce] = 1000;
      expect(gs.startNextTruckRepair(nowOverride: t0), isTrue);

      gs.tick(t0.add(const Duration(seconds: 10)));
      expect(gs.completedTruckStages, 1);
      expect(gs.truckPercent, 10);

      // Stage 2 requires Mine Sv.2 + 380 Akçe, 60 Wood, 65 Stone, 20 Wheat -> should fail while Mine is Sv.1
      gs.resources[ResourceType.wood] = 100;
      gs.resources[ResourceType.stone] = 100;
      gs.resources[ResourceType.wheat] = 50;
      expect(gs.startNextTruckRepair(nowOverride: t0.add(const Duration(seconds: 12))), isFalse);

      gs.buildingLevels[BuildingType.mine] = 2;
      expect(gs.startNextTruckRepair(nowOverride: t0.add(const Duration(seconds: 12))), isTrue);
    });

    test('leveling scales cleanly all the way to Sv.20 and locks character identity on outfits', () {
      final gs = GameState(startTicker: false);
      gs.completeOnboarding(
        name: 'Tamer',
        nick: 'Kara Bıyık',
        selectedVillage: 'Azgur',
        selectedRegion: ExileRegion.kazakistan,
        selectedGender: Gender.erkek,
        selectedStyle: 8,
      );
      expect(gs.has10FrameTeaSheet, isTrue);

      gs.resources[ResourceType.akce] = 1000;
      expect(gs.buyOrEquipOutfit('mid'), isTrue);
      expect(gs.equippedOutfitId, 'mid');
      expect(gs.has10FrameTeaSheet, isFalse); // Must display equipped outfit instead of base tea sheet

      gs.addXp(250000);
      expect(gs.level, 20);
    });

    test('prerequisite quest chain tracks progress, claims rewards, and advances', () {
      final gs = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      expect(gs.activeQuest?.id, 'q1_first_harvest');
      expect(gs.isQuestReady(gs.activeQuest!), isFalse);

      gs.interactFarm(nowOverride: t0);
      gs.tick(t0.add(const Duration(seconds: 12)));
      gs.interactFarm(nowOverride: t0.add(const Duration(seconds: 13)));

      expect(gs.isQuestReady(gs.activeQuest!), isTrue);
      expect(gs.floatingEvents, isNotEmpty);

      final akceBefore = gs.res(ResourceType.akce);
      expect(gs.claimQuest('q1_first_harvest'), isTrue);
      expect(gs.res(ResourceType.akce), greaterThan(akceBefore));
      expect(gs.activeQuest?.id, 'q2_bake_bread');
    });

    test('JSON persistence saves full state and catches up offline timers on load', () {
      final gs1 = GameState(startTicker: false);
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      gs1.completeOnboarding(
        name: 'Tamer',
        nick: 'Kara Bıyık',
        selectedVillage: 'Vale',
        selectedRegion: ExileRegion.kazakistan,
        selectedGender: Gender.erkek,
        selectedStyle: 8,
      );
      gs1.interactFarm(nowOverride: t0);
      gs1.startBuildingUpgrade(BuildingType.farm, nowOverride: t0);

      final saved = gs1.toJson();

      final gs2 = GameState(startTicker: false);
      gs2.loadFromJson(saved, nowOverride: t0.add(const Duration(minutes: 2)));

      expect(gs2.onboardingCompleted, isTrue);
      expect(gs2.playerName, 'Tamer');
      expect(gs2.village, 'Vale');
      expect(gs2.farmSlot.status, ProdStatus.ready); // Caught up offline!
      expect(gs2.buildingLevel(BuildingType.farm), 2); // Construction finished offline!
    });
  });
}
