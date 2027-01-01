import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/artwork_palette.dart';
import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/animated_mesh_backdrop.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../album/album_detail_screen.dart';
import '../player/track_menu_sheet.dart';

/// Full-featured Artist Detail Page:
/// Hero banner, Follow/Following toggle, Play/Shuffle/Radio, Top Songs, and Albums carousel.
class ArtistDetailScreen extends ConsumerStatefulWidget {
  final String artistId;
  final String artistName;
  final String? initialThumbnailUrl;

  const ArtistDetailScreen({
    super.key,
    required this.artistId,
    required this.artistName,
    this.initialThumbnailUrl,
  });

  @override
  ConsumerState<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends ConsumerState<ArtistDetailScreen> {
  late Future<ArtistDetailData?> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = ref.read(apiClientProvider).getArtist(widget.artistId);
  }

  @override
  Widget build(BuildContext context) {
    final isFollowed = ref.watch(
      libraryProvider.select((s) => s.isArtistFollowed(widget.artistId)),
    );
    final artworkColors = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);

    return Scaffold(
      body: AnimatedMeshBackdrop(
        colors: artworkColors,
        child: FutureBuilder<ArtistDetailData?>(
          future: _detailFuture,
          builder: (context, snapshot) {
            final detail = snapshot.data;
            final name = detail?.name ?? widget.artistName;
            final thumb = detail?.thumbnailUrl ?? widget.initialThumbnailUrl;
            final subs = detail?.subscribers;
            final tracks = detail?.topTracks ?? const <Track>[];
            final albums = detail?.albums ?? const <AlbumSummary>[];

            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 280,
                  pinned: true,
                  backgroundColor: Colors.transparent,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(
                      name,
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
                          Container(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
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
                        if (subs != null)
                          Positioned(
                            left: 20,
                            bottom: 58,
                            child: Text(
                              subs,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.78),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // Action buttons row
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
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
                                    sourceLabel: name,
                                  ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play'),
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
                                        sourceLabel: '$name Shuffle',
                                      );
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Shuffle'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .toggleFollowArtist(
                                FollowedArtist(
                                  id: widget.artistId,
                                  name: name,
                                  thumbnailUrl: thumb,
                                ),
                              ),
                          icon: Icon(
                            isFollowed
                                ? Icons.check_rounded
                                : Icons.person_add_alt_rounded,
                          ),
                          label: Text(isFollowed ? 'Following' : 'Follow'),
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
                  ),
                if (tracks.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Top songs',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, idx) {
                      final t = tracks[idx];
                      return ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 20),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: t.thumbnailUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: t.thumbnailUrl!,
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
                        title: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          t.artistDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.more_vert_rounded),
                          onPressed: () => TrackMenuSheet.show(context, t),
                        ),
                        onTap: () => ref
                            .read(playbackProvider.notifier)
                            .playTrack(t, queue: tracks, sourceLabel: name),
                      );
                    },
                  ),
                ],
                if (albums.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 22)),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Albums',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 196,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        scrollDirection: Axis.horizontal,
                        itemCount: albums.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) {
                          final a = albums[idx];
                          return GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AlbumDetailScreen(
                                  albumId: a.id,
                                  albumTitle: a.title,
                                  initialArtist: name,
                                  initialThumbnailUrl: a.thumbnailUrl,
                                ),
                              ),
                            ),
                            child: SizedBox(
                              width: 138,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      ExpressiveRadii.md,
                                    ),
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: a.thumbnailUrl != null
                                          ? CachedNetworkImage(
                                              imageUrl: a.thumbnailUrl!,
                                              fit: BoxFit.cover,
                                              memCacheWidth: 320,
                                            )
                                          : Container(
                                              color: Colors.white
                                                  .withValues(alpha: 0.1),
                                              child: const Icon(
                                                Icons.album_rounded,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    a.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (a.year != null)
                                    Text(
                                      a.year!,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color:
                                            Colors.white.withValues(alpha: 0.6),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            );
          },
        ),
      ),
    );
  }
}
