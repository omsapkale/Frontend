import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Central registry for spiritual hero photos and animations.
///
/// Swap any `assetPath` once the user supplies their artwork—every screen
/// automatically falls back to a calm Kathā Sindhu-inspired indigo-and-gold
/// gradient placeholder until the real file is placed in `assets/images/`.
enum SpiritualArtworkSlot {
  splash('assets/images/spiritual_splash.jpg'),
  homeHero('assets/images/spiritual_home_hero.jpg'),
  welcomeBack('assets/images/spiritual_welcome_back.jpg'),
  sevaHeader('assets/images/spiritual_seva_header.jpg'),
  ranksHeader('assets/images/spiritual_ranks_header.jpg'),
  sadhanaEntryHeader('assets/images/spiritual_sadhana_entry_header.jpg'),
  preacherHeader('assets/images/spiritual_preacher_header.jpg'),
  morningProgramHeader('assets/images/spiritual_mp_header.jpg');

  const SpiritualArtworkSlot(this.assetPath);
  final String assetPath;
}

/// Decorative hero banner with smooth fade into the active theme background.
/// Shows the real asset when present, or a serene gradient placeholder otherwise.
class SpiritualHeroBackdrop extends StatelessWidget {
  const SpiritualHeroBackdrop({
    super.key,
    required this.slot,
    this.height = 160,
    this.alignment = Alignment.center,
    this.topScrim = false,
    this.child,
  });

  final SpiritualArtworkSlot slot;
  final double height;
  final Alignment alignment;
  final bool topScrim;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = Theme.of(context).scaffoldBackgroundColor;

    final gradientColors = isDark
        ? const [
            Color(0xFF1D1D22), // subtle obsidian charcoal
            Color(0xFF121215),
            Color(0xFF09090B), // matches darkBackground
          ]
        : const [
            Color(0xFF9C6D3D), // warm sandalwood bronze
            Color(0xFFD9BC95),
            Color(0xFFF5EDE0), // matches lightBackground
          ];

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: gradientColors,
              ),
            ),
          ),
          // Soft golden radial aura inspired by the Kathā Sindhu splash
          Positioned(
            top: -height * 0.25,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: height * 1.4,
                height: height * 1.4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFF2B84B).withValues(alpha: isDark ? 0.26 : 0.30),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Attempt to load the real photo if the user has added it
          Image.asset(
            slot.assetPath,
            fit: BoxFit.cover,
            alignment: alignment,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          // Subtle top scrim for bright-sky paintings so header titles stay crisp
          if (topScrim)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x8C09090B),
                    Color(0x3809090B),
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.28, 0.50],
                ),
              ),
            ),
          // Subtle bottom-edge fade so the photo stays clear and vivid
          // while blending seamlessly into the active theme background.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  bg.withValues(alpha: isDark ? 0.55 : 0.42),
                  bg,
                ],
                stops: const [0.0, 0.80, 0.92, 1.0],
              ),
            ),
          ),
          if (child != null)
            SafeArea(
              bottom: false,
              child: child!,
            ),
        ],
      ),
    );
  }
}

/// Full-screen blurred warm sunrise backdrop used on Login & Registration.
/// Keeps the devotional Prabhupāda painting glowing gently behind frosted inputs.
class SpiritualAuthBackdrop extends StatelessWidget {
  const SpiritualAuthBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          SpiritualArtworkSlot.splash.assetPath,
          fit: BoxFit.cover,
          alignment: const Alignment(0, 0.15),
          errorBuilder: (_, _, _) => const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFC96A22), Color(0xFF4F2309)],
              ),
            ),
          ),
        ),
        // Subtle soft blur so foreground typography & inputs stay effortless to read
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x521F0E03),
                  Color(0x6E1B0C02),
                  Color(0xAD140902),
                ],
                stops: [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
