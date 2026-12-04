import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import 'lock_screen.dart';
import 'setup_screen.dart';
import 'widgets.dart';

/// The first screen: green and yellow, with KADIRI BIZ spelled out in bouncing tiles.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<Animation<double>> _letters;
  late final Animation<double> _coin;
  late final Animation<double> _tagline;

  static const _tileColors = [
    Colors.white,
    AppColors.yellow,
    AppColors.green,
    AppColors.yellowSoft,
  ];

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
    _coin = CurvedAnimation(parent: _c, curve: const Interval(0.0, 0.45, curve: Curves.elasticOut));
    _letters = List.generate(9, (i) {
      final start = i * 0.06;
      return CurvedAnimation(
        parent: _c,
        curve: Interval(start, start + 0.4, curve: Curves.elasticOut),
      );
    });
    _tagline = CurvedAnimation(parent: _c, curve: const Interval(0.7, 1.0, curve: Curves.easeIn));
    _c.forward();
    _next();
  }

  Future<void> _next() async {
    await Future<void>.delayed(const Duration(milliseconds: 3000));
    if (!mounted) return;
    try {
      final app = AppScope.read(context);
      final isSet = await app.services.pin.isPinSet();
      final profile = await app.services.repo.profile();
      if (!mounted) return;
      app.setLang(profile.language);
      Navigator.of(context).pushReplacement(fadeRoute(isSet ? const LockScreen() : const SetupScreen()));
    } catch (e, st) {
      debugPrint('Error transitioning from splash screen: $e\n$st');
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _tile(String letter, int index) {
    final color = _tileColors[index % _tileColors.length];
    final textColor = color == AppColors.green ? Colors.white : AppColors.greenDeep;
    final anim = _letters[index];
    final tile = Transform.rotate(
      angle: index.isEven ? -0.07 : 0.07,
      child: Container(
        width: 46,
        height: 54,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, 5))],
        ),
        child: Text(letter, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: textColor)),
      ),
    );
    return AnimatedBuilder(
      animation: anim,
      child: tile,
      builder: (context, child) {
        final v = anim.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0).toDouble(),
          child: Transform.translate(offset: Offset(0, (1 - v) * 40), child: child),
        );
      },
    );
  }

  Widget _word(String text, int offset) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < text.length; i++) _tile(text[i], offset + i)],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBFE8A0), Color(0xFFE9F29A), Color(0xFFFFE680)],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _coin,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, 8))],
                  ),
                  child: const Icon(Icons.savings_rounded, size: 50, color: AppColors.green),
                ),
              ),
              const SizedBox(height: 28),
              _word('KADIRI', 0),
              const SizedBox(height: 12),
              _word('BIZ', 6),
              const SizedBox(height: 28),
              FadeTransition(
                opacity: _tagline,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    context.tr('app.tagline'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.greenDeep,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
