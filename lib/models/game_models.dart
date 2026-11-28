// Core domain models for Ahıska: Köye Dönüş
// Includes Sv.1–20 Level Design, Hay Day / FarmVille Crops & Kitchen Crafting,
// Village Order Board, 5-Level Building Upgrades, 10-Stage 1944 Truck Restoration,
// and Modular Character Identity.

enum ExileRegion { kazakistan, ozbekistan, kirgizistan }

extension ExileRegionX on ExileRegion {
  String get title => switch (this) {
        ExileRegion.kazakistan => 'Kazakistan Bozkırı',
        ExileRegion.ozbekistan => 'Özbekistan Vahası',
        ExileRegion.kirgizistan => 'Kırgızistan Dağları',
      };

  String get shortName => switch (this) {
        ExileRegion.kazakistan => 'Kazakistan',
        ExileRegion.ozbekistan => 'Özbekistan',
        ExileRegion.kirgizistan => 'Kırgızistan',
      };

  String get subtitle => switch (this) {
        ExileRegion.kazakistan => 'Bozkır & Yurtlar',
        ExileRegion.ozbekistan => 'Turkuaz Vaha',
        ExileRegion.kirgizistan => 'Tanrı Dağları',
      };

  String get mapAsset => switch (this) {
        ExileRegion.kazakistan => 'assets/pixar3d/map_kazakistan.webp',
        ExileRegion.ozbekistan => 'assets/pixar3d/map_ozbekistan.webp',
        ExileRegion.kirgizistan => 'assets/pixar3d/map_kirgizistan.webp',
      };
}

enum Gender { erkek, kadin }

enum BuildingType { farm, wood, mine, apiary, houses, depot, market, bakery }

extension BuildingTypeX on BuildingType {
  String get label => switch (this) {
        BuildingType.farm => 'Tarla & Bahçe',
        BuildingType.wood => 'Keresteci & Oduncu',
        BuildingType.mine => 'Maden Ocağı',
        BuildingType.apiary => 'Arıcılık & Bal Evi',
        BuildingType.houses => 'Köy Evleri & Meydan',
        BuildingType.depot => 'Köy Deposu',
        BuildingType.market => 'Köy Pazarı',
        BuildingType.bakery => 'Ahıska Taş Fırını',
      };

  String get icon => switch (this) {
        BuildingType.farm => '🌾',
        BuildingType.wood => '🪵',
        BuildingType.mine => '⛏️',
        BuildingType.apiary => '🐝',
        BuildingType.houses => '🏠',
        BuildingType.depot => '🏚️',
        BuildingType.market => '🏪',
        BuildingType.bakery => '🍞',
      };

  String get upgradeDesc => switch (this) {
        BuildingType.farm => 'Ekim parseli artar, büyüme hızlanır, taş teraslı tarla açılır',
        BuildingType.wood => 'Kütükten vinçli büyük kereste atölyesine yükselir, +odun verimi',
        BuildingType.mine => 'Mağaradan taş kemerli vinçli madene yükselir, +taş verimi',
        BuildingType.apiary => '1 kovandan 8 oymalı kovanlı bal sağım evine yükselir',
        BuildingType.houses => 'Evler ve Köy Meydanı (kilimli bank, semaver, fener) birlikte gelişir',
        BuildingType.depot => 'Ambar kapasitesi 100 → 650 birime çıkar, taş-ahşap ambar açılır',
        BuildingType.market => 'Süslü Ahıska çarşısı & her seviyede +%15 satış ve sipariş kazancı',
        BuildingType.bakery => 'Taş fırın mimarisi Sv.1 → Sv.5 gelişir, her seviyede pişirme %12 hızlanır',
      };
}

enum ResourceType {
  akce,
  wood,
  stone,
  wheat,
  corn,
  sunflower,
  apple,
  honey,
  fish,
  bread,
  katmer,
  hinkal,
  azikSandigi,
}

extension ResourceTypeX on ResourceType {
  String get label => switch (this) {
        ResourceType.akce => 'Akçe',
        ResourceType.wood => 'Odun',
        ResourceType.stone => 'Taş',
        ResourceType.wheat => 'Buğday',
        ResourceType.corn => 'Mısır',
        ResourceType.sunflower => 'Ayçiçeği',
        ResourceType.apple => 'Ahıska Elması',
        ResourceType.honey => 'Bal',
        ResourceType.fish => 'Nehir Alabalığı',
        ResourceType.bread => 'Ahıska Ekmeği',
        ResourceType.katmer => 'Ballı Katmer',
        ResourceType.hinkal => 'Ahıska Hinkali',
        ResourceType.azikSandigi => 'Kışlık Azık Sandığı',
      };

