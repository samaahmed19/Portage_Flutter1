import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/playful.dart';

/// Phase 8: the opening screen. The mark pops in with a neon ring, the name and the tagline rise, the three
/// portal characters (owl, bear, bunny) peek up one after the other, and three dots bounce while the session
/// is restored. Under reduced motion everything is shown at once, without movement.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = t.colorScheme;
    final still = reduceMotion(context);
    return Scaffold(
      body: NeonBubbles(
        density: 1.8,
        child: SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Loop(
                  period: const Duration(milliseconds: 2200),
                  still: 0.5,
                  builder: (context, p) {
                    final pulse = 0.5 + 0.5 * math.sin(p * 2 * math.pi);
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(color: AppColors.neon[0].withValues(alpha: 0.35 + 0.25 * pulse), blurRadius: 24 + 16 * pulse, spreadRadius: 2),
                        BoxShadow(color: AppColors.neon[1].withValues(alpha: 0.20), blurRadius: 60, spreadRadius: 6),
                      ]),
                      child: const BrandMark(size: 112),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Entrance(
                delay: const Duration(milliseconds: 350),
                child: NeonText(
                  l.appName,
                  color: AppColors.neon[0],
                  style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: s.primary, letterSpacing: 1),
                ),
              ),
              const SizedBox(height: 6),
              Entrance(
                delay: const Duration(milliseconds: 550),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(l.appTagline, textAlign: TextAlign.center, style: t.textTheme.titleMedium?.copyWith(color: s.onSurfaceVariant)),
                ),
              ),
              const SizedBox(height: 28),
              Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (i, c) in [Critter.owl, Critter.bear, Critter.bunny].indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Entrance(
                      delay: Duration(milliseconds: 700 + i * 180),
                      offset: 40,
                      child: CritterView(kind: c, size: c == Critter.bear ? 84 : 70),
                    ),
                  ),
              ]),
              const SizedBox(height: 24),
              const _BouncingDots(),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Three dots in the brand colours hopping in turn (the loader).
class _BouncingDots extends StatelessWidget {
  const _BouncingDots();

  @override
  Widget build(BuildContext context) {
    final colors = [AppColors.primary, AppColors.accent, AppColors.coral];
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: Loop(
        period: const Duration(milliseconds: 1100),
        builder: (context, t) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Transform.translate(
              offset: Offset(0, -10 * math.max(0, math.sin((t - i * 0.15) * 2 * math.pi))),
              child: Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: colors[i],
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: colors[i].withValues(alpha: 0.6), blurRadius: 8)],
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
