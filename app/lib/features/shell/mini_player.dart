import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';
import '../player/now_playing_screen.dart';

/// Frosted pill MiniPlayer matching Screenshots 2, 3, 5, 6.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final isLoading = ref.watch(playbackProvider.select((s) => s.isLoading));
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    if (track == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () => NowPlayingScreen.open(context),
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -250) {
          ref.read(playbackProvider.notifier).skipNext();
        } else if (v > 250) {
          ref.read(playbackProvider.notifier).skipPrevious();
        }
      },
      child: GlassSurface(
        borderRadius: ExpressiveRadii.pill,
        blurSigma: 16 * blurIntensity,
        opacity: 0.66,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Hero(
                  tag: 'artwork_${track.videoId}',
                  child: ClipOval(
                    child: track.thumbnailUrl != null
                        ? CachedNetworkImage(
                            imageUrl: track.thumbnailUrl!,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            memCacheWidth: 132,
                          )
                        : Container(
                            width: 44,
                            height: 44,
                            color: Colors.white.withValues(alpha: 0.14),
                            child: const Icon(Icons.music_note_rounded),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        track.artistDisplay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      ref.read(playbackProvider.notifier).togglePlayPause(),
                  icon: isLoading && !isPlaying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 30,
                        ),
                ),
                IconButton(
                  onPressed: () =>
                      ref.read(playbackProvider.notifier).skipNext(),
                  icon: const Icon(Icons.fast_forward_rounded, size: 28),
                ),
              ],
            ),
            const _MiniProgressBar(),
          ],
        ),
      ),
    );
  }
}

class _MiniProgressBar extends ConsumerWidget {
  const _MiniProgressBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(playbackProvider.select((s) => s.progress));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: progress,
          minHeight: 2.2,
          backgroundColor: Colors.white.withValues(alpha: 0.14),
          valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      ),
    );
  }
}
