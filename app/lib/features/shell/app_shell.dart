import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/artwork_palette.dart';
import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/animated_mesh_backdrop.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../radio/radio_screen.dart';
import '../replay/replay_screen.dart';
import '../search/search_screen.dart';
import 'mini_player.dart';

/// AppShell matching Screenshots 2, 3, 5, 6:
/// - Floating frosted MiniPlayer
/// - Floating frosted pill nav bar (Home, Radio, Replay, Library)
/// - Standalone circular frosted Search button on the right
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  static const _screens = [
    HomeScreen(),
    RadioScreen(),
    ReplayScreen(),
    LibraryScreen(),
  ];

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Consumer(
          builder: (context, ref, _) {
            final artworkColors = ref
                .watch(artworkColorsProvider)
                .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);
            final blur =
                ref.watch(settingsProvider.select((s) => s.blurIntensity));
            return Scaffold(
              body: AnimatedMeshBackdrop(
                colors: artworkColors,
                blurIntensity: blur,
                child: const SearchScreen(),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final artworkColors = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return Scaffold(
      extendBody: true,
      body: AnimatedMeshBackdrop(
        colors: artworkColors,
        blurIntensity: blurIntensity,
        child: Stack(
          children: [
            IndexedStack(
              index: _index,
              children: _screens,
            ),
            // BitChord-inspired soft bottom fade scrim behind the floating dock
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 120,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x0009090E),
                        Color(0xAA09090E),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GlassSurface(
                    borderRadius: ExpressiveRadii.pill,
                    blurSigma: 28 * blurIntensity,
                    opacity: 0.56,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _NavPill(
                          icon: Icons.home_rounded,
                          label: 'Home',
                          selected: _index == 0,
                          onTap: () => setState(() => _index = 0),
                        ),
                        _NavPill(
                          icon: Icons.radio_rounded,
                          label: 'Radio',
                          selected: _index == 1,
                          onTap: () => setState(() => _index = 1),
                        ),
                        _NavPill(
                          icon: Icons.auto_awesome_rounded,
                          label: 'Replay',
                          selected: _index == 2,
                          onTap: () => setState(() => _index = 2),
                        ),
                        _NavPill(
                          icon: Icons.library_music_rounded,
                          label: 'Library',
                          selected: _index == 3,
                          onTap: () => setState(() => _index = 3),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GlassSurface(
                  borderRadius: ExpressiveRadii.pill,
                  blurSigma: 28 * blurIntensity,
                  opacity: 0.56,
                  padding: const EdgeInsets.all(14),
                  onTap: _openSearch,
                  child: const Icon(Icons.search_rounded, size: 24),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NavPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: ExpressiveMotion.quick,
        curve: ExpressiveMotion.spatial,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(ExpressiveRadii.pill),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.68),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.68),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