  String get icon => switch (this) {
        ResourceType.akce => '🪙',
        ResourceType.wood => '🪵',
        ResourceType.stone => '🪨',
        ResourceType.wheat => '🌾',
        ResourceType.corn => '🌽',
        ResourceType.sunflower => '🌻',
        ResourceType.apple => '🍎',
        ResourceType.honey => '🍯',
        ResourceType.fish => '🐟',
        ResourceType.bread => '🍞',
        ResourceType.katmer => '🥞',
        ResourceType.hinkal => '🥟',
        ResourceType.azikSandigi => '🧺',
      };

  int get baseSellPrice => switch (this) {
        ResourceType.akce => 1,
        ResourceType.wood => 6,
        ResourceType.stone => 8,
        ResourceType.wheat => 5,
        ResourceType.corn => 9,
        ResourceType.sunflower => 14,
        ResourceType.apple => 18,
        ResourceType.honey => 22,
        ResourceType.fish => 20,
        ResourceType.bread => 45,
        ResourceType.katmer => 95,
        ResourceType.hinkal => 125,
        ResourceType.azikSandigi => 240,
      };
}

/// Hay Day / FarmVille crop definition unlocked progressively by player level.
class CropDef {
  final ResourceType resource;
  final int unlockLevel;
  final Duration growDuration;
  final int baseYield;
  final int xpReward;
  final int seedCost;

  const CropDef({
    required this.resource,
    required this.unlockLevel,
    required this.growDuration,
    required this.baseYield,
    required this.xpReward,
    required this.seedCost,
  });
}

const List<CropDef> kCropDefs = [
  CropDef(
    resource: ResourceType.wheat,
    unlockLevel: 1,
    growDuration: Duration(seconds: 9),
    baseYield: 6,
    xpReward: 12,
    seedCost: 0,
  ),
  CropDef(
    resource: ResourceType.corn,
    unlockLevel: 2,
    growDuration: Duration(seconds: 15),
    baseYield: 5,
    xpReward: 22,
    seedCost: 10,
  ),
  CropDef(
    resource: ResourceType.sunflower,
    unlockLevel: 4,
    growDuration: Duration(seconds: 22),
    baseYield: 4,
    xpReward: 34,
    seedCost: 18,
  ),
  CropDef(
    resource: ResourceType.apple,
    unlockLevel: 6,
    growDuration: Duration(seconds: 30),
    baseYield: 4,
    xpReward: 48,
    seedCost: 26,
  ),
];

/// Traditional Ahıska Kitchen / Bakery crafting recipe (FarmVille/Hay Day production chain).
class KitchenRecipe {
  final String id;
  final ResourceType output;
  final int outputQty;
  final int unlockLevel;
  final Duration craftDuration;
  final Map<ResourceType, int> ingredients;
  final int xpReward;

  const KitchenRecipe({
    required this.id,
    required this.output,
    this.outputQty = 1,
    required this.unlockLevel,
    required this.craftDuration,
    required this.ingredients,
    required this.xpReward,
  });
}

const List<KitchenRecipe> kKitchenRecipes = [
  KitchenRecipe(
    id: 'rec_bread',
    output: ResourceType.bread,
    unlockLevel: 1,
    craftDuration: Duration(seconds: 8),
    ingredients: {ResourceType.wheat: 4},
    xpReward: 28,
  ),
  KitchenRecipe(
    id: 'rec_katmer',
    output: ResourceType.katmer,
    unlockLevel: 3,
    craftDuration: Duration(seconds: 12),
    ingredients: {ResourceType.wheat: 4, ResourceType.honey: 2},
    xpReward: 52,
  ),
  KitchenRecipe(
    id: 'rec_hinkal',
    output: ResourceType.hinkal,
    unlockLevel: 5,
    craftDuration: Duration(seconds: 16),
    ingredients: {ResourceType.wheat: 5, ResourceType.corn: 3},
    xpReward: 74,
  ),
  KitchenRecipe(
    id: 'rec_azik',
    output: ResourceType.azikSandigi,
    unlockLevel: 7,
    craftDuration: Duration(seconds: 22),
    ingredients: {
      ResourceType.apple: 3,
      ResourceType.honey: 3,
      ResourceType.bread: 2,
      ResourceType.wood: 5,
    },
    xpReward: 130,
  ),
];

