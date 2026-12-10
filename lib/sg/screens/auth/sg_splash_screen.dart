import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../theme/sg_theme.dart';
import '../../i18n/sg_i18n.dart';

class SgSplashScreen extends StatefulWidget {
  const SgSplashScreen({super.key});
  @override
  State<SgSplashScreen> createState() => _SgSplashScreenState();
}

class _SgSplashScreenState extends State<SgSplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.6, -1),
              radius: 1.4,
              colors: [Color(0xFF9A4BAE), SG.purple, Color(0xFF5B2370)],
              stops: [0, .4, 1],
            ),
          ),
          child: SafeArea(
            child: Column(children: [
              const Spacer(flex: 3),
              SvgPicture.asset('assets/brand/sharmgo-icon-white.svg', width: 190),
              const SizedBox(height: 22),
              Text(tr('شرم جو'), style: SG.display(44, color: Colors.white, height: 1.1)),
              const SizedBox(height: 4),
              Text('SHARM GO', style: SG.display(14, weight: FontWeight.w800, color: Colors.white).copyWith(letterSpacing: 4)),
              const SizedBox(height: 14),
              Text(tr('كل شرم في حجز واحد'), style: SG.body(16, color: SG.purpleSoft)),
              const Spacer(flex: 3),
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) {
                  final active = (_c.value * 3).floor() % 3;
                  return Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == active ? 22 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == active ? Colors.white : Colors.white.withValues(alpha: .5),
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                  ]);
                },
              ),
              const SizedBox(height: 48),
            ]),
          ),
        ),
      ),
    );
  }
}
