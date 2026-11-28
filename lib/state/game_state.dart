import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/game_models.dart';

class GameState extends ChangeNotifier {
  final Random _rng = Random();
  Timer? _ticker;

  // Player & Character Identity (100% locked once chosen — never swaps!)
  String playerName = 'Ahıskalı';
  String nickname = '';
  String village = 'Azgur';
  ExileRegion region = ExileRegion.kazakistan;
  Gender gender = Gender.erkek;
  int styleIndex = 8; // 0..19
  String equippedOutfitId = 'base';
  final Set<String> ownedOutfits = {'base'};
  bool onboardingCompleted = false;

  // Progression (Sv.1 -> Sv.20)
  int level = 1;
  int xp = 0;
  double energy = 100.0;
  bool campfireLit = true;
  int totalHarvests = 0;
  int totalOrdersCompleted = 0;

  // Inventory / Depot Resources
  final Map<ResourceType, int> resources = {
    ResourceType.akce: 360,
    ResourceType.wood: 45,
    ResourceType.stone: 35,
    ResourceType.wheat: 18,
    ResourceType.corn: 0,
    ResourceType.sunflower: 0,
    ResourceType.apple: 0,
    ResourceType.honey: 4,
    ResourceType.fish: 0,
    ResourceType.bread: 0,
    ResourceType.katmer: 0,
    ResourceType.hinkal: 0,
    ResourceType.azikSandigi: 0,
  };

  // All 7 Village Areas / Buildings (Sv.1 -> Sv.5)
  final Map<BuildingType, int> buildingLevels = {
    for (final b in BuildingType.values) b: 1,
  };

  // Timed Production Slots
  final ProductionSlot farmSlot = ProductionSlot(status: ProdStatus.idle);
  final ProductionSlot woodSlot = ProductionSlot(status: ProdStatus.ready);
  final ProductionSlot mineSlot = ProductionSlot(status: ProdStatus.ready);
  final ProductionSlot apiarySlot = ProductionSlot(status: ProdStatus.ready);
  ResourceType selectedSeed = ResourceType.wheat;

  // Active 3D Building Constructions
  final List<ActiveConstruction> constructions = [];

  // Active Kitchen Crafting Slot
  KitchenRecipe? activeCraft;
  DateTime? craftStartedAt;
  DateTime? craftReadyAt;

  // 10-Stage 1944 Pickup Truck Restoration
  int completedTruckStages = 0; // 0..10
  DateTime? truckRepairStart;
  DateTime? truckRepairEnd;

  // Dynamic Village Order Board (3 live Hay Day style neighbor orders)
  final List<VillageOrder> orders = [];
  int _orderSeq = 1;

  // Live 3-Channel Chat, Speech Bubble & Soy Ağacım
  String chatChannel = 'genel';
  final Map<String, List<ChatMessage>> chatMessages = {
    'genel': [
      ChatMessage(
        sender: 'Aksakallı Dede',
        text: 'Köy ocağınız daim, bereketiniz bol olsun evlatlarım!',
        timestamp: DateTime.now(),
      ),
      ChatMessage(
        sender: 'Zeynep (Vale)',
        text: 'İlk siparişleri teslim ettim, fırından taze ekmek kokusu geliyor!',
        timestamp: DateTime.now(),
      ),
    ],
    'koy': [
      ChatMessage(
        sender: 'Mehmet (Azgur)',
        text: 'Köyümüzden selamlar hemşehrim!',
        timestamp: DateTime.now(),
      ),
    ],
    'bolge': [
      ChatMessage(
        sender: 'Yusuf',
        text: 'Kamyonetin şasisini temizledik, sırada dingil var!',
        timestamp: DateTime.now(),
      ),
    ],
  };
  final List<FamilyMember> familyTree = [
    const FamilyMember(name: 'Aksakallı Dede', relation: 'Köy Büyüğü', village: 'Azgur'),
    const FamilyMember(name: 'Fatma Nine', relation: 'Büyükanne', village: 'Azgur'),
  ];

  String? speechBubbleText;
  DateTime? speechBubbleUntil;
  String? lastToast;
  DateTime? lastToastAt;