/// Neighbor order on the Village Order Board (Hay Day style order fulfillment loop).
class VillageOrder {
  final String id;
  final String customerName;
  final String villageName;
  final Map<ResourceType, int> requirements;
  final int akceReward;
  final int xpReward;

  const VillageOrder({
    required this.id,
    required this.customerName,
    required this.villageName,
    required this.requirements,
    required this.akceReward,
    required this.xpReward,
  });
}

/// Level unlock milestone (Sv.1 -> Sv.20).
class LevelMilestone {
  final int level;
  final int xpRequired;
  final int akceBonus;
  final String unlockSummary;

  const LevelMilestone({
    required this.level,
    required this.xpRequired,
    required this.akceBonus,
    required this.unlockSummary,
  });
}

final List<LevelMilestone> kLevelTable = List.generate(20, (i) {
  final lv = i + 1;
  final xpReq = 90 + (lv - 1) * 75 + ((lv - 1) * (lv - 1) * 18);
  final bonus = 60 + lv * 35;
  final summary = switch (lv) {
    1 => 'Buğday Tarlası, Oduncu, Maden, Arıcılık & Ahıska Ekmeği',
    2 => 'Mısır Ekimi, Balıkçılık İskelesi & Köy Sipariş Panosu',
    3 => 'Ballı Katmer Tarifi & Yapılar Sv.3 Mimari Yükseltmesi',
    4 => 'Ayçiçeği Ekimi & Kamyonet Kabin İskeleti Kilidi',
    5 => 'Ahıska Hinkali Tarifi & Köy Meydanı Kilimli Banklar',
    6 => 'Ahıska Elması & Büyük Ambar Kapasitesi',
    7 => 'Kışlık Azık Sandığı & İleri Maden Cevherleri',
    8 => 'Usta Köy Aletleri & Pazar +%45 Kazanç',
    10 => 'Büyük Ahıska Konağı & Kamyonet Motoru Hazırlığı',
    15 => 'Yeşil Ahıska Dönüş Haritası Hazırlığı',
    20 => 'Köy Büyüğü Ünvanı & Bölüm 2: Yeşil Ahıska',
    _ => '+100% Enerji, +$bonus Akçe & Üretim Hızı Artışı',
  };
  return LevelMilestone(
    level: lv,
    xpRequired: xpReq,
    akceBonus: bonus,
    unlockSummary: summary,
  );
});

/// Hard 10-Stage 1944 Pickup Truck Restoration Milestone.
class TruckStageDef {
  final int stageIndex; // 0..9
  final String name;
  final Map<ResourceType, int> cost;
  final BuildingType? requiredBuilding;
  final int requiredBuildingLevel;
  final Duration repairDuration;

  const TruckStageDef({
    required this.stageIndex,
    required this.name,
    required this.cost,
    this.requiredBuilding,
    this.requiredBuildingLevel = 1,
    required this.repairDuration,
  });
}

