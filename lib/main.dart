import 'package:flutter/material.dart';
import 'screens/home_shell_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/game_state.dart';
import 'theme/ahiska_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AhiskaApp());
}

class AhiskaApp extends StatefulWidget {
  final bool startTicker;

  const AhiskaApp({super.key, this.startTicker = true});

  @override
  State<AhiskaApp> createState() => _AhiskaAppState();
}

class _AhiskaAppState extends State<AhiskaApp> {
  late final GameState _gameState;

  @override
  void initState() {
    super.initState();
    _gameState = GameState(startTicker: widget.startTicker);
  }

  @override
  void dispose() {
    _gameState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ahıska: Köye Dönüş',
      debugShowCheckedModeBanner: false,
      theme: AhiskaTheme.build(),
      home: AnimatedBuilder(
        animation: _gameState,
        builder: (context, _) {
          if (!_gameState.onboardingCompleted) {
            return OnboardingScreen(
              gameState: _gameState,
              onFinished: () => setState(() {}),
            );
          }
          return HomeShellScreen(gameState: _gameState);
        },
      ),
    );
  }
}
