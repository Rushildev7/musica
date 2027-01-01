import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import 'equalizer_sheet.dart';

/// Frosted bottom sheet matching Screenshot 1:
/// Adaptive/Low/Medium/High/Lossless quality selector, Lifelike Audio toggle,
/// and 2×4 Spatial Audio grid.
class AudioQualitySheet extends ConsumerWidget {
  const AudioQualitySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.88,
        child: AudioQualitySheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final blurIntensity = settings.blurIntensity;
    final scheme = Theme.of(context).colorScheme;

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 32 * blurIntensity,
      opacity: 0.72,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                // Grouped quality selector card
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _QualityRow(
                        icon: Icons.auto_awesome_rounded,
                        iconColor: const Color(0xFF64D2FF),
                        title: 'Adaptive with Lifelike Audio',
                        subtitle:
                            'Always the best stream you can get, up to 256 kbps with Premium',
                        selected: settings.audioQuality == 'adaptive',
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setAudioQuality('adaptive'),
                      ),
                      const _SheetDivider(),
                      _QualityRow(
                        icon: Icons.data_saver_on_rounded,
                        title: 'Low',
                        subtitle:
                            'Data saver, for slow or weak connections (70 kbps Opus)',
                        selected: settings.audioQuality == 'low',
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setAudioQuality('low'),
                      ),
                      const _SheetDivider(),
                      _QualityRow(
                        icon: Icons.music_note_rounded,
                        title: 'Medium',
                        subtitle: 'Balanced, high-quality sound (130 kbps Opus)',
                        selected: settings.audioQuality == 'medium',
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setAudioQuality('medium'),
                      ),
                      const _SheetDivider(),
                      _QualityRow(
                        icon: Icons.high_quality_rounded,
                        title: 'High (YT Premium)',
                        subtitle:
                            'High fidelity; needs YouTube Premium (256 kbps Opus)',
                        selected: settings.audioQuality == 'high',
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setAudioQuality('high'),
                      ),
                      const _SheetDivider(),
                      const _QualityRow(
                        icon: Icons.waves_rounded,
                        title: 'Lossless',
                        subtitle: 'Under maintenance',
                        selected: false,
                        locked: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'Lifelike Audio',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.graphic_eq_rounded,
                              color: Color(0xFF64D2FF),
                              size: 22,
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Text(
                                'Listening to the first seconds of the song',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Switch(
                              value: settings.lifelikeFirstSeconds,
                              activeThumbColor: Colors.white,
                              activeTrackColor: const Color(0xFF64D2FF),
                              onChanged: (v) async {
                                await ref
                                    .read(settingsProvider.notifier)
                                    .setLifelikeFirstSeconds(v);
                                await ref
                                    .read(playbackProvider.notifier)
                                    .applyEqualizerNow();
                              },
                            ),
                          ],
                        ),
                      ),
                      const _SheetDivider(),
                      ListTile(
                        leading: const Icon(Icons.surround_sound_rounded),
                        title: const Text(
                          "This phone's own Dolby Atmos",
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Open Dolby Atmos settings',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62),
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Use your device Sound settings to toggle system Dolby Atmos.',
                              ),
                            ),
                          );
                        },
                      ),
                      const _SheetDivider(),
                      ListTile(
                        leading: const Icon(
                          Icons.equalizer_rounded,
                          color: Color(0xFF64D2FF),
                        ),
                        title: const Text(
                          '5-band EQ, Crossfade & True Shuffle',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          settings.eqEnabled
                              ? '${settings.eqPreset} · Crossfade ${settings.crossfadeSeconds}s'
                              : 'Crossfade ${settings.crossfadeSeconds}s',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62),
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.pop(context);
                          EqualizerSheet.show(context);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'Spatial audio',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: SpatialAudioOption.all.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.35,
                  ),
                  itemBuilder: (context, idx) {
                    final option = SpatialAudioOption.all[idx];
                    final selected = settings.spatialMode == option.id;
                    return GestureDetector(
                      onTap: () async {
                        await ref
                            .read(settingsProvider.notifier)
                            .setSpatialMode(option.id);
                        ref
                            .read(playbackProvider.notifier)
                            .setSpatialActive(option.id != 'stereo');
                        await ref
                            .read(playbackProvider.notifier)
                            .applyEqualizerNow();
                      },
                      child: AnimatedContainer(
                        duration: ExpressiveMotion.quick,
                        curve: ExpressiveMotion.spatial,
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primaryContainer.withValues(alpha: 0.55)
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius:
                              BorderRadius.circular(ExpressiveRadii.md),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF90A8FF)
                                : Colors.white.withValues(alpha: 0.08),
                            width: selected ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _iconForSpatial(option.id),
                              size: 18,
                              color: Colors.white
                                  .withValues(alpha: selected ? 1.0 : 0.8),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                option.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconForSpatial(String id) => switch (id) {
        'stereo' => Icons.record_voice_over_rounded,
        'dolby_atmos' => Icons.surround_sound_rounded,
        'dolby_resonance' => Icons.blur_on_rounded,
        'dirac_live' => Icons.equalizer_rounded,
        'dts_x' => Icons.spatial_audio_rounded,
        'meridian' => Icons.graphic_eq_rounded,
        'thx' => Icons.theater_comedy_rounded,
        _ => Icons.spatial_tracking_rounded,
      };
}

class _QualityRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final bool selected;
  final bool locked;
  final VoidCallback? onTap;

  const _QualityRow({
    required this.icon,
    this.iconColor,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.locked = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dim = locked ? 0.45 : 1.0;
    return Material(
      color: selected
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.transparent,
      child: InkWell(
        onTap: locked ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(
                icon,
                color: (iconColor ?? Colors.white).withValues(alpha: dim),
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: Colors.white.withValues(alpha: dim),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: locked ? 0.35 : 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              if (locked)
                Icon(
                  Icons.lock_rounded,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.45),
                )
              else if (selected)
                const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF64D2FF),
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetDivider extends StatelessWidget {
  const _SheetDivider();

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.08),
      );
}
