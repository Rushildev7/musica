import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../album/album_detail_screen.dart';
import '../artist/artist_detail_screen.dart';
import 'audio_quality_sheet.dart';
import 'song_detail_sheets.dart';

/// Frosted floating Track Context Menu matching Screenshot 4.
class TrackMenuSheet extends ConsumerWidget {
  final Track track;

  const TrackMenuSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, Track track) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.90,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: TrackMenuSheet(track: track),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final playback = ref.watch(playbackProvider);
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    final isLiked = lib.isLiked(track.videoId);
    final isDisliked = lib.isDisliked(track.videoId);
    final isDownloaded = lib.isDownloaded(track.videoId);

    final sleepLabel = playback.sleepAfterTrack
        ? 'After track'
        : playback.sleepTimerEnd != null
            ? '${playback.sleepTimerEnd!.difference(DateTime.now()).inMinutes.clamp(1, 120)}m'
            : null;

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 34 * blurIntensity,
      opacity: 0.72,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: ListView(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artistDisplay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Quick actions row: Like / Dislike / Share
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _QuickAction(
                  icon: isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: isLiked ? const Color(0xFFFF4F79) : Colors.white,
                  label: 'Like',
                  onTap: () =>
                      ref.read(libraryProvider.notifier).toggleLike(track),
                ),
                _QuickAction(
                  icon: isDisliked
                      ? Icons.thumb_down_rounded
                      : Icons.thumb_down_outlined,
                  iconColor: isDisliked ? const Color(0xFFFFB74D) : Colors.white,
                  label: 'Dislike',
                  onTap: () =>
                      ref.read(libraryProvider.notifier).toggleDislike(track),
                ),
                _QuickAction(
                  icon: Icons.share_rounded,
                  label: 'Share',
                  onTap: () {
                    Clipboard.setData(
                      ClipboardData(
                        text:
                            'https://music.youtube.com/watch?v=${track.videoId}',
                      ),
                    );
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Song link copied')),
                    );
                  },
                ),
              ],
            ),
          ),
          const _MenuDivider(),
          _MenuRow(
            icon: Icons.auto_awesome_rounded,
            title: 'Upgrade quality',
            onTap: () {
              Navigator.pop(context);
              AudioQualitySheet.show(context);
            },
          ),
          _MenuRow(
            icon: Icons.playlist_add_rounded,
            title: 'Add to a playlist',
            onTap: () {
              Navigator.pop(context);
              AddToPlaylistSheet.show(context, track);
            },
          ),
          const _MenuDivider(),
          _MenuRow(
            icon: Icons.sensors_rounded,
            title: 'Start radio',
            onTap: () {
              Navigator.pop(context);
              ref.read(playbackProvider.notifier).startRadio(track);
            },
          ),
          _MenuRow(
            icon: Icons.playlist_play_rounded,
            title: 'Play next',
            onTap: () {
              ref.read(playbackProvider.notifier).playNext(track);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Playing "${track.title}" next')),
              );
            },
          ),
          _MenuRow(
            icon: Icons.queue_music_rounded,
            title: 'Add to queue',
            onTap: () {
              ref.read(playbackProvider.notifier).addToQueue(track);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Added "${track.title}" to queue')),
              );
            },
          ),
          _MenuRow(
            icon: isDownloaded
                ? Icons.download_done_rounded
                : Icons.download_for_offline_outlined,
            title: isDownloaded ? 'Downloaded (Offline)' : 'Download for offline',
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              final fallback = ref
                  .read(apiClientProvider)
                  .audioProxyUrl(track.videoId);
              Navigator.pop(context);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    isDownloaded
                        ? 'Removing offline file…'
                        : 'Downloading "${track.title}"…',
                  ),
                ),
              );
              final saved = await ref
                  .read(libraryProvider.notifier)
                  .toggleDownload(track, fallbackUrl: fallback);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    isDownloaded
                        ? 'Removed offline file'
                        : saved
                            ? 'Saved "${track.title}" for offline playback'
                            : 'Download failed — check connection',
                  ),
                ),
              );
            },
          ),
          const _MenuDivider(),
          _MenuRow(
            icon: Icons.album_outlined,
            title: 'Go to album',
            subtitle: track.album?.name,
            onTap: () {
              final albumId = track.album?.id;
              final albumTitle = track.album?.name ?? track.title;
              Navigator.pop(context);
              if (albumId != null && albumId.isNotEmpty) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AlbumDetailScreen(
                      albumId: albumId,
                      albumTitle: albumTitle,
                      initialArtist: track.artistDisplay,
                      initialThumbnailUrl: track.thumbnailUrl,
                    ),
                  ),
                );
              } else {
                AlbumInfoSheet.show(context, track);
              }
            },
          ),
          _MenuRow(
            icon: Icons.groups_outlined,
            title: 'Go to artist',
            subtitle: track.artistDisplay,
            onTap: () async {
              final nav = Navigator.of(context);
              final api = ref.read(apiClientProvider);
              final artistRef = track.artists.isNotEmpty ? track.artists.first : null;
              final artistName = track.primaryArtistName;
              nav.pop();

              String? artistId = artistRef?.id;
              String? thumb = track.thumbnailUrl;
              if (artistId == null || artistId.isEmpty) {
                final found = await api.searchArtists(artistName, limit: 1);
                if (found.isNotEmpty) {
                  artistId = found.first.id;
                  thumb = found.first.thumbnailUrl ?? thumb;
                }
              }
              if (artistId != null && artistId.isNotEmpty) {
                nav.push(
                  MaterialPageRoute(
                    builder: (_) => ArtistDetailScreen(
                      artistId: artistId!,
                      artistName: artistName,
                      initialThumbnailUrl: thumb,
                    ),
                  ),
                );
              }
            },
          ),
          _MenuRow(
            icon: Icons.info_outline_rounded,
            title: 'Song credits',
            onTap: () {
              Navigator.pop(context);
              SongCreditsSheet.show(context, track);
            },
          ),
          const _MenuDivider(),
          _MenuRow(
            icon: Icons.timer_outlined,
            title: 'Sleep Timer',
            trailingText: sleepLabel,
            onTap: () {
              Navigator.pop(context);
              SleepTimerSheet.show(context);
            },
          ),
          _MenuRow(
            icon: Icons.speed_rounded,
            title: 'Playback speed & pitch',
            onTap: () {
              Navigator.pop(context);
              SpeedPitchSheet.show(context);
            },
          ),
          _MenuRow(
            icon: Icons.lyrics_outlined,
            title: 'Main lyrics provider',
            onTap: () {
              Navigator.pop(context);
              LyricsProviderSheet.show(context);
            },
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    this.iconColor = Colors.white,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(icon, size: 22, color: Colors.white.withValues(alpha: 0.9)),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
      ),
      subtitle: subtitle != null && subtitle!.isNotEmpty
          ? Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.58),
              ),
            )
          : null,
      trailing: trailingText != null
          ? Text(
              trailingText!,
              style: TextStyle(
                fontSize: 13.5,
                color: Colors.white.withValues(alpha: 0.65),
              ),
            )
          : null,
      onTap: onTap,
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        child: Divider(
          height: 1,
          color: Colors.white.withValues(alpha: 0.09),
        ),
      );
}
