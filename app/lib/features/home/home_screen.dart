import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../player/track_menu_sheet.dart';
import '../settings/settings_screen.dart';
import '../shell/mini_player.dart';

/// Listen Now (Home) screen matching Screenshot 6.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _recentsGrid = false;

  static const _moods = [
    ('All', Icons.explore_rounded),
    ('Relax', Icons.self_improvement_rounded),
    ('Sleep', Icons.dark_mode_rounded),
    ('Energize', Icons.local_fire_department_rounded),
    ('Focus', Icons.headphones_rounded),
    ('Chill', Icons.wb_twilight_rounded),
    ('Workout', Icons.fitness_center_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final shelvesAsync = ref.watch(homeShelvesProvider);
    final selectedMood = ref.watch(homeMoodProvider);
    final recent = ref.watch(libraryProvider.select((s) => s.recent));
    final currentVideoId = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.videoId),
    );
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(homeShelvesProvider);
          await ref.read(homeShelvesProvider.future);
        },
        child: CustomScrollView(
          slivers: [
            // Top bar: wave icon left + circular settings button right
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 4),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    const Text(
                      'Musica.',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const Spacer(),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const Scaffold(
                            extendBody: true,
                            bottomNavigationBar: SafeArea(
                              minimum: EdgeInsets.fromLTRB(14, 0, 14, 12),
                              child: MiniPlayer(),
                            ),
                            body: SettingsScreen(),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.more_vert_rounded),
                    ),
                  ],
                ),
              ),
            ),
            // Large "Listen Now" title
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Listen Now',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ),
            // Mood filter pills with icons
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: _moods.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final (label, icon) = _moods[idx];
                    return ExpressivePillChip(
                      label: label,
                      icon: icon,
                      selected: selectedMood == label,
                      onTap: () =>
                          ref.read(homeMoodProvider.notifier).state = label,
                    );
                  },
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
            // Recents 4-row horizontal paged list (or grid)
            if (recent.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Text(
                        'Recents',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          _recentsGrid
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                          size: 21,
                        ),
                        onPressed: () =>
                            setState(() => _recentsGrid = !_recentsGrid),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _recentsGrid
                    ? SizedBox(
                        height: 196,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          scrollDirection: Axis.horizontal,
                          itemCount: recent.take(12).length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, idx) => _TrackCard(
                            track: recent[idx],
                            queue: recent,
                            sourceLabel: 'Recents',
                          ),
                        ),
                      )
                    : _PagedRecentsRows(
                        tracks: recent.take(16).toList(),
                        currentVideoId: currentVideoId,
                      ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 22)),
            ],
            // Live YouTube Music shelves
            shelvesAsync.when(
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: GlassSurface(
                    padding: const EdgeInsets.all(20),
                    blurSigma: 22 * blurIntensity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.cloud_off_rounded, size: 22),
                            SizedBox(width: 10),
                            Text(
                              'Companion backend offline',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Start the FastAPI backend inside /backend and check the URL in Settings.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.tonalIcon(
                          onPressed: () => ref.invalidate(homeShelvesProvider),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              data: (shelves) => SliverList.builder(
                itemCount: shelves.length,
                itemBuilder: (context, idx) {
                  final shelf = shelves[idx];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: Text(
                            shelf.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        SizedBox(
                          height: 204,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            scrollDirection: Axis.horizontal,
                            itemCount: shelf.items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, i) => _TrackCard(
                              track: shelf.items[i],
                              queue: shelf.items,
                              sourceLabel: shelf.title,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 190)),
          ],
        ),
      ),
    );
  }
}

class _PagedRecentsRows extends ConsumerWidget {
  final List<Track> tracks;
  final String? currentVideoId;

  const _PagedRecentsRows({
    required this.tracks,
    required this.currentVideoId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageCount = (tracks.length / 4).ceil();
    final rowCount = tracks.length.clamp(1, 4);
    final screenW = MediaQuery.of(context).size.width;
    final pageW = (screenW - 44).clamp(260.0, 380.0);

    return SizedBox(
      height: rowCount * 64.0,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: pageCount,
        itemBuilder: (context, pageIdx) {
          final start = pageIdx * 4;
          final pageTracks = tracks.skip(start).take(4).toList();
          return SizedBox(
            width: pageW,
            child: Column(
              children: pageTracks.map((track) {
                final isActive = track.videoId == currentVideoId;
                return SizedBox(
                  height: 64,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => ref
                        .read(playbackProvider.notifier)
                        .playTrack(track, queue: tracks, sourceLabel: 'Recents'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: track.thumbnailUrl != null
                                ? CachedNetworkImage(
                                    imageUrl: track.thumbnailUrl!,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 144,
                                  )
                                : Container(
                                    width: 48,
                                    height: 48,
                                    color: Colors.white.withValues(alpha: 0.1),
                                    child: const Icon(Icons.music_note_rounded),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: isActive
                                        ? const Color(0xFFFF4F79)
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  track.artistDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white.withValues(alpha: 0.62),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 19,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                            onPressed: () => TrackMenuSheet.show(context, track),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    );
  }
}

class _TrackCard extends ConsumerWidget {
  final Track track;
  final List<Track> queue;
  final String sourceLabel;

  const _TrackCard({
    required this.track,
    required this.queue,
    required this.sourceLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 148,
      child: GestureDetector(
        onTap: () => ref.read(playbackProvider.notifier).playTrack(
              track,
              queue: queue,
              sourceLabel: sourceLabel,
            ),
        onLongPress: () => TrackMenuSheet.show(context, track),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(ExpressiveRadii.md),
              child: AspectRatio(
                aspectRatio: 1,
                child: track.thumbnailUrl != null
                    ? CachedNetworkImage(
                        imageUrl: track.thumbnailUrl!,
                        fit: BoxFit.cover,
                        memCacheWidth: 360,
                      )
                    : Container(
                        color: scheme.surfaceContainerHigh,
                        child: const Icon(Icons.music_note_rounded, size: 40),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            const SizedBox(height: 2),
            Text(
              track.artistDisplay,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