  // Smooth spatial emptying animation end-timestamps (used by Flame renderer)
  final Map<BuildingType, DateTime> emptyingUntil = {};

  GameState({bool startTicker = true}) {
    _refillOrders();
    if (startTicker) {
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick(DateTime.now()));
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String get displayName => nickname.trim().isNotEmpty ? '$playerName "$nickname"' : playerName;

  int res(ResourceType t) => resources[t] ?? 0;

  int buildingLevel(BuildingType b) => buildingLevels[b] ?? 1;

  int get depotCapacity => const [0, 100, 180, 300, 460, 650][buildingLevel(BuildingType.depot).clamp(1, 5)];

  double get marketPriceMultiplier => 1.0 + (buildingLevel(BuildingType.market) - 1) * 0.15;

  int get xpForNextLevel {
    final idx = (level - 1).clamp(0, kLevelTable.length - 1);
    return kLevelTable[idx].xpRequired;
  }

  double get xpProgress => (xp / max(1, xpForNextLevel)).clamp(0.0, 1.0);

  int get truckPercent => (completedTruckStages * 10).clamp(0, 100);

  bool get isTruckRestored => completedTruckStages >= kTruckStages.length;

  TruckStageDef? get nextTruckStage =>
      completedTruckStages < kTruckStages.length ? kTruckStages[completedTruckStages] : null;

  /// Character asset key that ALWAYS respects chosen styleIndex & equipped outfit.
  String get characterStandingAsset {
    final g = gender == Gender.erkek ? 'm' : 'f';
    if (equippedOutfitId == 'base') return 'assets/pixar3d/r3d_${g}_$styleIndex.webp';
    return 'assets/pixar3d/char_${g}_$equippedOutfitId.webp';
  }

  bool get has10FrameTeaSheet =>
      equippedOutfitId == 'base' &&
      ((gender == Gender.erkek && styleIndex == 8) || (gender == Gender.kadin && styleIndex == 1));

  bool get has10FrameWalkSheet =>
      equippedOutfitId == 'base' && gender == Gender.erkek && styleIndex == 8;

  void completeOnboarding({
    required String name,
    required String nick,
    required String selectedVillage,
    required ExileRegion selectedRegion,
    required Gender selectedGender,
    required int selectedStyle,
  }) {
    playerName = name.trim().isEmpty ? 'Ahıskalı' : name.trim();
    nickname = nick.trim();
    village = selectedVillage.trim().isEmpty ? 'Azgur' : selectedVillage.trim();
    region = selectedRegion;
    gender = selectedGender;
    styleIndex = selectedStyle.clamp(0, 19);
    onboardingCompleted = true;
    notifyListeners();
  }

  void _notifyToast(String msg) {
    lastToast = msg;
    lastToastAt = DateTime.now();
  }

  void _addResource(ResourceType type, int amount) {
    if (amount <= 0) return;
    if (type == ResourceType.akce) {
      resources[type] = res(type) + amount;
      return;
    }
    resources[type] = min(depotCapacity, res(type) + amount);
  }

  bool _canAfford(Map<ResourceType, int> cost) {
    for (final e in cost.entries) {
      if (res(e.key) < e.value) return false;
    }
    return true;
  }

  void _spend(Map<ResourceType, int> cost) {
    for (final e in cost.entries) {
      resources[e.key] = max(0, res(e.key) - e.value);
    }
  }

  void addXp(int amount) {
    xp += amount;
    while (level < 20 && xp >= xpForNextLevel) {
      xp -= xpForNextLevel;
      level += 1;
      energy = 100.0;
      final milestone = kLevelTable[level - 1];
      _addResource(ResourceType.akce, milestone.akceBonus);
      _notifyToast('Seviye $level! +${milestone.akceBonus} Akçe • ${milestone.unlockSummary}');
      _refillOrders();
    }
  }

  /// Main simulation tick (250ms in runtime, deterministic in unit tests).
  void tick(DateTime now) {
    bool changed = false;

    for (final slot in [farmSlot, woodSlot, mineSlot, apiarySlot]) {
      if (slot.status == ProdStatus.working && slot.readyAt != null && !now.isBefore(slot.readyAt!)) {
        slot.status = ProdStatus.ready;
        changed = true;
      }
    }

    // Complete finished building constructions
    for (int i = constructions.length - 1; i >= 0; i--) {
      final c = constructions[i];
      if (!now.isBefore(c.finishesAt)) {
        buildingLevels[c.building] = c.targetLevel;
        constructions.removeAt(i);
        addXp(45 * c.targetLevel);
        _notifyToast('${c.building.icon} ${c.building.label} Seviye ${c.targetLevel} tamamlandı!');
        changed = true;
      }
    }

    // Complete kitchen crafting
    if (activeCraft != null && craftReadyAt != null && !now.isBefore(craftReadyAt!)) {
      final rec = activeCraft!;
      _addResource(rec.output, rec.outputQty);
      addXp(rec.xpReward);
      _notifyToast('${rec.output.icon} ${rec.output.label} pişti (+${rec.outputQty})!');
      activeCraft = null;
      craftStartedAt = null;
      craftReadyAt = null;
      changed = true;
    }

    // Complete 1944 Truck stage repair
    if (truckRepairEnd != null && !now.isBefore(truckRepairEnd!)) {
      final stage = nextTruckStage;
      completedTruckStages = min(kTruckStages.length, completedTruckStages + 1);
      truckRepairStart = null;
      truckRepairEnd = null;
      addXp(95 + completedTruckStages * 25);
      _notifyToast('🛻 ${stage?.name ?? "Kamyonet"} tamamlandı! (%$truckPercent)');
      changed = true;
    }

    // Passive campfire energy recovery
    if (campfireLit && energy < 100.0) {
      energy = min(100.0, energy + 1.25);
      changed = true;
    }

    // Clear expired speech bubble
    if (speechBubbleUntil != null && !now.isBefore(speechBubbleUntil!)) {
      speechBubbleText = null;
      speechBubbleUntil = null;
      changed = true;
    }

    if (changed) notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // FARMING (4 Crops unlocked by level + 5-level Farm speed & yield scaling)
  // ---------------------------------------------------------------------------
  void selectSeed(ResourceType crop) {
    final def = kCropDefs.firstWhere((c) => c.resource == crop, orElse: () => kCropDefs.first);
    if (level < def.unlockLevel) {
      _notifyToast('${def.resource.label} Seviye ${def.unlockLevel}\'de açılır!');
      notifyListeners();
      return;
    }
    selectedSeed = crop;
    notifyListeners();
  }

  String interactFarm({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    if (farmSlot.status == ProdStatus.ready) {
      final cropType = farmSlot.activeCrop ?? ResourceType.wheat;
      final def = kCropDefs.firstWhere((c) => c.resource == cropType, orElse: () => kCropDefs.first);
      final lv = buildingLevel(BuildingType.farm);
      final gain = def.baseYield + (lv - 1) * 4;
      _addResource(cropType, gain);
      totalHarvests += 1;
      farmSlot.status = ProdStatus.idle;
      farmSlot.startedAt = null;
      farmSlot.readyAt = null;
      emptyingUntil[BuildingType.farm] = now.add(const Duration(milliseconds: 900));
      addXp(def.xpReward + lv * 4);
      final msg = '+$gain ${cropType.icon} ${cropType.label} hasat edildi!';
      _notifyToast(msg);
      notifyListeners();
      return msg;
    }
    if (farmSlot.status == ProdStatus.idle) {
      final def = kCropDefs.firstWhere((c) => c.resource == selectedSeed, orElse: () => kCropDefs.first);
      if (def.seedCost > 0 && res(ResourceType.akce) < def.seedCost) {
        final msg = '${def.resource.label} tohumu için ${def.seedCost} Akçe gerekli!';
        _notifyToast(msg);
        notifyListeners();
        return msg;
      }
      if (def.seedCost > 0) _spend({ResourceType.akce: def.seedCost});
      final lv = buildingLevel(BuildingType.farm);
      final speedFactor = max(0.55, 1.0 - (lv - 1) * 0.10);
      final dur = Duration(milliseconds: (def.growDuration.inMilliseconds * speedFactor).round());
      farmSlot.activeCrop = def.resource;
      farmSlot.status = ProdStatus.working;
      farmSlot.startedAt = now;
      farmSlot.readyAt = now.add(dur);
      notifyListeners();
      return '${def.resource.label} ekildi';
    }
    final rem = farmSlot.remainingSeconds(now);
    return 'Olgunlaşıyor ($rem sn)';
  }

  // ---------------------------------------------------------------------------
  // WOOD, MINE, APIARY, FISHING
  // ---------------------------------------------------------------------------
  String interactProduction(BuildingType b, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final slot = switch (b) {
      BuildingType.wood => woodSlot,
      BuildingType.mine => mineSlot,
      BuildingType.apiary => apiarySlot,
      _ => null,
    };
    if (slot == null) return '';

    final lv = buildingLevel(b);
    final resType = switch (b) {
      BuildingType.wood => ResourceType.wood,
      BuildingType.mine => ResourceType.stone,
      BuildingType.apiary => ResourceType.honey,
      _ => ResourceType.wood,
    };

    if (slot.status == ProdStatus.ready) {
      final gain = switch (b) {
        BuildingType.wood => 7 + lv * 4,
        BuildingType.mine => 6 + lv * 4,
        BuildingType.apiary => 3 + lv * 2,
        _ => 5,
      };
      _addResource(resType, gain);
      slot.status = ProdStatus.idle;
      slot.startedAt = null;
      slot.readyAt = null;
      emptyingUntil[b] = now.add(const Duration(milliseconds: 900));
      addXp(18 + lv * 5);
      final msg = '+$gain ${resType.icon} ${resType.label} toplandı!';
      _notifyToast(msg);
      notifyListeners();
      return msg;
    }

    if (slot.status == ProdStatus.idle) {
      final energyCost = b == BuildingType.mine ? 10 : (b == BuildingType.wood ? 8 : 6);
      if (energy < energyCost) {
        const msg = 'Enerjin az! Ocak başında biraz dinlen.';
        _notifyToast(msg);
        notifyListeners();
        return msg;
      }
      energy = max(0, energy - energyCost);
      final baseSec = b == BuildingType.apiary ? 10 : (b == BuildingType.mine ? 9 : 8);
      final durSec = max(4, baseSec - (lv - 1));
      slot.status = ProdStatus.working;
      slot.startedAt = now;
      slot.readyAt = now.add(Duration(seconds: durSec));
      notifyListeners();
      return '${b.label} çalışıyor';
    }

    return 'Devam ediyor (${slot.remainingSeconds(now)} sn)';
  }

  String catchFish() {
    if (energy < 6) {
      const msg = 'Balık tutmak için enerjin az!';
      _notifyToast(msg);
      notifyListeners();
      return msg;
    }
    energy = max(0, energy - 6);
    final qty = 1 + (level >= 4 ? 1 : 0);
    _addResource(ResourceType.fish, qty);
    addXp(16);
    final msg = '+$qty 🐟 Nehir Alabalığı tutuldu!';
    _notifyToast(msg);
    notifyListeners();
    return msg;
  }

  // ---------------------------------------------------------------------------
  // KÖY MUTFAĞI / FIRIN (Hay Day Crafting Chain)
  // ---------------------------------------------------------------------------
  bool startCrafting(KitchenRecipe recipe, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    if (activeCraft != null) {
      _notifyToast('Fırında şu an ${activeCraft!.output.label} pişiyor!');
      notifyListeners();
      return false;
    }
    if (level < recipe.unlockLevel) {
      _notifyToast('${recipe.output.label} Seviye ${recipe.unlockLevel}\'de açılır!');
      notifyListeners();
      return false;
    }
    if (!_canAfford(recipe.ingredients)) {
      _notifyToast('${recipe.output.label} için malzemeler yetersiz!');
      notifyListeners();
      return false;
    }
    _spend(recipe.ingredients);
    activeCraft = recipe;
    craftStartedAt = now;
    craftReadyAt = now.add(recipe.craftDuration);
    _notifyToast('${recipe.output.icon} ${recipe.output.label} fırına verildi!');
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // VILLAGE ORDER BOARD (Hay Day Dynamic Orders)
  // ---------------------------------------------------------------------------
  void _refillOrders() {
    const customers = [
      ('Aksakallı Dede', 'Azgur'),
      ('Fatma Nine', 'Vale'),
      ('Demirci Yusuf', 'Zarzma'),
      ('Zeynep Hanım', 'Hırtız'),
      ('Kamil Usta', 'Adıgön'),
      ('Süleyman Dayı', 'Aspinza'),
    ];
    while (orders.length < 3) {
      final (who, vil) = customers[_rng.nextInt(customers.length)];
      final reqs = <ResourceType, int>{};
      final pool = <ResourceType>[
        ResourceType.wheat,
        ResourceType.wood,
        ResourceType.stone,
        ResourceType.honey,
        ResourceType.bread,
        if (level >= 2) ResourceType.corn,
        if (level >= 2) ResourceType.fish,
        if (level >= 3) ResourceType.katmer,
        if (level >= 4) ResourceType.sunflower,
        if (level >= 5) ResourceType.hinkal,
      ];
      final count = level >= 3 ? 2 : 1;
      for (int i = 0; i < count; i++) {
        final item = pool[_rng.nextInt(pool.length)];
        final qty = switch (item) {
          ResourceType.wheat || ResourceType.wood || ResourceType.stone => 4 + level * 2,
          ResourceType.corn || ResourceType.sunflower => 3 + level,
          ResourceType.honey || ResourceType.fish => 2 + (level ~/ 2),
          _ => 1 + (level ~/ 4),
        };
        reqs[item] = (reqs[item] ?? 0) + qty;
      }
      int baseValue = 0;
      for (final e in reqs.entries) {
        baseValue += e.key.baseSellPrice * e.value;
      }
      final akce = (baseValue * 1.28 * marketPriceMultiplier).round();
      final xpGain = 22 + reqs.length * 14 + level * 4;
      orders.add(VillageOrder(
        id: 'ord_${_orderSeq++}',
        customerName: who,
        villageName: vil,
        requirements: reqs,
        akceReward: akce,
        xpReward: xpGain,
      ));
    }
  }

  bool fulfillOrder(String orderId) {
    final idx = orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return false;
    final ord = orders[idx];
    if (!_canAfford(ord.requirements)) {
      _notifyToast('Sipariş için ürünler henüz eksik!');
      notifyListeners();
      return false;
    }
    _spend(ord.requirements);
    _addResource(ResourceType.akce, ord.akceReward);
    addXp(ord.xpReward);
    totalOrdersCompleted += 1;
    orders.removeAt(idx);
    _refillOrders();
    _notifyToast('Sipariş teslim edildi! +${ord.akceReward} 🪙 +${ord.xpReward} XP');
    notifyListeners();
    return true;
  }

  bool sellResource(ResourceType type, int qty) {
    if (res(type) < qty || qty <= 0) return false;
    _spend({type: qty});
    final gain = (type.baseSellPrice * qty * marketPriceMultiplier).round();
    _addResource(ResourceType.akce, gain);
    addXp(10);
    _notifyToast('$qty ${type.label} satıldı (+$gain 🪙)');
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // 5-LEVEL BUILDING UPGRADES (All 7 areas)
  // ---------------------------------------------------------------------------
  Map<ResourceType, int> upgradeCost(BuildingType b) {
    final lv = buildingLevel(b);
    return switch (b) {
      BuildingType.farm => {ResourceType.akce: lv * 65, ResourceType.wood: lv * 14, ResourceType.stone: lv * 8},
      BuildingType.wood => {ResourceType.akce: lv * 65, ResourceType.wood: lv * 10, ResourceType.stone: lv * 12},
      BuildingType.mine => {ResourceType.akce: lv * 70, ResourceType.wood: lv * 14, ResourceType.stone: lv * 10},
      BuildingType.apiary => {ResourceType.akce: lv * 60, ResourceType.wood: lv * 14, ResourceType.stone: lv * 6},
      BuildingType.houses => {ResourceType.akce: lv * 80, ResourceType.wood: lv * 18, ResourceType.stone: lv * 14},
      BuildingType.depot => {ResourceType.akce: lv * 75, ResourceType.wood: lv * 18, ResourceType.stone: lv * 12},
      BuildingType.market => {ResourceType.akce: lv * 70, ResourceType.wood: lv * 14, ResourceType.stone: lv * 10},
    };
  }

  bool startBuildingUpgrade(BuildingType b, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final lv = buildingLevel(b);
    if (lv >= 5) {
      _notifyToast('${b.label} zaten maksimum seviyede (Sv.5)!');
      notifyListeners();
      return false;
    }
    if (constructions.any((c) => c.building == b)) {
      _notifyToast('${b.label} şu an inşa ediliyor!');
      notifyListeners();
      return false;
    }
    final cost = upgradeCost(b);
    if (!_canAfford(cost)) {
      _notifyToast('${b.label} yükseltmesi için kaynak yetersiz!');
      notifyListeners();
      return false;
    }
    _spend(cost);
    constructions.add(ActiveConstruction(
      building: b,
      targetLevel: lv + 1,
      startedAt: now,
      finishesAt: now.add(Duration(seconds: 3 + lv)),
    ));
    _notifyToast('🏗️ ${b.label} Sv.${lv + 1} inşaatı başladı!');
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // 10-STAGE HARD 1944 PICKUP TRUCK RESTORATION
  // ---------------------------------------------------------------------------
  bool startNextTruckRepair({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    if (truckRepairEnd != null) return false;
    final stage = nextTruckStage;
    if (stage == null) return false;
    if (stage.requiredBuilding != null &&
        buildingLevel(stage.requiredBuilding!) < stage.requiredBuildingLevel) {
      _notifyToast('Önce ${stage.requiredBuilding!.label} Sv.${stage.requiredBuildingLevel} olmalı!');
      notifyListeners();
      return false;
    }
    if (!_canAfford(stage.cost)) {
      _notifyToast('Bu ağır kamyonet aşaması için kaynakların yetersiz!');
      notifyListeners();
      return false;
    }
    _spend(stage.cost);
    truckRepairStart = now;
    truckRepairEnd = now.add(stage.repairDuration);
    _notifyToast('🔧 ${stage.name} onarımı başladı!');
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // OUTFITS, LIVE CHAT, EMOTES, SOY AĞACIM
  // ---------------------------------------------------------------------------
  bool buyOrEquipOutfit(String outfitId) {
    final def = kOutfits.firstWhere(
      (o) => o.id == outfitId && o.gender == gender,
      orElse: () => kOutfits.first,
    );
    if (!ownedOutfits.contains(outfitId)) {
      if (res(ResourceType.akce) < def.cost) {
        _notifyToast('Yetersiz Akçe!');
        notifyListeners();
        return false;
      }
      _spend({ResourceType.akce: def.cost});
      ownedOutfits.add(outfitId);
    }
    equippedOutfitId = outfitId;
    _notifyToast('${def.name} giyildi!');
    notifyListeners();
    return true;
  }

  void sendChatMessage(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final now = DateTime.now();
    chatMessages.putIfAbsent(chatChannel, () => []).add(
      ChatMessage(sender: displayName, text: clean, timestamp: now),
    );
    speechBubbleText = clean;
    speechBubbleUntil = now.add(const Duration(seconds: 5));
    notifyListeners();
  }

  void triggerEmote(String emoji, String phrase) {
    speechBubbleText = '$emoji $phrase';
    speechBubbleUntil = DateTime.now().add(const Duration(seconds: 4));
    notifyListeners();
  }

  void addFamilyMember(String name, String relation) {
    final n = name.trim();
    if (n.isEmpty) return;
    familyTree.add(FamilyMember(
      name: n,
      relation: relation.trim().isEmpty ? 'Akraba' : relation.trim(),
      village: village,
      confirmed: false,
    ));
    _notifyToast('$n Soy Ağacına eklendi!');
    notifyListeners();
  }
}
