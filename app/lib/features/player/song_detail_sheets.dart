import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';

class AddToPlaylistSheet extends ConsumerWidget {
  final Track track;
  const AddToPlaylistSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, Track track) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => AddToPlaylistSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(libraryProvider.select((s) => s.playlists));
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 28 * blurIntensity,
      opacity: 0.72,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add to playlist', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (playlists.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Create a playlist in Library to save songs here.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
              ),
            )
          else
            ...playlists.map(
              (p) => ListTile(
                leading: const Icon(Icons.library_music_rounded),
                title: Text(p.name),
                subtitle: Text('${p.tracks.length} tracks'),
                onTap: () {
                  ref
                      .read(libraryProvider.notifier)
                      .addTrackToPlaylist(p.id, track);
                  Navigator.pop(context);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class SongCreditsSheet extends StatelessWidget {
  final Track track;
  const SongCreditsSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, Track track) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SongCreditsSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Song credits', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          _CreditRow('Title', track.title),
          _CreditRow('Performed by', track.artistDisplay),
          if (track.album?.name != null) _CreditRow('Album', track.album!.name),
          _CreditRow('Duration', track.formattedDuration),
          _CreditRow('Source', 'YouTube Music · ${track.videoId}'),
        ],
      ),
    );
  }
}

class _CreditRow extends StatelessWidget {
  final String label;
  final String value;
  const _CreditRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class SleepTimerSheet extends ConsumerWidget {
  const SleepTimerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = [
      ('Off', null, false),
      ('End of current song', null, true),
      ('15 minutes', const Duration(minutes: 15), false),
      ('30 minutes', const Duration(minutes: 30), false),
      ('45 minutes', const Duration(minutes: 45), false),
      ('1 hour', const Duration(hours: 1), false),
    ];

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sleep Timer', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...options.map(
            (opt) => ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(opt.$1),
              onTap: () {
                ref
                    .read(playbackProvider.notifier)
                    .setSleepTimer(opt.$2, afterTrack: opt.$3);
                Navigator.pop(context);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class SpeedPitchSheet extends ConsumerWidget {
  const SpeedPitchSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const SpeedPitchSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speed = ref.watch(playbackProvider.select((s) => s.speed));
    final pitch = ref.watch(playbackProvider.select((s) => s.pitch));

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Playback speed & pitch',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  ref.read(playbackProvider.notifier).setSpeed(1.0);
                  ref.read(playbackProvider.notifier).setPitch(1.0);
                },
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Speed', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${speed.toStringAsFixed(2)}×'),
            ],
          ),
          Slider(
            value: speed,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: (v) => ref.read(playbackProvider.notifier).setSpeed(v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Pitch', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${pitch.toStringAsFixed(2)}×'),
            ],
          ),
          Slider(
            value: pitch,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: (v) => ref.read(playbackProvider.notifier).setPitch(v),
          ),
        ],
      ),
    );
  }
}

class LyricsProviderSheet extends ConsumerWidget {
  const LyricsProviderSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const LyricsProviderSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(settingsProvider.select((s) => s.lyricsProvider));
    final providers = const [
      ('ytmusic', 'YouTube Music (Auto)', 'Synced when available'),
      ('synced', 'Synced First', 'Prioritize timestamped lines'),
      ('plain', 'Plain Text', 'Classic clean reading mode'),
    ];

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Main lyrics provider',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ...providers.map(
            (p) => ListTile(
              title: Text(p.$2),
              subtitle: Text(p.$3),
              trailing: current == p.$1
                  ? const Icon(Icons.check_rounded, color: Color(0xFF64D2FF))
                  : null,
              onTap: () {
                ref.read(settingsProvider.notifier).setLyricsProvider(p.$1);
                Navigator.pop(context);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class AlbumInfoSheet extends ConsumerWidget {
  final Track track;
  const AlbumInfoSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, Track track) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => AlbumInfoSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumId = track.album?.id ?? 'album_${track.videoId}';
    final albumTitle = track.album?.name ?? track.title;
    final isLiked = ref.watch(libraryProvider.select((s) => s.isAlbumLiked(albumId)));

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.album_rounded, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      albumTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(track.artistDisplay),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => ref.read(libraryProvider.notifier).toggleLikeAlbum(
                      SavedAlbum(
                        id: albumId,
                        title: albumTitle,
                        artist: track.artistDisplay,
                        thumbnailUrl: track.thumbnailUrl,
                        tracks: [track],
                      ),
                    ),
                icon: Icon(
                  isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isLiked ? const Color(0xFFFF4F79) : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ArtistInfoSheet extends ConsumerWidget {
  final Track track;
  const ArtistInfoSheet({super.key, required this.track});

  static Future<void> show(BuildContext context, Track track) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ArtistInfoSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artistName = track.primaryArtistName;
    final artistId = track.artists.isNotEmpty
        ? (track.artists.first.id ?? artistName)
        : artistName;
    final isFollowed = ref.watch(
      libraryProvider.select((s) => s.isArtistFollowed(artistId)),
    );

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      opacity: 0.74,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundImage: track.thumbnailUrl != null
                ? NetworkImage(track.thumbnailUrl!)
                : null,
            child: track.thumbnailUrl == null
                ? const Icon(Icons.person_rounded)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(artistName, style: Theme.of(context).textTheme.titleLarge),
                const Text('YouTube Music Artist'),
              ],
            ),
          ),
          FilledButton.tonal(
            onPressed: () =>
                ref.read(libraryProvider.notifier).toggleFollowArtist(
                      FollowedArtist(
                        id: artistId,
                        name: artistName,
                        thumbnailUrl: track.thumbnailUrl,
                      ),
                    ),
            child: Text(isFollowed ? 'Following' : 'Follow'),
          ),
        ],
      ),
    );
  }
}
