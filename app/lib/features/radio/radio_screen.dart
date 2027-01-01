import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';

/// Radio tab matching Screenshot 5:
/// Hero "Your station" collage card + 2×3 gradient geometric mix grid + "Your mixes" shelf.
class RadioScreen extends ConsumerWidget {
  const RadioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(libraryProvider.select((s) => s.recent));
    final liked = ref.watch(libraryProvider.select((s) => s.liked));
    final shelvesAsync = ref.watch(homeShelvesProvider);

    final stationArtists = recent.isNotEmpty
        ? recent.map((t) => t.primaryArtistName).toSet().take(3).join(', ')
        : 'Seeded from your listening';

    const mixes = [
      _MixSpec(
        title: 'My\nSupermix',
        colors: [Color(0xFFFF1F6E), Color(0xFF4B0F9E)],
        pattern: _MixPattern.hourglass,
        query: 'top hits popular music',
      ),
      _MixSpec(
        title: 'Discover Mix',
        colors: [Color(0xFF1A6BFF), Color(0xFF0A2463)],
        pattern: _MixPattern.circles,
        query: 'new indie discovery music',
      ),
      _MixSpec(
        title: 'New\nRelease Mix',
        colors: [Color(0xFFFF8A00), Color(0xFF6B1111)],
        pattern: _MixPattern.waves,
        query: 'latest new music releases',
      ),
      _MixSpec(
        title: 'Replay Mix',
        colors: [Color(0xFF7B61FF), Color(0xFF1D0D52)],
        pattern: _MixPattern.torus,
        query: 'best throwback hits',
      ),
      _MixSpec(
        title: 'Archive Mix',
        colors: [Color(0xFF00B894), Color(0xFF0B3B32)],
        pattern: _MixPattern.stacks,
        query: 'classic timeless songs',
      ),
      _MixSpec(
        title: 'Liked Music',
        colors: [Color(0xFFFF2E6E), Color(0xFF5A0A26)],
        pattern: _MixPattern.hearts,
        query: '',
        playLiked: true,
      ),
    ];

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Radio',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          // Hero "Your station" card
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: _YourStationCard(
                subtitle: stationArtists.isNotEmpty
                    ? '$stationArtists and more'
                    : 'Your personal nonstop radio',
                thumbnails: recent
                    .map((t) => t.thumbnailUrl)
                    .whereType<String>()
                    .take(6)
                    .toList(),
                onPlay: () {
                  if (recent.isNotEmpty) {
                    ref
                        .read(playbackProvider.notifier)
                        .startRadio(recent.first);
                  } else if (liked.isNotEmpty) {
                    ref.read(playbackProvider.notifier).startRadio(liked.first);
                  } else {
                    shelvesAsync.whenData((shelves) {
                      if (shelves.isNotEmpty && shelves.first.items.isNotEmpty) {
                        ref
                            .read(playbackProvider.notifier)
                            .startRadio(shelves.first.items.first);
                      }
                    });
                  }
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          // 2×3 gradient geometric mix grid
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              itemCount: mixes.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              itemBuilder: (context, idx) {
                final mix = mixes[idx];
                return _MixTile(
                  spec: mix,
                  onTap: () async {
                    if (mix.playLiked) {
                      if (liked.isNotEmpty) {
                        await ref.read(playbackProvider.notifier).playTrack(
                              liked.first,
                              queue: liked,
                              sourceLabel: 'Liked Music',
                              fetchRelated: false,
                            );
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Like a few songs first!'),
                            ),
                          );
                        }
                      }
                      return;
                    }
                    final api = ref.read(apiClientProvider);
                    final tracks = await api.search(mix.query, limit: 20);
                    if (tracks.isNotEmpty) {
                      await ref.read(playbackProvider.notifier).playTrack(
                            tracks.first,
                            queue: tracks,
                            sourceLabel: mix.title.replaceAll('\n', ' '),
                            fetchRelated: false,
                          );
                    }
                  },
                );
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
          // Custom Radio Tuner card
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(child: _RadioTunerCard()),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Your mixes',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(
            child: shelvesAsync.when(
              loading: () => const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox(height: 40),
              data: (shelves) {
                final items = shelves.length > 1
                    ? shelves[1].items
                    : (shelves.isNotEmpty ? shelves.first.items : <Track>[]);
                return SizedBox(
                  height: 185,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, idx) {
                      final t = items[idx];
                      return SizedBox(
                        width: 138,
                        child: GestureDetector(
                          onTap: () => ref
                              .read(playbackProvider.notifier)
                              .playTrack(
                                t,
                                queue: items,
                                sourceLabel: 'Your mixes',
                              ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(ExpressiveRadii.md),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: t.thumbnailUrl != null
                                      ? CachedNetworkImage(
                                          imageUrl: t.thumbnailUrl!,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 320,
                                        )
                                      : Container(
                                          color: Colors.white
                                              .withValues(alpha: 0.1),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 190)),
        ],
      ),
    );
  }
}

class _YourStationCard extends StatelessWidget {
  final String subtitle;
  final List<String> thumbnails;
  final VoidCallback onPlay;

