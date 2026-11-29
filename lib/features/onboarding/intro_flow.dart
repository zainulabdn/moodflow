import 'package:flutter/material.dart';

import '../splash/splash_screen.dart';
import 'onboarding_screen.dart';

/// What every launch opens with: the splash, which then opens like an iris
/// onto the welcome pages.
///
/// The two share one route so they can overlap. The welcome pages are laid
/// out underneath from the start, which keeps their first frame from
/// landing in the middle of the splash's exit, but they stay unpainted and
/// hold their entrances until the splash begins to open.
class IntroFlow extends StatefulWidget {
  const IntroFlow({super.key});

  @override
  State<IntroFlow> createState() => _IntroFlowState();
}

class _IntroFlowState extends State<IntroFlow> {
  bool _revealed = false;
  bool _splashGone = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: !_revealed,
          child: OnboardingScreen(active: _revealed),
        ),
        if (!_splashGone)
          SplashScreen(
            onReveal: () => setState(() => _revealed = true),
            onDone: () => setState(() => _splashGone = true),
          ),
      ],
    );
  }
}
