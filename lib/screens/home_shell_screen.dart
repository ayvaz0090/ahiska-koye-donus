import 'dart:ui';
import 'package:audioplayers/audioplayers.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../game/components/interactive_farm_component.dart';
import '../game/isometric_village_game.dart';
import '../models/game_models.dart';
import '../state/game_state.dart';

class HomeShellScreen extends StatefulWidget {
  final GameState gameState;

  const HomeShellScreen({super.key, required this.gameState});

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  static const List<(String, String)> _radioTracks = [
    ('Ahıska Babam', 'audio/ahiska_babam.mp3'),
    ('Ahıska Ceyranım', 'audio/ahiska_ceyranim.mp3'),
    ('Ahıska Oyun Havası', 'audio/ahiska_oyun_havasi.mp3'),
  ];

  late final IsometricVillageGame _game;
  final TextEditingController _chatCtrl = TextEditingController();
  final AudioPlayer _radioPlayer = AudioPlayer();

  bool _chatOpen = false;
  bool _truckBarOpen = false;
  bool _emoteBarOpen = false;
  bool _farmBarOpen = false;
  FarmToolMode _farmToolMode = FarmToolMode.seed;
  bool _radioPlaying = false;
  int _radioIdx = 0;

  GameState get gs => widget.gameState;

  @override
  void initState() {
    super.initState();
    _game = IsometricVillageGame(
      gameState: gs,
      onZoneTapped: _handleZoneTap,
      onCharacterTapped: _handleCharacterTap,
    );
    _radioPlayer.setReleaseMode(ReleaseMode.loop);
  }

  @override
  void dispose() {
    _chatCtrl.dispose();
    _radioPlayer.dispose();
    super.dispose();
  }

  Future<void> _toggleRadio() async {
    try {
      if (_radioPlaying) {
        await _radioPlayer.pause();
        setState(() => _radioPlaying = false);
      } else {
        await _radioPlayer.play(AssetSource(_radioTracks[_radioIdx].$2));
        setState(() => _radioPlaying = true);
      }
    } catch (_) {
      // Ignore audio errors on headless/restricted browsers
    }
  }

  Future<void> _nextRadioTrack() async {
    setState(() => _radioIdx = (_radioIdx + 1) % _radioTracks.length);
    if (_radioPlaying) {
      try {
        await _radioPlayer.play(AssetSource(_radioTracks[_radioIdx].$2));
      } catch (_) {}
    }
  }

  void _handleCharacterTap() {
    setState(() {
      _emoteBarOpen = !_emoteBarOpen;
      if (_emoteBarOpen) {
        _truckBarOpen = false;
        _farmBarOpen = false;
      }
    });
  }

  void _handleZoneTap(String zoneKey) {
    switch (zoneKey) {
      case 'farm':
        setState(() {
          _farmBarOpen = true;
          _truckBarOpen = false;
          _emoteBarOpen = false;
        });
        break;
      case 'bakery':
        _openOrdersKitchenSheet(initialTab: 1);
        break;
      case 'wood':
        gs.interactProduction(BuildingType.wood);
        break;
      case 'mine':
        gs.interactProduction(BuildingType.mine);
        break;
      case 'apiary':
        gs.interactProduction(BuildingType.apiary);
        break;
      case 'fishing':
        gs.catchFish();
        break;
      case 'truck':
        setState(() {
          _truckBarOpen = !_truckBarOpen;
          if (_truckBarOpen) {
            _emoteBarOpen = false;
            _farmBarOpen = false;
          }
        });
        break;
      case 'market':
        _openOrdersKitchenSheet(initialTab: 0);
        break;
      case 'depot':
        _openBagShopSheet(initialTab: 0);
        break;
      case 'houses':
        _openBuildingsSheet();
        break;
      case 'fire':
        gs.triggerEmote('🔥', 'Köy ocağı daim yansın!');
        break;
    }
  }

