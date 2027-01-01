import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';

/// Built-in 5-band Equalizer + Crossfade (0-12s) + True Shuffle frosted sheet.
class EqualizerSheet extends ConsumerWidget {
  const EqualizerSheet({super.key});

  static const _bandLabels = ['60Hz', '230Hz', '910Hz', '3.6k', '14k'];

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.84,
        child: EqualizerSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final shuffle = ref.watch(playbackProvider.select((s) => s.shuffle));

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 32 * settings.blurIntensity,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'EQ & Transitions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Spacer(),
              Switch(
                value: settings.eqEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: const Color(0xFF64D2FF),
                onChanged: (v) async {
                  await ref.read(settingsProvider.notifier).setEqEnabled(v);
                  await ref.read(playbackProvider.notifier).applyEqualizerNow();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                // Presets
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppSettings.eqPresets.keys.map((preset) {
                    return ExpressivePillChip(
                      label: preset,
                      selected: settings.eqPreset == preset,
                      onTap: () async {
                        await ref
                            .read(settingsProvider.notifier)
                            .setEqPreset(preset);
                        await ref
                            .read(playbackProvider.notifier)
                            .applyEqualizerNow();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                // 5-band vertical sliders
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                  ),
                  child: SizedBox(
                    height: 210,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < 5; i++)
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${settings.eqBands[i] >= 0 ? '+' : ''}${settings.eqBands[i].round()}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: settings.eqEnabled
                                        ? const Color(0xFF64D2FF)
                                        : Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Slider(
                                      value: settings.eqBands[i],
                                      min: -10,
                                      max: 10,
                                      divisions: 20,
                                      onChanged: settings.eqEnabled
                                          ? (v) async {
                                              await ref
                                                  .read(
                                                    settingsProvider.notifier,
                                                  )
                                                  .setEqBand(i, v);
                                              await ref
                                                  .read(
                                                    playbackProvider.notifier,
                                                  )
                                                  .applyEqualizerNow();
                                            }
                                          : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  _bandLabels[i],
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                // Crossfade slider
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.blur_linear_rounded, size: 20),
                          const SizedBox(width: 8),
                          const Text(
                            'Crossfade',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            settings.crossfadeSeconds == 0
                                ? 'Off'
                                : '${settings.crossfadeSeconds}s',
                            style: const TextStyle(
                              color: Color(0xFF64D2FF),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.crossfadeSeconds.toDouble(),
                        min: 0,
                        max: 12,
                        divisions: 12,
                        onChanged: (v) => ref
                            .read(settingsProvider.notifier)
                            .setCrossfadeSeconds(v.round()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // True Shuffle toggle
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.shuffle_rounded, size: 22),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'True Random Shuffle',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Plays every song once before repeating',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: shuffle,
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF64D2FF),
                        onChanged: (_) => ref
                            .read(playbackProvider.notifier)
                            .toggleShuffle(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
