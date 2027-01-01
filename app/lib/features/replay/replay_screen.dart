import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';
import '../artist/artist_detail_screen.dart';

/// Replay tab matching Screenshot 3:
/// Segmented period selector, horizontal stat cards, "Watch your Replay story" CTA,
/// ranked Top songs, and ranked Top artists.
class ReplayScreen extends ConsumerStatefulWidget {
  const ReplayScreen({super.key});

  @override
  ConsumerState<ReplayScreen> createState() => _ReplayScreenState();
}

class _ReplayScreenState extends ConsumerState<ReplayScreen> {
  ReplayPeriod _period = ReplayPeriod.all;

  String get _periodLabel => switch (_period) {
        ReplayPeriod.week => 'This week',
        ReplayPeriod.month => 'This month',
        ReplayPeriod.year => 'This year',
        ReplayPeriod.all => 'All time',
      };

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(replayStatsProvider(_period));
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Replay',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  Text(
                    _periodLabel,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.white.withValues(alpha: 0.68),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Segmented period pill bar
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(ExpressiveRadii.pill),
                ),
                child: Row(
                  children: [
                    for (final entry in const [
                      (ReplayPeriod.week, 'This week'),
                      (ReplayPeriod.month, 'This month'),
                      (ReplayPeriod.year, 'This year'),
                      (ReplayPeriod.all, 'All time'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _period = entry.$1),
                          child: AnimatedContainer(
                            duration: ExpressiveMotion.quick,
                            curve: ExpressiveMotion.spatial,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _period == entry.$1
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius:
                                  BorderRadius.circular(ExpressiveRadii.pill),
                            ),
                            child: Text(
                              entry.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _period == entry.$1
                                    ? Colors.black
                                    : Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          // Horizontal Listening Experience cards
          SliverToBoxAdapter(
            child: SizedBox(
              height: 196,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  _ReplayHeroCard(
                    eyebrow: 'YOUR LISTENING EXPERIENCE',
                    bigText: '${stats.totalMinutes}',
                    label: 'MINUTES LISTENED',
                    footerTitle: 'MUSICA LISTENER',
                    footerSub: '${stats.totalPlays} plays',
                    gradient: const [Color(0xFF1A2438), Color(0xFF0A0A12)],
                  ),
                  const SizedBox(width: 12),
                  _ReplayHeroCard(
                    eyebrow: 'YOUR LISTENING EXPERIENCE',
                    bigText: stats.topSong?.title ?? 'Play music',
                    label: 'TOP SONG',
                    footerTitle: 'MUSICA LISTENER',
                    footerSub: stats.topSong?.artistDisplay ?? 'Start listening',
                    gradient: const [Color(0xFF3E1C1A), Color(0xFF120C0E)],
                  ),
                  const SizedBox(width: 12),
                  _ReplayHeroCard(
                    eyebrow: 'YOUR LISTENING EXPERIENCE',
                    bigText: stats.topArtist?.name ?? 'Discover',
                    label: 'TOP ARTIST',
                    footerTitle: 'MUSICA LISTENER',
                    footerSub: stats.topArtist != null
                        ? '${stats.topArtist!.plays} plays'
                        : 'No plays yet',
                    gradient: const [Color(0xFF281C3E), Color(0xFF0D0A14)],
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          // Watch your Replay story CTA
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: GlassSurface(
                blurSigma: 22 * blurIntensity,
                opacity: 0.42,
                borderRadius: ExpressiveRadii.md,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                onTap: () => ReplayStorySheet.show(context, stats, _periodLabel),
                child: const Row(
                  children: [
                    Icon(Icons.play_arrow_rounded, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Watch your Replay story',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Top songs',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          if (stats.topSongs.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Play songs to populate your Replay charts.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: stats.topSongs.length,
              itemBuilder: (context, idx) {
                final ranked = stats.topSongs[idx];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: idx == 0
                                ? const Color(0xFFFF4F79)
                                : Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: ranked.track.thumbnailUrl != null
                            ? CachedNetworkImage(
                                imageUrl: ranked.track.thumbnailUrl!,
                                width: 46,
                                height: 46,
                                fit: BoxFit.cover,
                                memCacheWidth: 140,
                              )
                            : Container(
                                width: 46,
                                height: 46,
                                color: Colors.white.withValues(alpha: 0.1),
                                child: const Icon(Icons.music_note_rounded),
                              ),
                      ),
                    ],
                  ),
                  title: Text(
                    ranked.track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    ranked.track.artistDisplay,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.62)),
                  ),
                  trailing: Text(
                    ranked.plays == 1 ? '1 play' : '${ranked.plays} plays',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  onTap: () => ref.read(playbackProvider.notifier).playTrack(
                        ranked.track,
                        queue: stats.topSongs.map((e) => e.track).toList(),
                        sourceLabel: 'Replay Top Songs',
                      ),
                );
              },
            ),
          if (stats.topArtists.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Top artists',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            SliverList.builder(
              itemCount: stats.topArtists.length,
              itemBuilder: (context, idx) {
                final artist = stats.topArtists[idx];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: SizedBox(
                    width: 24,
                    child: Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: idx == 0
                            ? const Color(0xFFFF4F79)
                            : Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  title: Text(
                    artist.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: Text(
                    artist.plays == 1 ? '1 play' : '${artist.plays} plays',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  onTap: () async {
                    final nav = Navigator.of(context);
                    final found = await ref
                        .read(apiClientProvider)
                        .searchArtists(artist.name, limit: 1);
                    if (found.isNotEmpty) {
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => ArtistDetailScreen(
                            artistId: found.first.id,
                            artistName: found.first.name,
                            initialThumbnailUrl: found.first.thumbnailUrl,
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 190)),
        ],
      ),
    );
  }
}

class _ReplayHeroCard extends StatelessWidget {
  final String eyebrow;
  final String bigText;
  final String label;
  final String footerTitle;
  final String footerSub;
  final List<Color> gradient;

  const _ReplayHeroCard({
    required this.eyebrow,
    required this.bigText,
    required this.label,
    required this.footerTitle,
    required this.footerSub,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 270,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  eyebrow,
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ),
              Icon(
                Icons.waves_rounded,
                size: 22,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ],
          ),
          const Spacer(),
          Text(
            bigText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
          const Spacer(),
          Text(
            footerTitle,
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            footerSub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.68),
            ),
          ),
        ],
      ),
    );
  }
}

class ReplayStorySheet extends StatefulWidget {
  final ReplayStats stats;
  final String periodLabel;

  const ReplayStorySheet({
    super.key,
    required this.stats,
    required this.periodLabel,
  });

  static Future<void> show(
    BuildContext context,
    ReplayStats stats,
    String periodLabel,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: ReplayStorySheet(stats: stats, periodLabel: periodLabel),
      ),
    );
  }

  @override
  State<ReplayStorySheet> createState() => _ReplayStorySheetState();
}

class _ReplayStorySheetState extends State<ReplayStorySheet> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      (
        '${widget.stats.totalMinutes}',
        'minutes listened',
        '${widget.stats.totalPlays} total plays in ${widget.periodLabel}',
        [const Color(0xFF4B0F9E), const Color(0xFFFF1F6E)],
      ),
      (
        widget.stats.topSong?.title ?? 'Your sound',
        'was your #1 song',
        widget.stats.topSong?.artistDisplay ?? 'Keep listening to unlock',
        [const Color(0xFF0A2463), const Color(0xFF1A6BFF)],
      ),
      (
        widget.stats.topArtist?.name ?? 'Your vibe',
        'was your top artist',
        widget.stats.topArtist != null
            ? '${widget.stats.topArtist!.plays} plays'
            : 'Build your Replay story',
        [const Color(0xFF6B1111), const Color(0xFFFF8A00)],
      ),
    ];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _page = i),
            itemCount: slides.length,
            itemBuilder: (context, idx) {
              final s = slides[idx];
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: s.$4,
                  ),
                ),
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.periodLabel.toUpperCase(),
                      style: TextStyle(
                        letterSpacing: 2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s.$1,
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.$2,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.$3,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Positioned(
            top: 16,
            left: 20,
            right: 20,
            child: Row(
              children: [
                for (var i = 0; i < slides.length; i++)
                  Expanded(
                    child: Container(
                      height: 3.5,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i <= _page
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