  bool get _shouldShowToast {
    if (gs.lastToast == null || gs.lastToastAt == null) return false;
    return DateTime.now().difference(gs.lastToastAt!).inMilliseconds < 3200;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: gs,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFF120905),
          body: Stack(
            children: [
              // 1. Live Flame 3D Isometric Village Canvas
              Positioned.fill(
                child: GameWidget(game: _game),
              ),

              // 2. Top-Left Profile Pill + Live Guided Quest Tracker
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                left: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildProfilePill(),
                    if (gs.activeQuest != null) ...[
                      const SizedBox(height: 6),
                      _buildActiveQuestPill(gs.activeQuest!),
                    ],
                  ],
                ),
              ),

              // 3. Top-Right Resource Strip + Ahıska Radio Pill
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                right: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildResourceStrip(),
                    const SizedBox(height: 6),
                    _buildRadioPill(),
                  ],
                ),
              ),

              // 4. Subtle Toast Banner (max 1-2 lines)
              if (_shouldShowToast)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 112,
                  left: 24,
                  right: 24,
                  child: Center(
                    child: _FrostedPill(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      borderColor: const Color(0xFFE5B454),
                      child: Text(
                        gs.lastToast!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFF3DC),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),

              // 4b. Right-Edge Floating Camera Controls (+, -, Focus Character)
              Positioned(
                right: 12,
                top: MediaQuery.of(context).size.height * 0.42,
                child: _buildCameraControls(),
              ),

              // 5. Bottom-Left Compact Chat Panel (NOT fullscreen!) + Seed Picker (Responsive)
              Positioned(
                left: 12,
                bottom: MediaQuery.of(context).padding.bottom + 12,
                child: Builder(
                  builder: (context) {
                    final compact = MediaQuery.of(context).size.width < 680;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_chatOpen) ...[
                          _buildCompactChatBox(),
                          const SizedBox(height: 8),
                        ],
                        if (compact) ...[
                          _buildSeedPicker(),
                          const SizedBox(height: 6),
                          _HudIconButton(
                            icon: '💬',
                            label: 'Sohbet',
                            active: _chatOpen,
                            onTap: () => setState(() => _chatOpen = !_chatOpen),
                          ),
                        ] else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _HudIconButton(
                                icon: '💬',
                                label: 'Sohbet',
                                active: _chatOpen,
                                onTap: () => setState(() => _chatOpen = !_chatOpen),
                              ),
                              const SizedBox(width: 8),
                              _buildSeedPicker(),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ),

              // 6. Bottom-Center Inline Truck Repair Bar OR Emote Bar OR Farm Seed/Sickle Bar
              if (_truckBarOpen || _emoteBarOpen || _farmBarOpen)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.of(context).padding.bottom + 76,
                  child: Center(
                    child: _truckBarOpen
                        ? _buildInlineTruckBar()
                        : (_farmBarOpen ? _buildFarmToolBar() : _buildEmoteBar()),
                  ),
                ),

              // 7. Bottom-Right 4-Button Cluster
              Positioned(
                right: 12,
                bottom: MediaQuery.of(context).padding.bottom + 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HudIconButton(
                      icon: '🏗️',
                      label: 'Yapılar',
                      badge: gs.constructions.isNotEmpty ? '${gs.constructions.length}' : null,
                      onTap: _openBuildingsSheet,
                    ),
                    const SizedBox(width: 8),
                    _HudIconButton(
                      icon: '📋',
                      label: 'Sipariş',
                      badge: gs.activeCraft != null ? '🔥' : '${gs.orders.length}',
                      onTap: () => _openOrdersKitchenSheet(initialTab: 0),
                    ),
                    const SizedBox(width: 8),
                    _HudIconButton(
                      icon: '🎒',
                      label: 'Çanta',
                      onTap: () => _openBagShopSheet(initialTab: 0),
                    ),
                    const SizedBox(width: 8),
                    _HudIconButton(
                      icon: '☰',
                      label: 'Menü',
                      onTap: _openMenuSheet,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraControls() {
    return _FrostedPill(
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _camBtn(Icons.add_rounded, 'Yakınlaştır', _game.zoomIn),
          const SizedBox(height: 4),
          _camBtn(Icons.remove_rounded, 'Uzaklaştır', _game.zoomOut),
          const SizedBox(height: 4),
          _camBtn(Icons.my_location_rounded, 'Karaktere Odaklan', _game.focusCharacter),
        ],
      ),
    );
  }

  Widget _camBtn(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0x55000000),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x55E5B454)),
          ),
          child: Icon(icon, color: const Color(0xFFFFE4A8), size: 17),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP HUD
  // ---------------------------------------------------------------------------
  Widget _buildProfilePill() {
    return GestureDetector(
      onTap: () => _openBagShopSheet(initialTab: 1),
      child: _FrostedPill(
        padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: Container(
                    width: 40,
                    height: 40,
                    color: const Color(0xFF3A2213),
                    child: Image.asset(
                      gs.characterStandingAsset,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text('👤', style: TextStyle(fontSize: 20)),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -4,
                  bottom: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5B454),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF2B160B), width: 1.5),
                    ),
                    child: Text(
                      '${gs.level}',
                      style: const TextStyle(
                        color: Color(0xFF241106),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  gs.displayName,
                  style: const TextStyle(
                    color: Color(0xFFFFF3DC),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${gs.village} • ${gs.region.shortName}',
                  style: const TextStyle(
                    color: Color(0xFFD9BE95),
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  width: 94,
                  height: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: gs.xpProgress,
                      backgroundColor: Colors.black45,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFE5B454)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveQuestPill(VillageQuest q) {
    final cur = gs.questProgress(q).clamp(0, q.target);
    final ready = gs.isQuestReady(q);
    return GestureDetector(
      onTap: () {
        if (ready) {
          gs.claimQuest(q.id);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${q.icon} ${q.title}: ${q.hint}'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      child: _FrostedPill(
        borderRadius: 16,
        borderColor: ready ? const Color(0xFF62E693) : const Color(0x99E5B454),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(q.icon, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 7),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  q.title,
                  style: const TextStyle(
                    color: Color(0xFFFFF3DC),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  ready ? 'Ödülü Al: +${q.akceReward} 🪙 +${q.xpReward} XP' : 'İlerleme: $cur / ${q.target}',
                  style: TextStyle(
                    color: ready ? const Color(0xFF9BF0AE) : const Color(0xFFD9BE95),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (ready) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B7A4B),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'AL',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResourceStrip() {
    return _FrostedPill(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          _resChip('🪙', gs.res(ResourceType.akce), const Color(0xFFFFD875)),
          _resChip('🪵', gs.res(ResourceType.wood), const Color(0xFFE0B489)),
          _resChip('🪨', gs.res(ResourceType.stone), const Color(0xFFCAD4DF)),
          _resChip('🌾', gs.res(ResourceType.wheat), const Color(0xFFF7DA7A)),
          _resChip('🍯', gs.res(ResourceType.honey), const Color(0xFFFFBE55)),
          _resChip('⚡', gs.energy.round(), const Color(0xFF8EF0A4)),
        ],
      ),
    );
  }

  Widget _buildRadioPill() {
    final trackTitle = _radioTracks[_radioIdx].$1;
    return _FrostedPill(
      borderRadius: 16,
      borderColor: _radioPlaying ? const Color(0xFF62E693) : const Color(0x99E5B454),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _toggleRadio,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_radioPlaying ? '🔊' : '📻', style: const TextStyle(fontSize: 14)),
                const SizedBox(width: 6),
                Text(
                  _radioPlaying ? trackTitle : 'Ahıska Radyosu',
                  style: TextStyle(
                    color: _radioPlaying ? const Color(0xFF9BF0AE) : const Color(0xFFFFF3DC),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _nextRadioTrack,
            child: const Icon(Icons.skip_next_rounded, color: Color(0xFFE5B454), size: 18),
          ),
        ],
      ),
    );
  }

  Widget _resChip(String icon, int val, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(icon, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 3),
        Text(
          '$val',
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BOTTOM-LEFT SEED PICKER & COMPACT CHAT
  // ---------------------------------------------------------------------------
  Widget _buildSeedPicker() {
    return _FrostedPill(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: kCropDefs.map((crop) {
          final locked = gs.level < crop.unlockLevel;
          final selected = gs.selectedSeed == crop.resource;
          return GestureDetector(
            onTap: () => gs.selectSeed(crop.resource),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF39A063).withValues(alpha: 0.85)
                    : Colors.black26,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? const Color(0xFFE5B454) : Colors.white12,
                  width: 1.2,
                ),
              ),
              child: Opacity(
                opacity: locked ? 0.45 : 1.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(crop.resource.icon, style: const TextStyle(fontSize: 15)),
                    Text(
                      locked ? 'Sv.${crop.unlockLevel}' : '${crop.growDuration.inSeconds}s',
                      style: const TextStyle(
                        color: Color(0xFFFFF3DC),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCompactChatBox() {
    final msgs = gs.chatMessages[gs.chatChannel] ?? const <ChatMessage>[];
    return SizedBox(
      width: 285,
      height: 225,
      child: _FrostedPill(
        padding: const EdgeInsets.all(10),
        borderRadius: 16,
        child: Column(
          children: [
            Row(
              children: [
                _chatTab('genel', 'Genel'),
                const SizedBox(width: 4),
                _chatTab('koy', gs.village),
                const SizedBox(width: 4),
                _chatTab('bolge', gs.region.shortName),
                const Spacer(),
                GestureDetector(
                  onTap: () => setState(() => _chatOpen = false),
                  child: const Icon(Icons.close, color: Color(0xFFD9BE95), size: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.builder(
                reverse: true,
                itemCount: msgs.length,
                itemBuilder: (context, idx) {
                  final m = msgs[msgs.length - 1 - idx];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFFF6ECDA)),
                        children: [
                          TextSpan(
                            text: '${m.sender}: ',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFE5B454),
                            ),
                          ),
                          TextSpan(text: m.text),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'Köye yaz...',
                      hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      filled: true,
                      fillColor: Colors.black38,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: _sendChat,
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => _sendChat(_chatCtrl.text),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B7A4B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.send, color: Colors.white, size: 16),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chatTab(String key, String label) {
    final active = gs.chatChannel == key;
    return GestureDetector(
      onTap: () => setState(() => gs.chatChannel = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE5B454) : Colors.black26,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: active ? const Color(0xFF261408) : const Color(0xFFD9BE95),
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  void _sendChat(String txt) {
    if (txt.trim().isEmpty) return;
    gs.sendChatMessage(txt);
    _chatCtrl.clear();
  }

  // ---------------------------------------------------------------------------
  // INLINE 1944 TRUCK REPAIR BAR (NO POPUP MODAL!) & QUICK EMOTE BAR
  // ---------------------------------------------------------------------------
  Widget _buildInlineTruckBar() {
    final stage = gs.nextTruckStage;
    final repairing = gs.truckRepairEnd != null && gs.truckRepairStart != null;
    double repairPct = 0.0;
    if (repairing) {
      final total = gs.truckRepairEnd!.difference(gs.truckRepairStart!).inMilliseconds;
      final elapsed = DateTime.now().difference(gs.truckRepairStart!).inMilliseconds;
      repairPct = total > 0 ? (elapsed / total).clamp(0.0, 1.0) : 1.0;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: _FrostedPill(
        borderRadius: 16,
        borderColor: const Color(0xFFE5B454),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  gs.isTruckRestored
                      ? '🛻 1944 Kamyoneti Hazır! Yeşil Ahıska Yolculuğu Açıldı (%100)'
                      : '🛻 1944 Kamyoneti • %${gs.truckPercent} (${gs.completedTruckStages}/10)',
                  style: const TextStyle(
                    color: Color(0xFFFFE4A8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => setState(() => _truckBarOpen = false),
                  child: const Icon(Icons.close, color: Color(0xFFD9BE95), size: 18),
                ),
              ],
            ),
            if (stage != null) ...[
              const SizedBox(height: 5),
              Text(
                stage.name +
                    (stage.requiredBuilding != null
                        ? '  •  Şart: ${stage.requiredBuilding!.label} Sv.${stage.requiredBuildingLevel}'
                        : ''),
                style: const TextStyle(color: Color(0xFFF6ECDA), fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              if (repairing)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: repairPct,
                    minHeight: 8,
                    backgroundColor: Colors.black45,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF39A063)),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: stage.cost.entries.map((e) {
                          final ok = gs.res(e.key) >= e.value;
                          return Text(
                            '${e.key.icon}${e.value}',
                            style: TextStyle(
                              color: ok ? const Color(0xFF9BF0AE) : const Color(0xFFFF8F8F),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B7A4B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => gs.startNextTruckRepair(),
                      child: const Text('Onar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmoteBar() {
    const emotes = [
      ('👋', 'Selam komşular!'),
      ('☕', 'Çay demlendi, buyurun!'),
      ('❤️', 'Bereketiniz bol olsun'),
      ('🌾', 'Hasat zamanı!'),
      ('🔥', 'Köy ocağı sönmesin'),
    ];
    return _FrostedPill(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...emotes.map((e) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  onTap: () {
                    gs.triggerEmote(e.$1, e.$2);
                    setState(() => _emoteBarOpen = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(e.$1, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              )),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => setState(() => _emoteBarOpen = false),
            child: const Icon(Icons.close, color: Color(0xFFD9BE95), size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildFarmToolBar() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: _FrostedPill(
        borderRadius: 18,
        borderColor: const Color(0xFFE5B454),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  _farmToolMode == FarmToolMode.sickle
                      ? '🌾 Orak Seçili — Olgun ekinlerin üzerinde gezdir!'
                      : '🌱 Tohum Seçili — Boş toprak karelerinin üzerinde gezdir!',
                  style: const TextStyle(
                    color: Color(0xFFFFE4A8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => setState(() => _farmBarOpen = false),
                  child: const Icon(Icons.close, color: Color(0xFFD9BE95), size: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                // Sickle / Orak Tool Button
                GestureDetector(
                  onTap: () {
                    setState(() => _farmToolMode = FarmToolMode.sickle);
                    _game.setFarmToolMode(FarmToolMode.sickle);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _farmToolMode == FarmToolMode.sickle
                          ? const Color(0xFFD69828)
                          : Colors.black38,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: _farmToolMode == FarmToolMode.sickle
                            ? const Color(0xFFFFF0B8)
                            : const Color(0x55E5B454),
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      '🔪 Orak (Biç)',
                      style: TextStyle(
                        color: _farmToolMode == FarmToolMode.sickle
                            ? const Color(0xFF241106)
                            : const Color(0xFFFFF3DC),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                // Crop Seed Buttons
                ...kCropDefs.map((crop) {
                  final locked = gs.level < crop.unlockLevel;
                  final selected = _farmToolMode == FarmToolMode.seed &&
                      gs.selectedSeed == crop.resource;
                  return GestureDetector(
                    onTap: () {
                      if (locked) {
                        gs.selectSeed(crop.resource);
                        return;
                      }
                      gs.selectSeed(crop.resource);
                      setState(() => _farmToolMode = FarmToolMode.seed);
                      _game.setFarmToolMode(FarmToolMode.seed);
                    },
                    child: Opacity(
                      opacity: locked ? 0.45 : 1.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF2B7A4B)
                              : Colors.black38,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF9BF0AE)
                                : const Color(0x44E5B454),
                            width: 1.3,
                          ),
                        ),
                        child: Text(
                          locked
                              ? '${crop.resource.icon} Sv.${crop.unlockLevel}'
                              : '${crop.resource.icon} ${crop.resource.label}',
                          style: const TextStyle(
                            color: Color(0xFFFFF3DC),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SHEET 1: 🏗️ YAPILAR (Sv.1–5 All 7 Buildings)
  // ---------------------------------------------------------------------------
  void _openBuildingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SheetFrame(
        title: '🏗️ Köy Yapıları (Sv.1–5)',
        child: AnimatedBuilder(
          animation: gs,
          builder: (context, _) {
            return ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: BuildingType.values.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final b = BuildingType.values[index];
                final lv = gs.buildingLevel(b);
                final activeC = gs.constructions.where((c) => c.building == b).firstOrNull;
                final cost = gs.upgradeCost(b);
                final isMax = lv >= 5;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B180E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF7B5230)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('${b.icon} ${b.label}',
                              style: const TextStyle(
                                  color: Color(0xFFFFF3DC),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14)),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isMax ? const Color(0xFFE5B454) : const Color(0xFF4A2B18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isMax ? 'MAKS (Sv.5)' : 'Sv.$lv / 5',
                              style: TextStyle(
                                color: isMax ? const Color(0xFF241106) : const Color(0xFFFFE4A8),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(b.upgradeDesc,
                          style: const TextStyle(color: Color(0xFFD9BE95), fontSize: 11.5)),
                      const SizedBox(height: 8),
                      if (activeC != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'İnşa ediliyor → Sv.${activeC.targetLevel}',
                              style: const TextStyle(
                                  color: Color(0xFF9BF0AE),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: activeC.progress(DateTime.now()),
                                minHeight: 7,
                                backgroundColor: Colors.black38,
                                valueColor: const AlwaysStoppedAnimation(Color(0xFF39A063)),
                              ),
                            ),
                          ],
                        )
                      else if (!isMax)
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 10,
                                children: cost.entries.map((e) {
                                  final ok = gs.res(e.key) >= e.value;
                                  return Text(
                                    '${e.key.icon} ${e.value}',
                                    style: TextStyle(
                                      color: ok ? const Color(0xFF9BF0AE) : const Color(0xFFFF8F8F),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2B7A4B),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => gs.startBuildingUpgrade(b),
                              child: Text('Sv.${lv + 1} Yükselt'),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SHEET 2: 📋 SİPARİŞ PANOSU & KÖY FIRINI (Hay Day Loop)
  // ---------------------------------------------------------------------------
  void _openOrdersKitchenSheet({int initialTab = 0}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: _SheetFrame(
          title: '📋 Köy Siparişleri & Fırın',
          tabBar: const TabBar(
            labelColor: Color(0xFFE5B454),
            unselectedLabelColor: Color(0xFFD9BE95),
            indicatorColor: Color(0xFFE5B454),
            tabs: [
              Tab(text: 'Komşu Siparişleri'),
              Tab(text: 'Ahıska Fırını'),
            ],
          ),
          child: AnimatedBuilder(
            animation: gs,
            builder: (context, _) {
              return TabBarView(
                children: [
                  _buildOrdersTab(),
                  _buildKitchenTab(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildOrdersTab() {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: gs.orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final ord = gs.orders[idx];
        final canFulfill = ord.requirements.entries.every((e) => gs.res(e.key) >= e.value);
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF2B180E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: canFulfill ? const Color(0xFF39A063) : const Color(0xFF7B5230),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('${ord.customerName} (${ord.villageName})',
                      style: const TextStyle(
                          color: Color(0xFFFFF3DC), fontWeight: FontWeight.w800, fontSize: 13.5)),
                  const Spacer(),
                  Text('+${ord.akceReward} 🪙  +${ord.xpReward} XP',
                      style: const TextStyle(
                          color: Color(0xFFFFD875), fontWeight: FontWeight.w800, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: ord.requirements.entries.map((e) {
                  final have = gs.res(e.key);
                  final ok = have >= e.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${e.key.icon} ${e.key.label}: $have/${e.value}',
                      style: TextStyle(
                        color: ok ? const Color(0xFF9BF0AE) : const Color(0xFFFF9A9A),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canFulfill ? const Color(0xFF2B7A4B) : Colors.grey.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: canFulfill ? () => gs.fulfillOrder(ord.id) : null,
                  child: const Text('Teslim Et'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKitchenTab() {
    final active = gs.activeCraft;
    double craftPct = 0.0;
    if (active != null && gs.craftStartedAt != null && gs.craftReadyAt != null) {
      final tot = gs.craftReadyAt!.difference(gs.craftStartedAt!).inMilliseconds;
      final el = DateTime.now().difference(gs.craftStartedAt!).inMilliseconds;
      craftPct = tot > 0 ? (el / tot).clamp(0.0, 1.0) : 1.0;
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (active != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF3E2412),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE5B454)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🔥 Fırında Pişiyor: ${active.output.icon} ${active.output.label}',
                  style: const TextStyle(color: Color(0xFFFFE4A8), fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: craftPct,
                    minHeight: 8,
                    backgroundColor: Colors.black38,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFE5B454)),
                  ),
                ),
              ],
            ),
          ),
        ],
        ...kKitchenRecipes.map((rec) {
          final locked = gs.level < rec.unlockLevel;
          final canAfford = rec.ingredients.entries.every((e) => gs.res(e.key) >= e.value);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2B180E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF7B5230)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${rec.output.icon} ${rec.output.label} (+${rec.xpReward} XP)',
                        style: const TextStyle(
                            color: Color(0xFFFFF3DC), fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: rec.ingredients.entries.map((e) {
                          final ok = gs.res(e.key) >= e.value;
                          return Text(
                            '${e.key.icon} ${gs.res(e.key)}/${e.value}',
                            style: TextStyle(
                              color: ok ? const Color(0xFF9BF0AE) : const Color(0xFFFF9A9A),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (!locked && canAfford && active == null)
                        ? const Color(0xFF2B7A4B)
                        : Colors.grey.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: (!locked && canAfford && active == null)
                      ? () => gs.startCrafting(rec)
                      : null,
                  child: Text(locked ? 'Sv.${rec.unlockLevel}' : 'Pişir (${rec.craftDuration.inSeconds}s)'),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SHEET 3: 🎒 ÇANTA (Ambar + Mağaza & 👁️ Dene Try-On)
  // ---------------------------------------------------------------------------
  void _openBagShopSheet({int initialTab = 0}) {
    String? tryOnOutfitId;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) {
          return DefaultTabController(
            length: 2,
            initialIndex: initialTab,
            child: _SheetFrame(
              title: '🎒 Ambar & Ahıska Mağazası',
              tabBar: const TabBar(
                labelColor: Color(0xFFE5B454),
                unselectedLabelColor: Color(0xFFD9BE95),
                indicatorColor: Color(0xFFE5B454),
                tabs: [
                  Tab(text: 'Köy Ambarı'),
                  Tab(text: 'Kıyafet Mağazası'),
                ],
              ),
              child: AnimatedBuilder(
                animation: gs,
                builder: (context, _) {
                  final sellable = ResourceType.values.where((r) => r != ResourceType.akce).toList();
                  final genderOutfits = kOutfits.where((o) => o.gender == gs.gender).toList();
                  final previewId = tryOnOutfitId ?? gs.equippedOutfitId;
                  final g = gs.gender == Gender.erkek ? 'm' : 'f';
                  final previewAsset = previewId == 'base'
                      ? 'assets/pixar3d/r3d_${g}_${gs.styleIndex}.webp'
                      : 'assets/pixar3d/char_${g}_$previewId.webp';

                  return TabBarView(
                    children: [
                      // Ambar Tab
                      ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: sellable.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          if (idx == 0) {
                            return Text(
                              'Ambar Kapasitesi: her ürün için maks ${gs.depotCapacity} birim • Pazar Çarpanı: x${gs.marketPriceMultiplier.toStringAsFixed(2)}',
                              style: const TextStyle(color: Color(0xFFD9BE95), fontSize: 12),
                            );
                          }
                          final r = sellable[idx - 1];
                          final qty = gs.res(r);
                          final sellVal = (r.baseSellPrice * gs.marketPriceMultiplier).round();
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2B180E),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF6B4226)),
                            ),
                            child: Row(
                              children: [
                                Text('${r.icon} ${r.label}',
                                    style: const TextStyle(
                                        color: Color(0xFFFFF3DC), fontWeight: FontWeight.w700)),
                                const Spacer(),
                                Text('$qty adet',
                                    style: const TextStyle(
                                        color: Color(0xFFE5B454), fontWeight: FontWeight.w800)),
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF6B4226),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    minimumSize: Size.zero,
                                  ),
                                  onPressed: qty > 0 ? () => gs.sellResource(r, 1) : null,
                                  child: Text('1 Sat (+$sellVal🪙)', style: const TextStyle(fontSize: 11)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      // Kıyafet Mağazası + 👁️ Dene Tab
                      ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Container(
                            height: 174,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF3A2112), Color(0xFF1A0E07)],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFFE5B454), width: 1.6),
                              boxShadow: const [
                                BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 5)),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 124,
                                  height: 148,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    gradient: const RadialGradient(
                                      colors: [Color(0x66E5B454), Color(0xFF1B0F08)],
                                      radius: 0.82,
                                    ),
                                    border: Border.all(color: const Color(0x66E5B454)),
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 240),
                                    transitionBuilder: (child, anim) => ScaleTransition(
                                      scale: Tween<double>(begin: 0.9, end: 1.0).animate(anim),
                                      child: FadeTransition(opacity: anim, child: child),
                                    ),
                                    child: Image.asset(
                                      previewAsset,
                                      key: ValueKey(previewAsset),
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: tryOnOutfitId != null
                                              ? const Color(0xFF2B7A4B)
                                              : const Color(0xFF5A371E),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          tryOnOutfitId != null ? '👁️ Canlı Deneme' : '✨ Üzerindeki Görünüm',
                                          style: const TextStyle(
                                              color: Color(0xFFFFF3DC),
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        gs.displayName,
                                        style: const TextStyle(
                                            color: Color(0xFFFFF3DC),
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Bakiye: ${gs.res(ResourceType.akce)} 🪙 • Seçtiğin kıyafet köyde anında giyilir.',
                                        style: const TextStyle(color: Color(0xFFD9BE95), fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...genderOutfits.map((o) {
                            final owned = gs.ownedOutfits.contains(o.id);
                            final equipped = gs.equippedOutfitId == o.id;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2B180E),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: equipped ? const Color(0xFFE5B454) : const Color(0xFF6B4226),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(o.name,
                                            style: const TextStyle(
                                                color: Color(0xFFFFF3DC),
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5)),
                                        const SizedBox(height: 3),
                                        Text(o.desc,
                                            style: const TextStyle(
                                                color: Color(0xFFD9BE95), fontSize: 11.5)),
                                        if (o.speedBonusPct > 0) ...[
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0x3339A063),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                  color: const Color(0x8862E693)),
                                            ),
                                            child: Text(
                                              '⚡ +%${o.speedBonusPct} Yürüyüş Hızı',
                                              style: const TextStyle(
                                                color: Color(0xFF9BF0AE),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFE5B454),
                                      side: const BorderSide(color: Color(0xFFE5B454)),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed: () => setModalState(() => tryOnOutfitId = o.id),
                                    child: const Text('👁️ Dene', style: TextStyle(fontSize: 11.5)),
                                  ),
                                  const SizedBox(width: 6),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: equipped
                                          ? const Color(0xFF6B4226)
                                          : const Color(0xFF2B7A4B),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed: equipped
                                        ? null
                                        : () {
                                            if (gs.buyOrEquipOutfit(o.id)) {
                                              setModalState(() => tryOnOutfitId = null);
                                            }
                                          },
                                    child: Text(
                                      equipped
                                          ? 'Giyili'
                                          : (owned ? 'Giy' : '${o.cost} 🪙'),
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SHEET 4: ☰ MENÜ (Sv.1–20 Seviye Haritası, Soy Ağacım, 1944 Hikayesi)
  // ---------------------------------------------------------------------------
  void _openMenuSheet() {
    final relNameCtrl = TextEditingController();
    final relTypeCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DefaultTabController(
        length: 3,
        child: _SheetFrame(
          title: '☰ Köy Rehberi & Soy Ağacım',
          tabBar: const TabBar(
            labelColor: Color(0xFFE5B454),
            unselectedLabelColor: Color(0xFFD9BE95),
            indicatorColor: Color(0xFFE5B454),
            tabs: [
              Tab(text: 'Seviyeler'),
              Tab(text: 'Soy Ağacım'),
              Tab(text: '1944 Hikayesi'),
            ],
          ),
          child: AnimatedBuilder(
            animation: gs,
            builder: (context, _) {
              return TabBarView(
                children: [
                  // Sv.1-20 Level Map
                  ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: kLevelTable.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final m = kLevelTable[idx];
                      final reached = gs.level >= m.level;
                      final current = gs.level == m.level;
                      return Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: current ? const Color(0xFF3E2614) : const Color(0xFF2B180E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: current
                                ? const Color(0xFFE5B454)
                                : (reached ? const Color(0xFF39A063) : const Color(0xFF5A3722)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: reached ? const Color(0xFF2B7A4B) : Colors.black38,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Sv.${m.level}',
                                style: const TextStyle(
                                    color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.unlockSummary,
                                      style: const TextStyle(
                                          color: Color(0xFFFFF3DC),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700)),
                                  Text(
                                    'Gerekli XP: ${m.xpRequired} • Ödül: +${m.akceBonus} 🪙',
                                    style: const TextStyle(color: Color(0xFFD9BE95), fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // Soy Ağacım
                  ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      ...gs.familyTree.map((f) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2B180E),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF6B4226)),
                            ),
                            child: Row(
                              children: [
                                const Text('🌳', style: TextStyle(fontSize: 18)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(f.name,
                                          style: const TextStyle(
                                              color: Color(0xFFFFF3DC),
                                              fontWeight: FontWeight.w800)),
                                      Text('${f.relation} • ${f.village}',
                                          style: const TextStyle(
                                              color: Color(0xFFD9BE95), fontSize: 11.5)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: relNameCtrl,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5),
                              decoration: const InputDecoration(
                                hintText: 'Akraba adı',
                                hintStyle: TextStyle(color: Colors.white54),
                                filled: true,
                                fillColor: Colors.black26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: relTypeCtrl,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5),
                              decoration: const InputDecoration(
                                hintText: 'Yakınlık (Amca, Hala...)',
                                hintStyle: TextStyle(color: Colors.white54),
                                filled: true,
                                fillColor: Colors.black26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2B7A4B),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              gs.addFamilyMember(relNameCtrl.text, relTypeCtrl.text);
                              relNameCtrl.clear();
                              relTypeCtrl.clear();
                            },
                            child: const Text('Ekle'),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // 1944 Hikayesi
                  ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: kStoryScenes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final s = kStoryScenes[idx];
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          color: const Color(0xFF2B180E),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 130,
                                width: double.infinity,
                                child: Image.asset(s.assetPath, fit: BoxFit.cover),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.date,
                                        style: const TextStyle(
                                            color: Color(0xFFE5B454),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 3),
                                    Text(s.title,
                                        style: const TextStyle(
                                            color: Color(0xFFFFF3DC),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    Text(s.text,
                                        style: const TextStyle(
                                            color: Color(0xFFD9BE95), fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ).whenComplete(() {
      relNameCtrl.dispose();
      relTypeCtrl.dispose();
    });
  }
}

// -----------------------------------------------------------------------------
// SHARED FROSTED HUD PRIMITIVES
// -----------------------------------------------------------------------------
class _FrostedPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color borderColor;

  const _FrostedPill({
    required this.child,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = 22,
    this.borderColor = const Color(0x99E5B454),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xCC24130A),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.3),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4)),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _HudIconButton extends StatelessWidget {
  final String icon;
  final String label;
  final String? badge;
  final bool active;
  final VoidCallback onTap;

  const _HudIconButton({
    required this.icon,
    required this.label,
    this.badge,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _FrostedPill(
            borderRadius: 16,
            borderColor: active ? const Color(0xFFFFD875) : const Color(0x99E5B454),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(icon, style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFFFFF3DC),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          if (badge != null)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFD63B2F),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  final String title;
  final PreferredSizeWidget? tabBar;
  final Widget child;

  const _SheetFrame({
    required this.title,
    this.tabBar,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: FractionallySizedBox(
          heightFactor: 0.80,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2B180E), Color(0xFF180D07)],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                top: BorderSide(color: Color(0xFFE5B454), width: 2.2),
                left: BorderSide(color: Color(0x66E5B454), width: 1.2),
                right: BorderSide(color: Color(0x66E5B454), width: 1.2),
              ),
              boxShadow: [
                BoxShadow(color: Color(0xAA000000), blurRadius: 24, offset: Offset(0, -6)),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0x88E5B454),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 10, 6),
                  child: Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFFFFE4A8),
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Color(0xFFE5B454), size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
                ?tabBar,
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
