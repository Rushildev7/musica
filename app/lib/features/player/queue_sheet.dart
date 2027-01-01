import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';

class QueueSheet extends ConsumerWidget {
  const QueueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.72,
        child: QueueSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(playbackProvider);
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));
    final scheme = Theme.of(context).colorScheme;

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 32 * blurIntensity,
      opacity: 0.68,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Text('Up Next', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(width: 8),
                Text(
                  '${playback.queue.length}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: playback.queue.isEmpty
                ? const Center(child: Text('Queue is empty'))
                : ReorderableListView.builder(
                    itemCount: playback.queue.length,
                    onReorder: (oldIndex, newIndex) => ref
                        .read(playbackProvider.notifier)
                        .reorderQueue(oldIndex, newIndex),
                    itemBuilder: (context, idx) {
                      final track = playback.queue[idx];
                      final isCurrent = idx == playback.currentIndex;
                      return ListTile(
                        key: ValueKey('${track.videoId}_$idx'),
                        selected: isCurrent,
                        selectedTileColor:
                            scheme.primaryContainer.withValues(alpha: 0.25),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(ExpressiveRadii.md),
                        ),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: track.thumbnailUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: track.thumbnailUrl!,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  width: 44,
                                  height: 44,
                                  color: scheme.surfaceContainerHigh,
                                  child: const Icon(Icons.music_note_rounded),
                                ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight:
                                isCurrent ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          track.artistDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.drag_handle_rounded),
                        onTap: () {
                          ref.read(playbackProvider.notifier).playTrack(
                                track,
                                queue: playback.queue,
                                fetchRelated: false,
                              );
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
