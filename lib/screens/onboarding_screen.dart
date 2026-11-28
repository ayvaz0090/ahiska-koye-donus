import 'dart:math';
import 'package:flutter/material.dart';
import '../data/ahiska_villages.dart';
import '../models/game_models.dart';
import '../state/game_state.dart';
import '../theme/ahiska_theme.dart';

class OnboardingScreen extends StatefulWidget {
  final GameState gameState;
  final VoidCallback onFinished;

  const OnboardingScreen({
    super.key,
    required this.gameState,
    required this.onFinished,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final Random _rng = Random();
  bool _inSetup = false;
  int _storyIdx = 0;

  final _nameCtrl = TextEditingController();
  final _nickCtrl = TextEditingController();
  final _villageCtrl = TextEditingController(text: 'Azgur');

  Gender _gender = Gender.erkek;
  int _styleIdx = 8;
  int _rosterPage = 0;
  ExileRegion _region = ExileRegion.kazakistan;
  String _selectedVillage = 'Azgur';
  bool _showVillageList = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nickCtrl.dispose();
    _villageCtrl.dispose();
    super.dispose();
  }

  void _randomizeLook() {
    setState(() {
      _styleIdx = _rng.nextInt(20);
      _rosterPage = _styleIdx < 10 ? 0 : 1;
    });
  }

  void _startGame() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen karakterin için bir isim yaz!')),
      );
      return;
    }
    widget.gameState.completeOnboarding(
      name: name,
      nick: _nickCtrl.text.trim(),
      selectedVillage: _villageCtrl.text.trim().isEmpty
          ? _selectedVillage
          : _villageCtrl.text.trim(),
      selectedRegion: _region,
      selectedGender: _gender,
      selectedStyle: _styleIdx,
    );
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      child: _inSetup ? _buildCharacterStudio() : _buildStoryIntro(),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. CINEMATIC 1944 STORY INTRO
  // ---------------------------------------------------------------------------
  Widget _buildStoryIntro() {
    final sc = kStoryScenes[_storyIdx];
    return Scaffold(
      key: const ValueKey('story_intro'),
      backgroundColor: AhiskaColors.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 520),
            child: Image.asset(
              sc.assetPath,
              key: ValueKey(sc.assetPath),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          // Cinematic warm vignette
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.35, 0.72, 1.0],
                colors: [
                  Color(0x990C0704),
                  Color(0x180C0704),
                  Color(0x88140B05),
                  Color(0xF2120905),
                ],
              ),
            ),
          ),

          // Top bar: Emblem & Skip
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AhiskaGlassPanel(
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🏔️', style: TextStyle(fontSize: 15)),
                        const SizedBox(width: 8),
                        Text(
                          'AHISKA: KÖYE DÖNÜŞ  •  ${_storyIdx + 1}/${kStoryScenes.length}',
                          style: AhiskaTheme.titleStyle(
                            color: AhiskaColors.brassBright,
                            fontSize: 12,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  WoodButton(
                    label: 'Hikayeyi Geç →',
                    compact: true,
                    onTap: () => setState(() => _inSetup = true),
                  ),
                ],
              ),
            ),
          ),

          // Bottom narrative card
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 740),
                  child: AhiskaGlassPanel(
                    borderRadius: 24,
                    borderColor: AhiskaColors.brassGold,
                    backgroundColor: const Color(0xEB211108),
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0x33E8B956),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0x77E8B956)),
                          ),
                          child: Text(
                            sc.date,
                            style: const TextStyle(
                              color: AhiskaColors.brassBright,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          child: Column(
                            key: ValueKey(_storyIdx),
                            children: [
                              Text(
                                sc.title,
                                textAlign: TextAlign.center,
                                style: AhiskaTheme.titleStyle(
                                  color: AhiskaColors.parchment,
                                  fontSize: 22,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                sc.text,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AhiskaColors.parchmentSoft,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (_storyIdx > 0)
                              WoodButton(
                                label: '← Önceki',
                                compact: true,
                                onTap: () => setState(() => _storyIdx--),
                              )
                            else
                              const SizedBox(width: 96),
                            Row(
                              children: List.generate(
                                kStoryScenes.length,
                                (i) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  width: i == _storyIdx ? 26 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: i == _storyIdx
                                        ? AhiskaColors.brassGold
                                        : Colors.white24,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                            WoodButton(
                              label: _storyIdx == kStoryScenes.length - 1
                                  ? 'Karakterini Oluştur →'
                                  : 'Devam Et →',
                              gold: true,
                              compact: true,
                              onTap: () {
                                if (_storyIdx + 1 < kStoryScenes.length) {
                                  setState(() => _storyIdx++);
                                } else {
                                  setState(() => _inSetup = true);
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. REDESIGNED CHARACTER & VILLAGE STUDIO
  // ---------------------------------------------------------------------------
  Widget _buildCharacterStudio() {
    final gChar = _gender == Gender.erkek ? 'm' : 'f';
    final villages = searchAhiskaVillages(_villageCtrl.text).take(35).toList();
    final previewName = _nameCtrl.text.trim().isEmpty
        ? 'Ahıskalı Kahraman'
        : (_nickCtrl.text.trim().isNotEmpty
            ? '${_nameCtrl.text.trim()} "${_nickCtrl.text.trim()}"'
            : _nameCtrl.text.trim());
    final previewVillage =
        _villageCtrl.text.trim().isEmpty ? _selectedVillage : _villageCtrl.text.trim();

    return Scaffold(
      key: const ValueKey('character_studio'),
      backgroundColor: AhiskaColors.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle blurred exile map backdrop
          Opacity(
            opacity: 0.22,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              child: Image.asset(
                _region.mapAsset,
                key: ValueKey(_region.mapAsset),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1020, maxHeight: 740),
                margin: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xF52D180D), Color(0xF81B0E07)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AhiskaColors.brassGold, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0xAA000000), blurRadius: 28, offset: Offset(0, 10)),
                  ],
                ),
                child: Column(
                  children: [
                    // Studio Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'KARAKTER & KÖY STÜDYOSU',
                                style: AhiskaTheme.titleStyle(
                                  color: AhiskaColors.brassBright,
                                  fontSize: 19,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Kıyafetli karakterini, 248 tarihi Ahıska köyünden birini ve sürgün şehrini seç',
                                style: TextStyle(color: AhiskaColors.parchmentSoft, fontSize: 12),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _studioSegmentButton(
                                label: '👨 Erkek (20)',
                                selected: _gender == Gender.erkek,
                                onTap: () => setState(() => _gender = Gender.erkek),
                              ),
                              const SizedBox(width: 8),
                              _studioSegmentButton(
                                label: '👩 Kız (20)',
                                selected: _gender == Gender.kadin,
                                onTap: () => setState(() => _gender = Gender.kadin),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Color(0x44E8B956), height: 1),

                    // Studio Body
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: LayoutBuilder(
                          builder: (ctx, cons) {
                            final wide = cons.maxWidth > 680;
                            final leftStage = Container(
                              width: wide ? 286 : double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                gradient: const RadialGradient(
                                  center: Alignment(0, -0.1),
                                  radius: 0.9,
                                  colors: [Color(0xFF3E2312), Color(0xFF170B05)],
                                ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: const Color(0x88E8B956), width: 1.4),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0x33E8B956),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Görünüm #${_styleIdx + 1} / 20',
                                          style: const TextStyle(
                                            color: AhiskaColors.brassBright,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: _randomizeLook,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AhiskaColors.walnut,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0x77E8B956)),
                                          ),
                                          child: const Text(
                                            '🎲 Rastgele',
                                            style: TextStyle(
                                              color: AhiskaColors.parchment,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  // Spotlight Pedestal
                                  Stack(
                                    alignment: Alignment.bottomCenter,
                                    children: [
                                      Container(
                                        width: 150,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(100),
                                          gradient: const RadialGradient(
                                            colors: [Color(0x77E8B956), Color(0x00000000)],
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        height: 218,
                                        child: AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 220),
                                          child: Image.asset(
                                            'assets/pixar3d/r3d_${gChar}_$_styleIdx.webp',
                                            key: ValueKey('r3d_${gChar}_$_styleIdx'),
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // Live Nameplate Preview
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: const Color(0xAA120905),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0x55E8B956)),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          previewName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AhiskaColors.parchment,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$previewVillage • ${_region.shortName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AhiskaColors.brassGold,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => setState(() {
                                            _styleIdx = (_styleIdx + 19) % 20;
                                            _rosterPage = _styleIdx < 10 ? 0 : 1;
                                          }),
                                          child: const Text('◀ Önceki'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => setState(() {
                                            _styleIdx = (_styleIdx + 1) % 20;
                                            _rosterPage = _styleIdx < 10 ? 0 : 1;
                                          }),
                                          child: const Text('Sonraki ▶'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );

                            final rightPanel = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _nameCtrl,
                                        onChanged: (_) => setState(() {}),
                                        style: const TextStyle(
                                            color: AhiskaColors.parchment,
                                            fontWeight: FontWeight.w700),
                                        decoration: const InputDecoration(
                                          labelText: 'Adın *',
                                          hintText: 'Örn: Ahmet, Zeynep...',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _nickCtrl,
                                        onChanged: (_) => setState(() {}),
                                        style: const TextStyle(
                                            color: AhiskaColors.parchment,
                                            fontWeight: FontWeight.w700),
                                        decoration: const InputDecoration(
                                          labelText: 'Lakap (İsteğe Bağlı)',
                                          hintText: 'Örn: Kara Bıyık, Gül...',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _villageCtrl,
                                  style: const TextStyle(
                                      color: AhiskaColors.parchment,
                                      fontWeight: FontWeight.w700),
                                  onTap: () => setState(() => _showVillageList = true),
                                  onChanged: (_) => setState(() => _showVillageList = true),
                                  decoration: const InputDecoration(
                                    labelText: 'Tarihi Ahıska Köyün (248 Köy — Yazarak Ara)',
                                    suffixIcon:
                                        Icon(Icons.search, color: AhiskaColors.brassGold),
                                  ),
                                ),
                                if (_showVillageList)
                                  Container(
                                    height: 132,
                                    margin: const EdgeInsets.only(top: 6),
                                    decoration: BoxDecoration(
                                      color: AhiskaColors.walnutDeep,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0x88E8B956)),
                                    ),
                                    child: ListView.builder(
                                      itemCount: villages.length,
                                      itemBuilder: (_, i) {
                                        final v = villages[i];
                                        return ListTile(
                                          dense: true,
                                          title: Text(
                                            v.name,
                                            style: const TextStyle(
                                              color: AhiskaColors.parchment,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                          trailing: Text(
                                            v.district,
                                            style: const TextStyle(
                                              color: AhiskaColors.brassGold,
                                              fontSize: 11,
                                            ),
                                          ),
                                          onTap: () => setState(() {
                                            _selectedVillage = v.name;
                                            _villageCtrl.text = v.name;
                                            _showVillageList = false;
                                          }),
                                        );
                                      },
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Kıyafetli Karakter Seçimi',
                                      style: TextStyle(
                                        color: AhiskaColors.brassBright,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        _studioSegmentButton(
                                          label: '1–10',
                                          compact: true,
                                          selected: _rosterPage == 0,
                                          onTap: () => setState(() => _rosterPage = 0),
                                        ),
                                        const SizedBox(width: 6),
                                        _studioSegmentButton(
                                          label: '11–20',
                                          compact: true,
                                          selected: _rosterPage == 1,
                                          onTap: () => setState(() => _rosterPage = 1),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: 10,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 5,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    childAspectRatio: 1.12,
                                  ),
                                  itemBuilder: (_, idx) {
                                    final realIdx = _rosterPage * 10 + idx;
                                    final active = _styleIdx == realIdx;
                                    return GestureDetector(
                                      onTap: () => setState(() => _styleIdx = realIdx),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 160),
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: active
                                              ? const Color(0xFF533018)
                                              : AhiskaColors.walnutDeep,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: active
                                                ? AhiskaColors.brassBright
                                                : const Color(0x44E8B956),
                                            width: active ? 2.2 : 1,
                                          ),
                                          boxShadow: active
                                              ? const [
                                                  BoxShadow(
                                                    color: Color(0x55E8B956),
                                                    blurRadius: 8,
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: Image.asset(
                                          'assets/pixar3d/r3d_${gChar}_$realIdx.webp',
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Sürgün Şehrini Seç (Köy Haritası)',
                                  style: TextStyle(
                                    color: AhiskaColors.brassBright,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: ExileRegion.values.map((r) {
                                    final active = _region == r;
                                    return Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() => _region = r),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 180),
                                          margin: const EdgeInsets.symmetric(horizontal: 4),
                                          decoration: BoxDecoration(
                                            color: AhiskaColors.walnutDeep,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: active
                                                  ? AhiskaColors.brassBright
                                                  : const Color(0x44E8B956),
                                              width: active ? 2.2 : 1,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Column(
                                            children: [
                                              Stack(
                                                children: [
                                                  SizedBox(
                                                    height: 68,
                                                    width: double.infinity,
                                                    child: Image.asset(
                                                      r.mapAsset,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  ),
                                                  if (active)
                                                    Positioned(
                                                      top: 5,
                                                      right: 5,
                                                      child: Container(
                                                        padding: const EdgeInsets.all(3),
                                                        decoration: const BoxDecoration(
                                                          color: AhiskaColors.emeraldBright,
                                                          shape: BoxShape.circle,
                                                        ),
                                                        child: const Icon(
                                                          Icons.check,
                                                          color: Colors.white,
                                                          size: 12,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.all(7),
                                                child: Column(
                                                  children: [
                                                    Text(
                                                      r.shortName,
                                                      style: const TextStyle(
                                                        color: AhiskaColors.parchment,
                                                        fontWeight: FontWeight.w800,
                                                        fontSize: 12.5,
                                                      ),
                                                    ),
                                                    Text(
                                                      r.subtitle,
                                                      style: const TextStyle(
                                                        color: AhiskaColors.parchmentSoft,
                                                        fontSize: 10.5,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: WoodButton(
                                    label: '🚂 Köye Gir ve Başla →',
                                    gold: true,
                                    onTap: _startGame,
                                  ),
                                ),
                              ],
                            );

                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  leftStage,
                                  const SizedBox(width: 18),
                                  Expanded(child: rightPanel),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                leftStage,
                                const SizedBox(height: 14),
                                rightPanel,
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _studioSegmentButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 13,
          vertical: compact ? 5 : 8,
        ),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFFF0BE52), Color(0xFFD19324)],
                )
              : null,
          color: selected ? null : AhiskaColors.walnutDeep,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? const Color(0xFFFFF0B8) : const Color(0x55E8B956),
            width: 1.3,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AhiskaColors.inkDark : AhiskaColors.parchment,
            fontWeight: FontWeight.w800,
            fontSize: compact ? 11.5 : 12.5,
          ),
        ),
      ),
    );
  }
}