const List<TruckStageDef> kTruckStages = [
  TruckStageDef(
    stageIndex: 0,
    name: '1. Paslı Şasi Temizliği',
    cost: {ResourceType.akce: 250, ResourceType.wood: 45, ResourceType.stone: 40},
    repairDuration: Duration(seconds: 6),
  ),
  TruckStageDef(
    stageIndex: 1,
    name: '2. Çelik Dingil & Makas',
    cost: {ResourceType.akce: 380, ResourceType.wood: 60, ResourceType.stone: 65, ResourceType.wheat: 20},
    requiredBuilding: BuildingType.mine,
    requiredBuildingLevel: 2,
    repairDuration: Duration(seconds: 7),
  ),
  TruckStageDef(
    stageIndex: 2,
    name: '3. Dört Sağlam Lastik',
    cost: {ResourceType.akce: 520, ResourceType.wood: 75, ResourceType.stone: 80, ResourceType.wheat: 35, ResourceType.honey: 8},
    requiredBuilding: BuildingType.depot,
    requiredBuildingLevel: 2,
    repairDuration: Duration(seconds: 8),
  ),
  TruckStageDef(
    stageIndex: 3,
    name: '4. Kabin İskeleti',
    cost: {ResourceType.akce: 700, ResourceType.wood: 95, ResourceType.stone: 95, ResourceType.bread: 4},
    requiredBuilding: BuildingType.wood,
    requiredBuildingLevel: 3,
    repairDuration: Duration(seconds: 9),
  ),
  TruckStageDef(
    stageIndex: 4,
    name: '5. Kaporta & Camlar',
    cost: {ResourceType.akce: 900, ResourceType.wood: 110, ResourceType.stone: 120, ResourceType.katmer: 3},
    requiredBuilding: BuildingType.houses,
    requiredBuildingLevel: 3,
    repairDuration: Duration(seconds: 10),
  ),
  TruckStageDef(
    stageIndex: 5,
    name: '6. Meşe Ahşap Kasa',
    cost: {ResourceType.akce: 1150, ResourceType.wood: 150, ResourceType.stone: 130, ResourceType.corn: 30},
    requiredBuilding: BuildingType.wood,
    requiredBuildingLevel: 4,
    repairDuration: Duration(seconds: 11),
  ),
  TruckStageDef(
    stageIndex: 6,
    name: '7. 1944 Motor & Kaput',
    cost: {ResourceType.akce: 1450, ResourceType.wood: 165, ResourceType.stone: 180, ResourceType.hinkal: 3},
    requiredBuilding: BuildingType.mine,
    requiredBuildingLevel: 4,
    repairDuration: Duration(seconds: 12),
  ),
  TruckStageDef(
    stageIndex: 7,
    name: '8. Orman Yeşili Boya',
    cost: {ResourceType.akce: 1750, ResourceType.wood: 190, ResourceType.stone: 190, ResourceType.sunflower: 25},
    requiredBuilding: BuildingType.market,
    requiredBuildingLevel: 4,
    repairDuration: Duration(seconds: 13),
  ),
  TruckStageDef(
    stageIndex: 8,
    name: '9. Ahıska Kilimi & Azık',
    cost: {ResourceType.akce: 2100, ResourceType.wood: 220, ResourceType.stone: 210, ResourceType.azikSandigi: 2},
    requiredBuilding: BuildingType.farm,
    requiredBuildingLevel: 5,
    repairDuration: Duration(seconds: 14),
  ),
  TruckStageDef(
    stageIndex: 9,
    name: '10. Farlar & Yeşil Ahıska Yolculuğu',
    cost: {ResourceType.akce: 2600, ResourceType.wood: 260, ResourceType.stone: 250, ResourceType.azikSandigi: 3},
    requiredBuilding: BuildingType.houses,
    requiredBuildingLevel: 5,
    repairDuration: Duration(seconds: 16),
  ),
];

/// Production zone runtime state (idle -> working -> ready).
enum ProdStatus { idle, working, ready }

class ProductionSlot {
  ProdStatus status;
  DateTime? startedAt;
  DateTime? readyAt;
  ResourceType? activeCrop; // Used by Farm

  ProductionSlot({
    this.status = ProdStatus.idle,
    this.startedAt,
    this.readyAt,
    this.activeCrop,
  });

  double progress(DateTime now) {
    if (status == ProdStatus.ready) return 1.0;
    if (status == ProdStatus.idle || startedAt == null || readyAt == null) return 0.0;
    final total = readyAt!.difference(startedAt!).inMilliseconds;
    if (total <= 0) return 1.0;
    return (now.difference(startedAt!).inMilliseconds / total).clamp(0.0, 1.0);
  }

  int remainingSeconds(DateTime now) {
    if (status != ProdStatus.working || readyAt == null) return 0;
    final ms = readyAt!.difference(now).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }
}

class ActiveConstruction {
  final BuildingType building;
  final int targetLevel;
  final DateTime startedAt;
  final DateTime finishesAt;

  ActiveConstruction({
    required this.building,
    required this.targetLevel,
    required this.startedAt,
    required this.finishesAt,
  });

  double progress(DateTime now) {
    final total = finishesAt.difference(startedAt).inMilliseconds;
    if (total <= 0) return 1.0;
    return (now.difference(startedAt).inMilliseconds / total).clamp(0.0, 1.0);
  }
}

class OutfitDef {
  final String id;
  final Gender gender;
  final String name;
  final String desc;
  final int cost;
  final int speedBonusPct;
  final String assetKey;

