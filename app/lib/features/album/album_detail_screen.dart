import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/artwork_palette.dart';
import '../../core/widgets/animated_mesh_backdrop.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../player/track_menu_sheet.dart';
import '../shell/mini_player.dart';

/// Full Album Detail Page backed by `GET /api/album/{browse_id}`.
class AlbumDetailScreen extends ConsumerStatefulWidget {
  final String albumId;
  final String albumTitle;
  final String? initialArtist;
  final String? initialThumbnailUrl;

  const AlbumDetailScreen({
    super.key,
    required this.albumId,
    required this.albumTitle,
    this.initialArtist,
    this.initialThumbnailUrl,
  });

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  late Future<AlbumDetailData?> _albumFuture;

  @override
  void initState() {
    super.initState();
    _albumFuture = ref.read(apiClientProvider).getAlbum(widget.albumId);
  }

  @override
  Widget build(BuildContext context) {
    final isLiked = ref.watch(
      libraryProvider.select((s) => s.isAlbumLiked(widget.albumId)),
    );
    final artworkColors = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const SafeArea(
        minimum: EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: MiniPlayer(),
      ),
      body: AnimatedMeshBackdrop(
        colors: artworkColors,
        child: FutureBuilder<AlbumDetailData?>(
          future: _albumFuture,
          builder: (context, snapshot) {
            final album = snapshot.data;
            final title = album?.title ?? widget.albumTitle;
            final artist = album?.artistDisplay ?? widget.initialArtist ?? '';
            final thumb = album?.thumbnailUrl ?? widget.initialThumbnailUrl;
            final year = album?.year;
            final tracks = album?.tracks ?? const <Track>[];

            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 280,
                  pinned: true,
                  backgroundColor: Colors.transparent,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumb != null)
                          CachedNetworkImage(
                            imageUrl: thumb,
                            fit: BoxFit.cover,
                            memCacheWidth: 720,
                          )
                        else
                          Container(color: Colors.white.withValues(alpha: 0.08)),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x33000000),
                                Color(0xAA0A0A10),
                                Color(0xEE09090E),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          bottom: 58,
                          child: Text(
                            year != null ? '$artist • $year' : artist,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () => ref
                                  .read(playbackProvider.notifier)
                                  .playTrack(
                                    tracks.first,
                                    queue: tracks,
                                    sourceLabel: title,
                                    fetchRelated: false,
                                  ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play album'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: tracks.isEmpty
                              ? null
                              : () {
                                  final shuffled = List<Track>.from(tracks)
                                    ..shuffle();
                                  ref
                                      .read(playbackProvider.notifier)
                                      .playTrack(
                                        shuffled.first,
                                        queue: shuffled,
                                        sourceLabel: '$title Shuffle',
                                        fetchRelated: false,
                                      );
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Shuffle'),
                        ),
                        IconButton.filledTonal(
                          tooltip: isLiked ? 'Unlike album' : 'Like album',
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .toggleLikeAlbum(
                                SavedAlbum(
                                  id: widget.albumId,
                                  title: title,
                                  artist: artist,
                                  thumbnailUrl: thumb,
                                  tracks: tracks,
                                ),
                              ),
                          icon: Icon(
                            isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isLiked ? const Color(0xFFFF4F79) : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (tracks.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('Album tracklist unavailable.'),
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, idx) {
                      final t = tracks[idx];
                      return ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 20),
                        leading: SizedBox(
                          width: 28,
                          child: Text(
                            '${idx + 1}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                        title: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          t.formattedDuration,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.more_vert_rounded),
                          onPressed: () => TrackMenuSheet.show(context, t),
                        ),
                        onTap: () => ref
                            .read(playbackProvider.notifier)
                            .playTrack(
                              t,
                              queue: tracks,
                              sourceLabel: title,
                              fetchRelated: false,
                            ),
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            );
          },
        ),
      ),
    );
  }
}