  const _YourStationCard({
    required this.subtitle,
    required this.thumbnails,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
      child: SizedBox(
        height: 205,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF283A3A), Color(0xFF14181F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
            if (thumbnails.isNotEmpty)
              Opacity(
                opacity: 0.55,
                child: Transform.rotate(
                  angle: -0.18,
                  child: Transform.scale(
                    scale: 1.25,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: 6,
                      itemBuilder: (context, idx) {
                        final url = thumbnails[idx % thumbnails.length];
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: CachedNetworkImage(
                            imageUrl: url,
                            fit: BoxFit.cover,
                            memCacheWidth: 260,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Your station',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: onPlay,
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.black,
                        size: 30,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _MixPattern { hourglass, circles, waves, torus, stacks, hearts }

class _MixSpec {
  final String title;
  final List<Color> colors;
  final _MixPattern pattern;
  final String query;
  final bool playLiked;

  const _MixSpec({
    required this.title,
    required this.colors,
    required this.pattern,
    required this.query,
    this.playLiked = false,
  });
}

class _MixTile extends StatelessWidget {
  final _MixSpec spec;
  final VoidCallback onTap;

  const _MixTile({required this.spec, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: spec.colors,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _MixPatternPainter(spec.pattern)),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Text(
                    spec.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      height: 1.12,
                      color: Colors.white,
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

class _MixPatternPainter extends CustomPainter {
  final _MixPattern pattern;
  const _MixPatternPainter(this.pattern);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = Colors.white.withValues(alpha: 0.42);

    switch (pattern) {
      case _MixPattern.hourglass:
        for (var i = -5; i <= 5; i++) {
          final path = Path();
          for (var x = 0.0; x <= size.width; x += 6) {
            final t = (x / size.width) * 2 - 1;
            final amp = (0.08 + t.abs() * 0.22) * size.height;
            final y = size.height * 0.34 + i * 2.5 * (t.abs() + 0.1) + math.sin(t * 2) * amp * 0.15;
            if (x == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          canvas.drawPath(path, paint);
        }
      case _MixPattern.circles:
        final center = Offset(size.width * 0.5, size.height * 0.42);
        for (var r = 6.0; r < size.width * 0.65; r += 6) {
          canvas.drawCircle(center, r, paint);
        }
      case _MixPattern.waves:
        for (var i = 0; i < 12; i++) {
          final path = Path();
          final baseY = size.height * 0.15 + i * 5.2;
          for (var x = 0.0; x <= size.width; x += 5) {
            final norm = x / size.width;
            final peak = math.exp(-math.pow((norm - 0.55) * 4, 2)) * 24;
            final y = baseY - peak * (0.4 + (12 - i) * 0.05);
            if (x == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          canvas.drawPath(path, paint);
        }
      case _MixPattern.torus:
        final c = Offset(size.width * 0.5, size.height * 0.4);
        for (var i = 0; i < 26; i++) {
          final a = (i / 26) * math.pi * 2;
          final ox = c.dx + math.cos(a) * 18;
          final oy = c.dy + math.sin(a) * 18;
          canvas.drawCircle(Offset(ox, oy), 22, paint..color = Colors.white.withValues(alpha: 0.28));
        }
      case _MixPattern.stacks:
        for (var i = 0; i < 7; i++) {
          canvas.save();
          canvas.translate(size.width * 0.5, size.height * 0.54 - i * 6.5);
          canvas.scale(1.0, 0.55);
          canvas.rotate(math.pi / 4);
          final rect = Rect.fromCenter(center: Offset.zero, width: 48, height: 48);
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(10)),
            paint,
          );
          canvas.restore();
        }
      case _MixPattern.hearts:
        final c = Offset(size.width * 0.5, size.height * 0.43);
        for (var s = 0.16; s <= 0.95; s += 0.1) {
          final path = Path();
          for (var t = 0.0; t <= math.pi * 2 + 0.1; t += 0.15) {
            final x = 16 * math.pow(math.sin(t), 3) * s * 2.4;
            final y = -(13 * math.cos(t) -
                    5 * math.cos(2 * t) -
                    2 * math.cos(3 * t) -
                    math.cos(4 * t)) *
                s *
                2.4;
            if (t == 0) {
              path.moveTo(c.dx + x, c.dy + y);
            } else {
              path.lineTo(c.dx + x, c.dy + y);
            }
          }
          canvas.drawPath(path, paint);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _MixPatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern;
}

class _RadioTunerCard extends ConsumerStatefulWidget {
  const _RadioTunerCard();

  @override
  ConsumerState<_RadioTunerCard> createState() => _RadioTunerCardState();
}

class _RadioTunerCardState extends ConsumerState<_RadioTunerCard> {
  String _mood = 'balanced';
  String _language = 'any';
  double _energy = 0.55;
  double _familiarity = 0.55;
  bool _tuning = false;

  static const _moods = ['balanced', 'chill', 'happy', 'focus', 'party', 'sad'];
  static const _languages = ['any', 'english', 'hindi', 'punjabi', 'korean', 'spanish'];

  Future<void> _launchTunedRadio() async {
    setState(() => _tuning = true);
    final tracks = await ref.read(apiClientProvider).tuneRadio(
          mood: _mood,
          energy: _energy,
          familiarity: _familiarity,
          language: _language,
          limit: 22,
        );
    if (!mounted) return;
    setState(() => _tuning = false);
    if (tracks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No tracks found for those tuner settings')),
      );
      return;
    }
    await ref.read(playbackProvider.notifier).playTrack(
          tracks.first,
          queue: tracks,
          sourceLabel: 'Tuned Radio · $_mood',
          fetchRelated: false,
        );
  }

  @override
  Widget build(BuildContext context) {
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return GlassSurface(
      borderRadius: ExpressiveRadii.lg,
      blurSigma: 24 * blurIntensity,
      opacity: 0.46,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, color: Color(0xFF64D2FF)),
              const SizedBox(width: 8),
              Text(
                'Tune Your Radio',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _moods
                .map(
                  (m) => ExpressivePillChip(
                    label: m[0].toUpperCase() + m.substring(1),
                    selected: _mood == m,
                    onTap: () => setState(() => _mood = m),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text('Energy', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const Spacer(),
              Text(
                _energy >= 0.7 ? 'High' : (_energy <= 0.32 ? 'Low' : 'Balanced'),
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ],
          ),
          Slider(
            value: _energy,
            onChanged: (v) => setState(() => _energy = v),
          ),
          Row(
            children: [
              const Text('Familiarity', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const Spacer(),
              Text(
                _familiarity >= 0.7
                    ? 'Popular hits'
                    : (_familiarity <= 0.3 ? 'Deep cuts' : 'Mix'),
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ],
          ),
          Slider(
            value: _familiarity,
            onChanged: (v) => setState(() => _familiarity = v),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _languages
                  .map(
                    (lang) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ExpressivePillChip(
                        label: lang == 'any'
                            ? 'Any lang'
                            : lang[0].toUpperCase() + lang.substring(1),
                        selected: _language == lang,
                        onTap: () => setState(() => _language = lang),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _tuning ? null : _launchTunedRadio,
              icon: _tuning
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radio_rounded),
              label: Text(_tuning ? 'Tuning station…' : 'Start Tuned Radio'),
            ),
          ),
        ],
      ),
    );
  }
}