  const OutfitDef({
    required this.id,
    required this.gender,
    required this.name,
    required this.desc,
    required this.cost,
    required this.speedBonusPct,
    required this.assetKey,
  });
}

const List<OutfitDef> kOutfits = [
  OutfitDef(
    id: 'base',
    gender: Gender.erkek,
    name: 'Başlangıç Görünümü',
    desc: 'Seçtiğin orijinal Ahıska karakter kıyafeti',
    cost: 0,
    speedBonusPct: 0,
    assetKey: 'char_m_base',
  ),
  OutfitDef(
    id: 'mid',
    gender: Gender.erkek,
    name: 'Siyah Papax & Lacivert Zubun',
    desc: 'Gümüş kemer, siyah şalvar ve Kafkas çizmesi',
    cost: 180,
    speedBonusPct: 15,
    assetKey: 'char_m_mid',
  ),
  OutfitDef(
    id: 'royal',
    gender: Gender.erkek,
    name: 'Bayramlık Bordo Kaftan',
    desc: 'Altın işlemeli papax, bordo kaftan ve bayram çizmesi',
    cost: 380,
    speedBonusPct: 30,
    assetKey: 'char_m_royal',
  ),
  OutfitDef(
    id: 'base',
    gender: Gender.kadin,
    name: 'Başlangıç Görünümü',
    desc: 'Seçtiğin orijinal Ahıska karakter kıyafeti',
    cost: 0,
    speedBonusPct: 0,
    assetKey: 'char_f_base',
  ),
  OutfitDef(
    id: 'mid',
    gender: Gender.kadin,
    name: 'Desenli Yazma & Zümrüt Cepken',
    desc: 'Altın kolye, zümrüt üst ve bordo nakışlı etek',
    cost: 180,
    speedBonusPct: 15,
    assetKey: 'char_f_mid',
  ),
  OutfitDef(
    id: 'royal',
    gender: Gender.kadin,
    name: 'Gelinlik Leçek & Bordo Kadife',
    desc: 'Altın alınlık, ipek leçek ve sırmalı bordo kaftan',
    cost: 380,
    speedBonusPct: 30,
    assetKey: 'char_f_royal',
  ),
];

class ChatMessage {
  final String sender;
  final String text;
  final DateTime timestamp;
  const ChatMessage({required this.sender, required this.text, required this.timestamp});
}

class FamilyMember {
  final String name;
  final String relation;
  final String village;
  final bool confirmed;
  const FamilyMember({
    required this.name,
    required this.relation,
    required this.village,
    this.confirmed = true,
  });
}

/// 1944 Historical Story Scenes.
class StoryScene {
  final String date;
  final String title;
  final String text;
  final String assetPath;
  const StoryScene({
    required this.date,
    required this.title,
    required this.text,
    required this.assetPath,
  });
}

const List<StoryScene> kStoryScenes = [
  StoryScene(
    date: '1944 ÖNCESİ • YEŞİL AHISKA',
    title: 'Bereketli Vadiler, Tüten Ocaklar',
    text: 'Yüzyıllardır elma bahçeleri, taş-ahşap konakları ve bereketli dereleriyle huzur içinde yaşayan 248 Ahıska köyünde ocaklar hep umutla tüterdi…',
    assetPath: 'assets/pixar3d/story_01.webp',
  ),
  StoryScene(
    date: '14 KASIM 1944 • SÜRGÜN GECESİ',
    title: 'Bir Gecede Yollara Düşen Köyler',
    text: 'Soğuk bir Kasım gecesinde 248 köyden on binlerce Ahıskalı, sırtlarında yalnızca bir bohça ve yüreklerinde vatan sevgisiyle yola çıkarıldı.',
    assetPath: 'assets/pixar3d/story_02.webp',
  ),
  StoryScene(
    date: 'KASIM – ARALIK 1944 • BOZKIR TRENİ',
    title: 'Bir Ay Süren Karlı Yolculuk',
    text: 'Karlı dağlar ve uçsuz bucaksız bozkırlar boyunca ilerleyen trenlerde aileler dualar, türküler ve birbirine kenetlenerek ayakta kaldı.',
    assetPath: 'assets/pixar3d/story_03.webp',
  ),
  StoryScene(
    date: '14 ARALIK 1944 • YENİ BAŞLANGIÇ',
    title: 'İlk Ateşi Yak, Yeşil Ahıska\'ya Hazırlan',
    text: 'Kazakistan, Özbekistan ve Kırgızistan topraklarına inen Ahıskalılar sıfırdan köyler kurdu. Şimdi ocağını yak, köyünü büyüt ve 1944 kamyonetini onararak Yeşil Ahıska\'ya dön!',
    assetPath: 'assets/pixar3d/station_1944.webp',
  ),
];

