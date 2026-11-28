import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_models.dart';

class GameState extends ChangeNotifier {
  static const String _storageKey = 'ahiska_koye_donus_save_v1';

  final Random _rng = Random();
  final bool enablePersistence;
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
  int totalBreadCrafted = 0;
  int totalFishCaught = 0;
  final Set<String> claimedQuestIds = {};

  // World-space floating "+12 🌾 +24 XP" popups rendered in Flame
  final List<FloatingRewardEvent> floatingEvents = [];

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

  GameState({bool startTicker = true, this.enablePersistence = false}) {
    _refillOrders();
    if (startTicker) {
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick(DateTime.now()));
    }
  }

  void spawnFloatingReward(String text, double u, double v, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    floatingEvents.add(FloatingRewardEvent(text: text, u: u, v: v, createdAt: now));
    if (floatingEvents.length > 16) {
      floatingEvents.removeRange(0, floatingEvents.length - 16);
    }
  }

  void _scheduleSave() {
    if (enablePersistence) {
      unawaited(saveToStorage());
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
    _scheduleSave();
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
      if (rec.output == ResourceType.bread) totalBreadCrafted += rec.outputQty;
      addXp(rec.xpReward);
      spawnFloatingReward('+${rec.outputQty} ${rec.output.icon}  +${rec.xpReward} XP', 0.485, 0.215, nowOverride: now);
      _notifyToast('${rec.output.icon} ${rec.output.label} pişti (+${rec.outputQty})!');
      activeCraft = null;
      craftStartedAt = null;
      craftReadyAt = null;
      _scheduleSave();
      changed = true;
    }

    // Complete 1944 Truck stage repair
    if (truckRepairEnd != null && !now.isBefore(truckRepairEnd!)) {
      final stage = nextTruckStage;
      completedTruckStages = min(kTruckStages.length, completedTruckStages + 1);
      truckRepairStart = null;
      truckRepairEnd = null;
      final xpGain = 95 + completedTruckStages * 25;
      addXp(xpGain);
      spawnFloatingReward('🛻 %$truckPercent  +$xpGain XP', 0.468, 0.870, nowOverride: now);
      _notifyToast('🛻 ${stage?.name ?? "Kamyonet"} tamamlandı! (%$truckPercent)');
      _scheduleSave();
      changed = true;
    }

    // Passive campfire energy recovery
    if (campfireLit && energy < 100.0) {
      energy = min(100.0, energy + 1.25);
      changed = true;
    }

    // Clear expired speech bubble & floating reward events
    if (speechBubbleUntil != null && !now.isBefore(speechBubbleUntil!)) {
      speechBubbleText = null;
      speechBubbleUntil = null;
      changed = true;
    }
    floatingEvents.removeWhere((e) => now.difference(e.createdAt).inMilliseconds > 1700);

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
    _scheduleSave();
    notifyListeners();
  }

  String interactFarm({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    if (farmSlot.status == ProdStatus.ready) {
      final cropType = farmSlot.activeCrop ?? ResourceType.wheat;
      final def = kCropDefs.firstWhere((c) => c.resource == cropType, orElse: () => kCropDefs.first);
      final lv = buildingLevel(BuildingType.farm);
      final gain = def.baseYield + (lv - 1) * 4;
      final xpGain = def.xpReward + lv * 4;
      _addResource(cropType, gain);
      totalHarvests += 1;
      farmSlot.status = ProdStatus.idle;
      farmSlot.startedAt = null;
      farmSlot.readyAt = null;
      emptyingUntil[BuildingType.farm] = now.add(const Duration(milliseconds: 900));
      addXp(xpGain);
      spawnFloatingReward('+$gain ${cropType.icon}  +$xpGain XP', 0.175, 0.340, nowOverride: now);
      final msg = '+$gain ${cropType.icon} ${cropType.label} hasat edildi!';
      _notifyToast(msg);
      _scheduleSave();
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
      final msg = '${def.resource.icon} ${def.resource.label} ekildi (${dur.inSeconds} sn)';
      _notifyToast(msg);
      _scheduleSave();
      notifyListeners();
      return msg;
    }
    final rem = farmSlot.remainingSeconds(now);
    final msg = '🌾 Olgunlaşıyor ($rem sn)';
    _notifyToast(msg);
    notifyListeners();
    return msg;
  }

  /// Plants a single 3D isometric soil plot (used by swipe-to-plant farming).
  bool plantSinglePlot(ResourceType crop, {DateTime? nowOverride}) {
    final def = kCropDefs.firstWhere((c) => c.resource == crop, orElse: () => kCropDefs.first);
    if (level < def.unlockLevel) {
      _notifyToast('${def.resource.label} Seviye ${def.unlockLevel}\'de açılır!');
      notifyListeners();
      return false;
    }
    final perPlotCost = (def.seedCost / 3).ceil();
    if (perPlotCost > 0 && res(ResourceType.akce) < perPlotCost) {
      _notifyToast('${def.resource.label} tohumu için $perPlotCost Akçe gerekli!');
      notifyListeners();
      return false;
    }
    if (perPlotCost > 0) _spend({ResourceType.akce: perPlotCost});
    selectedSeed = crop;
    _scheduleSave();
    notifyListeners();
    return true;
  }

  /// Harvests a single ripe 3D isometric soil plot with the sickle (Orak).
  void harvestSinglePlot(ResourceType crop, double u, double v, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final def = kCropDefs.firstWhere((c) => c.resource == crop, orElse: () => kCropDefs.first);
    final lv = buildingLevel(BuildingType.farm);
    final gain = max(1, ((def.baseYield + (lv - 1) * 2) / 3).round());
    final xpGain = max(3, (def.xpReward / 3).round() + lv);
    _addResource(crop, gain);
    totalHarvests += 1;
    addXp(xpGain);
    spawnFloatingReward('+$gain ${crop.icon} +$xpGain XP', u, v, nowOverride: now);
    _scheduleSave();
    notifyListeners();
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
      final xpGain = 18 + lv * 5;
      _addResource(resType, gain);
      slot.status = ProdStatus.idle;
      slot.startedAt = null;
      slot.readyAt = null;
      emptyingUntil[b] = now.add(const Duration(milliseconds: 900));
      addXp(xpGain);
      final (u, v) = switch (b) {
        BuildingType.wood => (0.845, 0.420),
        BuildingType.mine => (0.765, 0.220),
        BuildingType.apiary => (0.875, 0.785),
        _ => (0.50, 0.50),
      };
      spawnFloatingReward('+$gain ${resType.icon}  +$xpGain XP', u, v, nowOverride: now);
      final msg = '+$gain ${resType.icon} ${resType.label} toplandı!';
      _notifyToast(msg);
      _scheduleSave();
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
      final msg = '${b.icon} ${b.label} başladı ($durSec sn)';
      _notifyToast(msg);
      _scheduleSave();
      notifyListeners();
      return msg;
    }

    final rem = slot.remainingSeconds(now);
    final msg = '${b.icon} ${b.label} devam ediyor ($rem sn)';
    _notifyToast(msg);
    notifyListeners();
    return msg;
  }

  String catchFish({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    if (energy < 6) {
      const msg = 'Balık tutmak için enerjin az!';
      _notifyToast(msg);
      notifyListeners();
      return msg;
    }
    energy = max(0, energy - 6);
    final qty = 1 + (level >= 4 ? 1 : 0);
    _addResource(ResourceType.fish, qty);
    totalFishCaught += qty;
    addXp(16);
    spawnFloatingReward('+$qty 🐟  +16 XP', 0.185, 0.830, nowOverride: now);
    final msg = '+$qty 🐟 Nehir Alabalığı tutuldu!';
    _notifyToast(msg);
    _scheduleSave();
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
    final bLv = buildingLevel(BuildingType.bakery);
    final speedFactor = max(0.52, 1.0 - (bLv - 1) * 0.12);
    final dur = Duration(milliseconds: (recipe.craftDuration.inMilliseconds * speedFactor).round());
    activeCraft = recipe;
    craftStartedAt = now;
    craftReadyAt = now.add(dur);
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
      BuildingType.bakery => {ResourceType.akce: lv * 70, ResourceType.wood: lv * 12, ResourceType.stone: lv * 16},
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
    _scheduleSave();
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
    _scheduleSave();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // PREREQUISITE QUEST CHAIN (Hay Day / RPG Village Guide)
  // ---------------------------------------------------------------------------
  VillageQuest? get activeQuest {
    for (final q in kVillageQuests) {
      if (!claimedQuestIds.contains(q.id)) return q;
    }
    return null;
  }

  int questProgress(VillageQuest q) {
    return switch (q.goalType) {
      QuestGoalType.harvestCount => totalHarvests,
      QuestGoalType.craftBread => totalBreadCrafted,
      QuestGoalType.fulfillOrders => totalOrdersCompleted,
      QuestGoalType.catchFish => totalFishCaught,
      QuestGoalType.buildingLevel =>
        q.targetBuilding != null ? buildingLevel(q.targetBuilding!) : 1,
      QuestGoalType.truckStage => completedTruckStages,
      QuestGoalType.playerLevel => level,
    };
  }

  bool isQuestReady(VillageQuest q) =>
      !claimedQuestIds.contains(q.id) && questProgress(q) >= q.target;

  bool claimQuest(String questId) {
    final q = kVillageQuests.where((e) => e.id == questId).firstOrNull;
    if (q == null || !isQuestReady(q)) return false;
    claimedQuestIds.add(q.id);
    _addResource(ResourceType.akce, q.akceReward);
    addXp(q.xpReward);
    spawnFloatingReward('🎯 +${q.akceReward} 🪙  +${q.xpReward} XP', 0.485, 0.450);
    _notifyToast('🎯 Görev tamamlandı! +${q.akceReward} 🪙 +${q.xpReward} XP');
    _scheduleSave();
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // AUTO-SAVE & OFFLINE PROGRESSION (SharedPreferences JSON)
  // ---------------------------------------------------------------------------
  Map<String, dynamic> _encodeSlot(ProductionSlot s) => {
        'status': s.status.name,
        'startedAt': s.startedAt?.millisecondsSinceEpoch,
        'readyAt': s.readyAt?.millisecondsSinceEpoch,
        'activeCrop': s.activeCrop?.name,
      };

  void _decodeSlot(ProductionSlot s, Map<String, dynamic>? m) {
    if (m == null) return;
    s.status = ProdStatus.values.firstWhere(
      (e) => e.name == m['status'],
      orElse: () => s.status,
    );
    final st = m['startedAt'] as int?;
    final rd = m['readyAt'] as int?;
    s.startedAt = st != null ? DateTime.fromMillisecondsSinceEpoch(st) : null;
    s.readyAt = rd != null ? DateTime.fromMillisecondsSinceEpoch(rd) : null;
    final cropName = m['activeCrop'] as String?;
    s.activeCrop = cropName != null
        ? ResourceType.values.where((r) => r.name == cropName).firstOrNull
        : null;
  }

  Map<String, dynamic> toJson() => {
        'playerName': playerName,
        'nickname': nickname,
        'village': village,
        'region': region.name,
        'gender': gender.name,
        'styleIndex': styleIndex,
        'equippedOutfitId': equippedOutfitId,
        'ownedOutfits': ownedOutfits.toList(),
        'onboardingCompleted': onboardingCompleted,
        'level': level,
        'xp': xp,
        'energy': energy,
        'totalHarvests': totalHarvests,
        'totalOrdersCompleted': totalOrdersCompleted,
        'totalBreadCrafted': totalBreadCrafted,
        'totalFishCaught': totalFishCaught,
        'claimedQuestIds': claimedQuestIds.toList(),
        'selectedSeed': selectedSeed.name,
        'completedTruckStages': completedTruckStages,
        'truckRepairStart': truckRepairStart?.millisecondsSinceEpoch,
        'truckRepairEnd': truckRepairEnd?.millisecondsSinceEpoch,
        'resources': {for (final e in resources.entries) e.key.name: e.value},
        'buildingLevels': {for (final e in buildingLevels.entries) e.key.name: e.value},
        'farmSlot': _encodeSlot(farmSlot),
        'woodSlot': _encodeSlot(woodSlot),
        'mineSlot': _encodeSlot(mineSlot),
        'apiarySlot': _encodeSlot(apiarySlot),
        'constructions': constructions
            .map((c) => {
                  'building': c.building.name,
                  'targetLevel': c.targetLevel,
                  'startedAt': c.startedAt.millisecondsSinceEpoch,
                  'finishesAt': c.finishesAt.millisecondsSinceEpoch,
                })
            .toList(),
        'activeCraftId': activeCraft?.id,
        'craftStartedAt': craftStartedAt?.millisecondsSinceEpoch,
        'craftReadyAt': craftReadyAt?.millisecondsSinceEpoch,
      };

  void loadFromJson(Map<String, dynamic> data, {DateTime? nowOverride}) {
    playerName = (data['playerName'] as String?) ?? playerName;
    nickname = (data['nickname'] as String?) ?? nickname;
    village = (data['village'] as String?) ?? village;
    region = ExileRegion.values.firstWhere(
      (e) => e.name == data['region'],
      orElse: () => ExileRegion.kazakistan,
    );
    gender = Gender.values.firstWhere(
      (e) => e.name == data['gender'],
      orElse: () => Gender.erkek,
    );
    styleIndex = ((data['styleIndex'] as int?) ?? styleIndex).clamp(0, 19);
    equippedOutfitId = (data['equippedOutfitId'] as String?) ?? 'base';
    ownedOutfits
      ..clear()
      ..add('base')
      ..addAll(((data['ownedOutfits'] as List?) ?? const []).whereType<String>());
    onboardingCompleted = (data['onboardingCompleted'] as bool?) ?? false;

    level = ((data['level'] as int?) ?? 1).clamp(1, 20);
    xp = max(0, (data['xp'] as int?) ?? 0);
    energy = ((data['energy'] as num?)?.toDouble() ?? 100.0).clamp(0.0, 100.0);
    totalHarvests = (data['totalHarvests'] as int?) ?? 0;
    totalOrdersCompleted = (data['totalOrdersCompleted'] as int?) ?? 0;
    totalBreadCrafted = (data['totalBreadCrafted'] as int?) ?? 0;
    totalFishCaught = (data['totalFishCaught'] as int?) ?? 0;
    claimedQuestIds
      ..clear()
      ..addAll(((data['claimedQuestIds'] as List?) ?? const []).whereType<String>());
    selectedSeed = ResourceType.values.firstWhere(
      (r) => r.name == data['selectedSeed'],
      orElse: () => ResourceType.wheat,
    );
    completedTruckStages = ((data['completedTruckStages'] as int?) ?? 0).clamp(0, kTruckStages.length);

    final trStart = data['truckRepairStart'] as int?;
    final trEnd = data['truckRepairEnd'] as int?;
    truckRepairStart = trStart != null ? DateTime.fromMillisecondsSinceEpoch(trStart) : null;
    truckRepairEnd = trEnd != null ? DateTime.fromMillisecondsSinceEpoch(trEnd) : null;

    final resMap = data['resources'] as Map?;
    if (resMap != null) {
      for (final r in ResourceType.values) {
        final v = resMap[r.name];
        if (v is int) resources[r] = v;
      }
    }
    final bMap = data['buildingLevels'] as Map?;
    if (bMap != null) {
      for (final b in BuildingType.values) {
        final v = bMap[b.name];
        if (v is int) buildingLevels[b] = v.clamp(1, 5);
      }
    }

    _decodeSlot(farmSlot, data['farmSlot'] as Map<String, dynamic>?);
    _decodeSlot(woodSlot, data['woodSlot'] as Map<String, dynamic>?);
    _decodeSlot(mineSlot, data['mineSlot'] as Map<String, dynamic>?);
    _decodeSlot(apiarySlot, data['apiarySlot'] as Map<String, dynamic>?);

    constructions.clear();
    final cList = data['constructions'] as List?;
    if (cList != null) {
      for (final item in cList.whereType<Map>()) {
        final b = BuildingType.values.where((e) => e.name == item['building']).firstOrNull;
        if (b != null) {
          constructions.add(ActiveConstruction(
            building: b,
            targetLevel: (item['targetLevel'] as int?) ?? 2,
            startedAt: DateTime.fromMillisecondsSinceEpoch((item['startedAt'] as int?) ?? 0),
            finishesAt: DateTime.fromMillisecondsSinceEpoch((item['finishesAt'] as int?) ?? 0),
          ));
        }
      }
    }

    final craftId = data['activeCraftId'] as String?;
    activeCraft = craftId != null
        ? kKitchenRecipes.where((r) => r.id == craftId).firstOrNull
        : null;
    final cs = data['craftStartedAt'] as int?;
    final cr = data['craftReadyAt'] as int?;
    craftStartedAt = cs != null ? DateTime.fromMillisecondsSinceEpoch(cs) : null;
    craftReadyAt = cr != null ? DateTime.fromMillisecondsSinceEpoch(cr) : null;

    // Catch up any offline timers (crops, oven, constructions, truck) immediately!
    tick(nowOverride ?? DateTime.now());
    notifyListeners();
  }

  Future<void> saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(toJson()));
    } catch (_) {
      // Ignore storage errors in restricted environments
    }
  }

  Future<bool> loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return false;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        loadFromJson(decoded);
        return true;
      }
    } catch (_) {
      // Ignore corrupt/missing save
    }
    return false;
  }

  Future<void> resetProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
    onboardingCompleted = false;
    level = 1;
    xp = 0;
    energy = 100.0;
    totalHarvests = 0;
    totalOrdersCompleted = 0;
    totalBreadCrafted = 0;
    totalFishCaught = 0;
    claimedQuestIds.clear();
    completedTruckStages = 0;
    truckRepairStart = null;
    truckRepairEnd = null;
    constructions.clear();
    activeCraft = null;
    craftStartedAt = null;
    craftReadyAt = null;
    equippedOutfitId = 'base';
    ownedOutfits
      ..clear()
      ..add('base');
    for (final b in BuildingType.values) {
      buildingLevels[b] = 1;
    }
    resources
      ..[ResourceType.akce] = 360
      ..[ResourceType.wood] = 45
      ..[ResourceType.stone] = 35
      ..[ResourceType.wheat] = 18
      ..[ResourceType.corn] = 0
      ..[ResourceType.sunflower] = 0
      ..[ResourceType.apple] = 0
      ..[ResourceType.honey] = 4
      ..[ResourceType.fish] = 0
      ..[ResourceType.bread] = 0
      ..[ResourceType.katmer] = 0
      ..[ResourceType.hinkal] = 0
      ..[ResourceType.azikSandigi] = 0;
    farmSlot.status = ProdStatus.idle;
    woodSlot.status = ProdStatus.ready;
    mineSlot.status = ProdStatus.ready;
    apiarySlot.status = ProdStatus.ready;
    orders.clear();
    _refillOrders();
    notifyListeners();
  }
}

