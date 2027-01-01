import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../album/album_detail_screen.dart';
import '../player/track_menu_sheet.dart';
import '../search/search_screen.dart';
import '../shell/mini_player.dart';

/// Full-featured Artist Detail Page matching the Seedhe Maut screenshots:
/// - Full-bleed hero image fading into dark canvas
/// - Centered Artist Name + subscribers · views
/// - Centered 3-button row: Radio | Large White Shuffle | Follow/Following
/// - Popular (expandable "More" link)
/// - Singles carousel (clickable → AlbumDetailScreen)
/// - Albums carousel (clickable → AlbumDetailScreen)
/// - Videos 16:9 carousel (clickable → plays track)
/// - Related Artists circular portraits (clickable → ArtistDetailScreen)
/// - Tinted Description card
/// - Pinned floating bottom bar: Home circle | MiniPlayer | Search circle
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
  bool _showAllPopular = false;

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
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return Scaffold(
      backgroundColor: const Color(0xFF0C0C0E),
      extendBody: true,
      body: FutureBuilder<ArtistDetailData?>(
        future: _detailFuture,
        builder: (context, snapshot) {
          final detail = snapshot.data;
          final name = detail?.name ?? widget.artistName;
          final thumb = detail?.thumbnailUrl ?? widget.initialThumbnailUrl;
          final statsParts = <String>[];
          if (detail?.subscribers != null && detail!.subscribers!.isNotEmpty) {
            final s = detail.subscribers!;
            statsParts.add(s.contains('subscriber') ? s : '$s subscribers');
          }
          if (detail?.views != null && detail!.views!.isNotEmpty) {
            statsParts.add(detail.views!);
          }
          final statsLine = statsParts.join(' · ');

          final allTracks = detail?.topTracks ?? const <Track>[];
          final visibleTracks =
              _showAllPopular ? allTracks : allTracks.take(5).toList();
          final singles = detail?.singles ?? const <AlbumSummary>[];
          final albums = detail?.albums ?? const <AlbumSummary>[];
          final videos = detail?.videos ?? const <Track>[];
          final related = detail?.relatedArtists ?? const <ArtistSearchItem>[];
          final description = detail?.description?.trim();

          return CustomScrollView(
            slivers: [
              // Sticky translucent AppBar + full-bleed hero image
              SliverAppBar(
                expandedHeight: 330,
                pinned: true,
                backgroundColor: const Color(0xCC121216),
                leading: IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, size: 30),
                  onPressed: () => Navigator.pop(context),
                ),
                title: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.pin,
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
                        Container(color: const Color(0xFF18181D)),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.55, 1.0],
                            colors: [
                              Color(0x55000000),
                              Color(0x330C0C0E),
                              Color(0xFF0C0C0E),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Centered Artist Name + Stats + 3-button action row
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                  child: Column(
                    children: [
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      if (statsLine.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          statsLine,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Colors.white.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _OutlinedCircleAction(
                            icon: Icons.sensors_rounded,
                            tooltip: 'Artist Radio',
                            onTap: allTracks.isEmpty
                                ? null
                                : () => ref
                                    .read(playbackProvider.notifier)
                                    .startRadio(allTracks.first),
                          ),
                          const SizedBox(width: 16),
                          GestureDetector(
                            onTap: allTracks.isEmpty
                                ? null
                                : () {
                                    final shuffled = List<Track>.from(allTracks)
                                      ..shuffle();
                                    ref
                                        .read(playbackProvider.notifier)
                                        .playTrack(
                                          shuffled.first,
                                          queue: shuffled,
                                          sourceLabel: name,
                                        );
                                  },
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.shuffle_rounded,
                                color: Colors.black,
                                size: 30,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          _OutlinedCircleAction(
                            icon: isFollowed
                                ? Icons.check_rounded
                                : Icons.person_add_alt_1_rounded,
                            tooltip: isFollowed ? 'Following' : 'Follow',
                            active: isFollowed,
                            onTap: () => ref
                                .read(libraryProvider.notifier)
                                .toggleFollowArtist(
                                  FollowedArtist(
                                    id: widget.artistId,
                                    name: name,
                                    thumbnailUrl: thumb,
                                  ),
                                ),
                          ),
                        ],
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
              // Popular tracks
              if (visibleTracks.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        const Text(
                          'Popular',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (allTracks.length > 5)
                          TextButton(
                            onPressed: () => setState(
                              () => _showAllPopular = !_showAllPopular,
                            ),
                            child: Text(
                              _showAllPopular ? 'Less' : 'More',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: visibleTracks.length,
                  itemBuilder: (context, idx) {
                    final t = visibleTracks[idx];
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 20),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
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
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: Text(
                        t.artistDisplay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.more_vert_rounded),
                        onPressed: () => TrackMenuSheet.show(context, t),
                      ),
                      onTap: () => ref
                          .read(playbackProvider.notifier)
                          .playTrack(t, queue: allTracks, sourceLabel: name),
                    );
                  },
                ),
              ],
              // Singles carousel
              if (singles.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                _releaseCarouselHeader('Singles'),
                _releaseCarousel(context, singles, name),
              ],
              // Albums carousel
              if (albums.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                _releaseCarouselHeader('Albums'),
                _releaseCarousel(context, albums, name),
              ],
              // Videos 16:9 carousel
              if (videos.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                _releaseCarouselHeader('Videos'),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 176,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: videos.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) {
                        final v = videos[idx];
                        return GestureDetector(
                          onTap: () => ref
                              .read(playbackProvider.notifier)
                              .playTrack(
                                v,
                                queue: videos,
                                sourceLabel: '$name Videos',
                              ),
                          child: SizedBox(
                            width: 224,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: v.thumbnailUrl != null
                                        ? CachedNetworkImage(
                                            imageUrl: v.thumbnailUrl!,
                                            fit: BoxFit.cover,
                                            memCacheWidth: 480,
                                          )
                                        : Container(
                                            color: Colors.white
                                                .withValues(alpha: 0.1),
                                            child: const Icon(
                                              Icons.play_circle_outline_rounded,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  v.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  v.artistDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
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
              // Related Artists circular portraits
              if (related.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 26)),
                _releaseCarouselHeader('Related Artists'),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 196,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: related.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, idx) {
                        final r = related[idx];
                        return GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ArtistDetailScreen(
                                artistId: r.id,
                                artistName: r.name,
                                initialThumbnailUrl: r.thumbnailUrl,
                              ),
                            ),
                          ),
                          child: SizedBox(
                            width: 132,
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 62,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.1),
                                  backgroundImage: r.thumbnailUrl != null
                                      ? CachedNetworkImageProvider(
                                          r.thumbnailUrl!,
                                        )
                                      : null,
                                  child: r.thumbnailUrl == null
                                      ? const Icon(Icons.person_rounded, size: 36)
                                      : null,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  r.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (r.subscribers != null)
                                  Text(
                                    r.subscribers!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
              // Description card
              if (description != null && description.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SizedBox(height: 22)),
                _releaseCarouselHeader('Description'),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4A0D10), Color(0xFF28090B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Text(
                        description,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.48,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Row(
          children: [
            GlassSurface(
              borderRadius: ExpressiveRadii.pill,
              blurSigma: 16 * blurIntensity,
              opacity: 0.62,
              padding: const EdgeInsets.all(12),
              onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Icon(Icons.home_rounded, size: 22),
            ),
            const SizedBox(width: 8),
            const Expanded(child: MiniPlayer()),
            const SizedBox(width: 8),
            GlassSurface(
              borderRadius: ExpressiveRadii.pill,
              blurSigma: 16 * blurIntensity,
              opacity: 0.62,
              padding: const EdgeInsets.all(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const Scaffold(
                    backgroundColor: Color(0xFF0C0C0E),
                    body: SearchScreen(),
                  ),
                ),
              ),
              child: const Icon(Icons.search_rounded, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  SliverPadding _releaseCarouselHeader(String title) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      sliver: SliverToBoxAdapter(
        child: Row(
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            Text(
              'More',
              style: TextStyle(
                fontSize: 13.5,
                color: Colors.white.withValues(alpha: 0.6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _releaseCarousel(
    BuildContext context,
    List<AlbumSummary> items,
    String artistName,
  ) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 206,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, idx) {
            final a = items[idx];
            return GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AlbumDetailScreen(
                    albumId: a.id,
                    albumTitle: a.title,
                    initialArtist: artistName,
                    initialThumbnailUrl: a.thumbnailUrl,
                  ),
                ),
              ),
              child: SizedBox(
                width: 152,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: a.thumbnailUrl != null
                            ? CachedNetworkImage(
                                imageUrl: a.thumbnailUrl!,
                                fit: BoxFit.cover,
                                memCacheWidth: 360,
                              )
                            : Container(
                                color: Colors.white.withValues(alpha: 0.1),
                                child: const Icon(Icons.album_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      a.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    if (a.year != null)
                      Text(
                        a.year!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OutlinedCircleAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback? onTap;

  const _OutlinedCircleAction({
    required this.icon,
    required this.tooltip,
    this.active = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.transparent,
            border: Border.all(
              color: Colors.white.withValues(alpha: active ? 0.9 : 0.6),
              width: 1.4,
            ),
          ),
          child: Icon(icon, size: 22, color: Colors.white),
        ),
      ),
    );
  }
}