/// Guided prerequisite quest chain (inspired by Hay Day & open-source village builders).
enum QuestGoalType {
  harvestCount,
  craftBread,
  fulfillOrders,
  catchFish,
  buildingLevel,
  truckStage,
  playerLevel,
}

class VillageQuest {
  final String id;
  final String icon;
  final String title;
  final String hint;
  final QuestGoalType goalType;
  final int target;
  final BuildingType? targetBuilding;
  final int akceReward;
  final int xpReward;

  const VillageQuest({
    required this.id,
    required this.icon,
    required this.title,
    required this.hint,
    required this.goalType,
    required this.target,
    this.targetBuilding,
    required this.akceReward,
    required this.xpReward,
  });
}

const List<VillageQuest> kVillageQuests = [
  VillageQuest(
    id: 'q1_first_harvest',
    icon: '🌾',
    title: 'İlk Hasadını Topla',
    hint: 'Tarlaya dokunup tohum ek, olgunlaşınca biç',
    goalType: QuestGoalType.harvestCount,
    target: 1,
    akceReward: 85,
    xpReward: 40,
  ),
  VillageQuest(
    id: 'q2_bake_bread',
    icon: '🍞',
    title: 'Ahıska Ekmeği Pişir',
    hint: 'Sipariş & Fırın menüsünden 1 Ahıska Ekmeği pişir',
    goalType: QuestGoalType.craftBread,
    target: 1,
    akceReward: 110,
    xpReward: 55,
  ),
  VillageQuest(
    id: 'q3_first_order',
    icon: '📋',
    title: 'Komşu Siparişini Teslim Et',
    hint: 'Komşu Siparişleri sekmesinden 1 sipariş teslim et',
    goalType: QuestGoalType.fulfillOrders,
    target: 1,
    akceReward: 130,
    xpReward: 65,
  ),
  VillageQuest(
    id: 'q4_catch_fish',
    icon: '🐟',
    title: 'Nehirde Alabalık Tut',
    hint: 'Sol alt köprüdeki balıkçılık iskelesine dokun',
    goalType: QuestGoalType.catchFish,
    target: 2,
    akceReward: 140,
    xpReward: 70,
  ),
  VillageQuest(
    id: 'q5_farm_lv2',
    icon: '🏗️',
    title: 'Tarlayı Sv.2 Yap',
    hint: 'Yapılar menüsünden Tarla & Bahçeyi yükselt',
    goalType: QuestGoalType.buildingLevel,
    target: 2,
    targetBuilding: BuildingType.farm,
    akceReward: 180,
    xpReward: 90,
  ),
  VillageQuest(
    id: 'q6_mine_lv2',
    icon: '⛏️',
    title: 'Maden Ocağını Sv.2 Yap',
    hint: 'Kamyonet dingili için Maden Ocağını Sv.2\'ye çıkar',
    goalType: QuestGoalType.buildingLevel,
    target: 2,
    targetBuilding: BuildingType.mine,
    akceReward: 220,
    xpReward: 110,
  ),
  VillageQuest(
    id: 'q7_truck_stage1',
    icon: '🛻',
    title: 'Kamyonetin 1. Aşamasını Onar',
    hint: 'Hangar önündeki 1944 kamyonetine dokun ve onar',
    goalType: QuestGoalType.truckStage,
    target: 1,
    akceReward: 320,
    xpReward: 150,
  ),
  VillageQuest(
    id: 'q8_level_5',
    icon: '⭐',
    title: 'Köy Lideri: Seviye 5',
    hint: 'Üretim, fırın ve siparişlerle Seviye 5\'e ulaş',
    goalType: QuestGoalType.playerLevel,
    target: 5,
    akceReward: 450,
    xpReward: 200,
  ),
];

/// World-space floating reward text rendered in Flame above tapped zones.
class FloatingRewardEvent {
  final String text;
  final double u;
  final double v;
  final DateTime createdAt;

  const FloatingRewardEvent({
    required this.text,
    required this.u,
    required this.v,
    required this.createdAt,
  });
}

