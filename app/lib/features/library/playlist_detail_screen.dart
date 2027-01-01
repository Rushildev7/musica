import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/artwork_palette.dart';
import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/animated_mesh_backdrop.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../shell/mini_player.dart';

class PlaylistDetailScreen extends ConsumerWidget {
  final String title;
  final List<Track> tracks;
  final String? playlistId;

  const PlaylistDetailScreen({
    super.key,
    required this.title,
    required this.tracks,
    this.playlistId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));
    final artworkColors = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);

    final liveTracks = playlistId == null
        ? ref.watch(libraryProvider.select((s) => s.liked))
        : ref
                .watch(libraryProvider.select((s) => s.playlists))
                .where((p) => p.id == playlistId)
                .map((p) => p.tracks)
                .firstOrNull ??
            tracks;

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const SafeArea(
        minimum: EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: MiniPlayer(),
      ),
      body: AnimatedMeshBackdrop(
        colors: artworkColors,
        blurIntensity: blurIntensity,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 170,
              pinned: true,
              backgroundColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (liveTracks.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () => ref
                            .read(playbackProvider.notifier)
                            .playTrack(liveTracks.first, queue: liveTracks),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Play all'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () {
                          final shuffled = List<Track>.from(liveTracks)
                            ..shuffle();
                          ref
                              .read(playbackProvider.notifier)
                              .playTrack(shuffled.first, queue: shuffled);
                        },
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('Shuffle'),
                      ),
                      if (playlistId != null) ...[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Remove duplicates',
                          onPressed: () async {
                            final removed = await ref
                                .read(libraryProvider.notifier)
                                .removeDuplicatesFromPlaylist(playlistId!);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  removed == 0
                                      ? 'No duplicate songs found'
                                      : 'Removed $removed duplicate track(s)',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.cleaning_services_rounded),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (liveTracks.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No tracks here yet',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: liveTracks.length,
                itemBuilder: (context, idx) {
                  final track = liveTracks[idx];
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ExpressiveRadii.md),
                    ),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: track.thumbnailUrl != null
                          ? CachedNetworkImage(
                              imageUrl: track.thumbnailUrl!,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              width: 50,
                              height: 50,
                              color: Colors.white.withValues(alpha: 0.1),
                              child: const Icon(Icons.music_note_rounded),
                            ),
                    ),
                    title: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      track.artistDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: playlistId != null
                        ? IconButton(
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                            onPressed: () => ref
                                .read(libraryProvider.notifier)
                                .removeTrackFromPlaylist(
                                    playlistId!, track.videoId),
                          )
                        : null,
                    onTap: () => ref
                        .read(playbackProvider.notifier)
                        .playTrack(track, queue: liveTracks),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
