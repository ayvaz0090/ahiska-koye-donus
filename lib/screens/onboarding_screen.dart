import 'package:flutter/material.dart';
import '../data/ahiska_villages.dart';
import '../models/game_models.dart';
import '../state/game_state.dart';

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
      selectedVillage: _villageCtrl.text.trim().isEmpty ? _selectedVillage : _villageCtrl.text.trim(),
      selectedRegion: _region,
      selectedGender: _gender,
      selectedStyle: _styleIdx,
    );
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    if (!_inSetup) return _buildStoryIntro();
    return _buildCharacterStudio();
  }

  Widget _buildStoryIntro() {
    final sc = kStoryScenes[_storyIdx];
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(sc.assetPath, fit: BoxFit.cover),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66080A12), Color(0x10080A12), Color(0xE60A0603)],
              ),
            ),
          ),
          Positioned(
            top: 20,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xD9201107),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x99F6CA5D)),
                  ),
                  child: Text(
                    'AHISKA: KÖYE DÖNÜŞ  •  ${_storyIdx + 1} / ${kStoryScenes.length}',
                    style: const TextStyle(color: Color(0xFFF6CA5D), fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4A2A15),
                    foregroundColor: const Color(0xFFFFF7E8),
                  ),
                  onPressed: () => setState(() => _inSetup = true),
                  child: const Text('Hikayeyi Geç →'),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(20),
              constraints: const BoxConstraints(maxWidth: 720),
              decoration: BoxDecoration(
                color: const Color(0xEB26140A),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE7B84E), width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(sc.date, style: const TextStyle(color: Color(0xFFF6CA5D), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                  const SizedBox(height: 6),
                  Text(sc.title, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFF8EB), fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(sc.text, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFF0DFC2), fontSize: 13.5, height: 1.45)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_storyIdx > 0)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFF7E8)),
                          onPressed: () => setState(() => _storyIdx--),
                          child: const Text('← Önceki'),
                        )
                      else
                        const SizedBox(width: 90),
                      Row(
                        children: List.generate(
                          kStoryScenes.length,
                          (i) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _storyIdx ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _storyIdx ? const Color(0xFFF6CA5D) : Colors.white24,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF0B53E),
                          foregroundColor: const Color(0xFF2B1406),
                        ),
                        onPressed: () {
                          if (_storyIdx + 1 < kStoryScenes.length) {
                            setState(() => _storyIdx++);
                          } else {
                            setState(() => _inSetup = true);
                          }
                        },
                        child: Text(_storyIdx == kStoryScenes.length - 1 ? 'Karakterini Oluştur →' : 'Devam Et →'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterStudio() {
    final gChar = _gender == Gender.erkek ? 'm' : 'f';
    final villages = searchAhiskaVillages(_villageCtrl.text).take(35).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF140B06),
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 980, maxHeight: 700),
            margin: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF28150B),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE7B84E), width: 2),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('KARAKTERİNİ OLUŞTUR', style: TextStyle(color: Color(0xFFF6CA5D), fontSize: 19, fontWeight: FontWeight.w900)),
                          Text('Kıyafetli karakterini, tarihi Ahıska köyünü ve sürgün şehrini seç', style: TextStyle(color: Color(0xFFDFC8A0), fontSize: 12)),
                        ],
                      ),
                      Row(
                        children: [
                          ChoiceChip(
                            label: const Text('👨 Erkek (20)'),
                            selected: _gender == Gender.erkek,
                            onSelected: (_) => setState(() => _gender = Gender.erkek),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('👩 Kız (20)'),
                            selected: _gender == Gender.kadin,
                            onSelected: (_) => setState(() => _gender = Gender.kadin),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(color: Color(0x44F6CA5D), height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(
                      builder: (ctx, cons) {
                        final wide = cons.maxWidth > 680;
                        final leftStage = Container(
                          width: wide ? 270 : double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A0D06),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0x55F6CA5D)),
                          ),
                          child: Column(
                            children: [
                              Text('Görünüm #${_styleIdx + 1} / 20', style: const TextStyle(color: Color(0xFFF6CA5D), fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 220,
                                child: Image.asset('assets/pixar3d/r3d_${gChar}_$_styleIdx.webp', fit: BoxFit.contain),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => setState(() => _styleIdx = (_styleIdx + 19) % 20),
                                      child: const Text('◀ Önceki'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => setState(() => _styleIdx = (_styleIdx + 1) % 20),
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
                                    style: const TextStyle(color: Colors.white),
                                    decoration: const InputDecoration(labelText: 'Adın *', hintText: 'Örn: Ahmet, Zeynep...'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _nickCtrl,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: const InputDecoration(labelText: 'Lakap', hintText: 'Örn: Şüşe Bibi, Kara Bıyık...'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _villageCtrl,
                              style: const TextStyle(color: Colors.white),
                              onTap: () => setState(() => _showVillageList = true),
                              onChanged: (_) => setState(() => _showVillageList = true),
                              decoration: const InputDecoration(
                                labelText: 'Tarihi Ahıska Köyün (248 Köy — Yazarak Ara)',
                                suffixIcon: Icon(Icons.search, color: Color(0xFFF6CA5D)),
                              ),
                            ),
                            if (_showVillageList)
                              Container(
                                height: 130,
                                margin: const EdgeInsets.only(top: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A0D06),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0x77F6CA5D)),
                                ),
                                child: ListView.builder(
                                  itemCount: villages.length,
                                  itemBuilder: (_, i) {
                                    final v = villages[i];
                                    return ListTile(
                                      dense: true,
                                      title: Text(v.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                                      trailing: Text(v.district, style: const TextStyle(color: Color(0xFFD6BE92), fontSize: 11)),
                                      onTap: () => setState(() {
                                        _selectedVillage = v.name;
                                        _villageCtrl.text = v.name;
                                        _showVillageList = false;
                                      }),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Kıyafetli Karakter Seçimi', style: TextStyle(color: Color(0xFFF6CA5D), fontWeight: FontWeight.w800, fontSize: 12.5)),
                                Row(
                                  children: [
                                    ChoiceChip(label: const Text('1–10'), selected: _rosterPage == 0, onSelected: (_) => setState(() => _rosterPage = 0)),
                                    const SizedBox(width: 6),
                                    ChoiceChip(label: const Text('11–20'), selected: _rosterPage == 1, onSelected: (_) => setState(() => _rosterPage = 1)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: 10,
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 5,
                                crossAxisSpacing: 7,
                                mainAxisSpacing: 7,
                                childAspectRatio: 1.15,
                              ),
                              itemBuilder: (_, idx) {
                                final realIdx = _rosterPage * 10 + idx;
                                final active = _styleIdx == realIdx;
                                return GestureDetector(
                                  onTap: () => setState(() => _styleIdx = realIdx),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: active ? const Color(0xFF4D2D15) : const Color(0xFF1C0F08),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: active ? const Color(0xFFF6CA5D) : const Color(0x44F6CA5D),
                                        width: active ? 2 : 1,
                                      ),
                                    ),
                                    child: Image.asset('assets/pixar3d/r3d_${gChar}_$realIdx.webp', fit: BoxFit.contain),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            const Text('Sürgün Şehrini Seç (Oyun Başlayınca Sabitlenir)', style: TextStyle(color: Color(0xFFF6CA5D), fontWeight: FontWeight.w800, fontSize: 12)),
                            const SizedBox(height: 6),
                            Row(
                              children: ExileRegion.values.map((r) {
                                final active = _region == r;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _region = r),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1B0E07),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: active ? const Color(0xFFF6CA5D) : const Color(0x44F6CA5D), width: active ? 2 : 1),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        children: [
                                          SizedBox(height: 64, width: double.infinity, child: Image.asset(r.mapAsset, fit: BoxFit.cover)),
                                          Padding(
                                            padding: const EdgeInsets.all(6),
                                            child: Column(
                                              children: [
                                                Text(r.shortName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                                                Text(r.subtitle, style: const TextStyle(color: Color(0xFFD6BE92), fontSize: 10)),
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
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF0B53E),
                                  foregroundColor: const Color(0xFF2B1406),
                                ),
                                onPressed: _startGame,
                                child: const Text('🚂 Köye Gir ve Başla →', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                              ),
                            ),
                          ],
                        );

                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [leftStage, const SizedBox(width: 18), Expanded(child: rightPanel)],
                          );
                        }
                        return Column(children: [leftStage, const SizedBox(height: 14), rightPanel]);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
