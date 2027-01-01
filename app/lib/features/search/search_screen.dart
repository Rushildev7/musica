import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../player/track_menu_sheet.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _filter = 'songs';
  bool _loading = false;
  String? _error;
  List<Track> _results = const [];

  static const _filters = [
    ('songs', 'Songs'),
    ('videos', 'Videos'),
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _results = const [];
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 380), _runSearch);
  }

  Future<void> _runSearch() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = ref.read(apiClientProvider);
      final items = await api.search(q, filter: _filter, limit: 25);
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Search failed. Check companion backend connection.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
            child: Row(
              children: [
                if (Navigator.canPop(context))
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.pop(context),
                  )
                else
                  const SizedBox(width: 8),
                Text(
                  'Search',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GlassSurface(
              borderRadius: ExpressiveRadii.pill,
              blurSigma: 26 * blurIntensity,
              opacity: 0.48,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: _controller,
                onChanged: _onQueryChanged,
                onSubmitted: (_) => _runSearch(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Songs, artists, albums on YT Music…',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
                  border: InputBorder.none,
                  icon: const Icon(Icons.search_rounded),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            _onQueryChanged('');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (key, label) = _filters[idx];
                return ExpressivePillChip(
                  label: label,
                  selected: _filter == key,
                  onTap: () {
                    setState(() => _filter = key);
                    if (_controller.text.trim().isNotEmpty) _runSearch();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : _results.isEmpty
                        ? Center(
                            child: Text(
                              'Find any song on YouTube Music',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 180),
                            itemCount: _results.length,
                            itemBuilder: (context, idx) => _SearchTrackTile(
                              track: _results[idx],
                              queue: _results,
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _SearchTrackTile extends ConsumerWidget {
  final Track track;
  final List<Track> queue;

  const _SearchTrackTile({required this.track, required this.queue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLiked = ref.watch(
      libraryProvider.select((s) => s.isLiked(track.videoId)),
    );
    final scheme = Theme.of(context).colorScheme;

    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ExpressiveRadii.md),
      ),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: track.thumbnailUrl != null
            ? CachedNetworkImage(
                imageUrl: track.thumbnailUrl!,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
              )
            : Container(
                width: 52,
                height: 52,
                color: scheme.surfaceContainerHigh,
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
        '${track.artistDisplay} • ${track.formattedDuration}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isLiked ? scheme.primary : null,
            ),
            onPressed: () =>
                ref.read(libraryProvider.notifier).toggleLike(track),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () => TrackMenuSheet.show(context, track),
          ),
        ],
      ),
      onTap: () => ref
          .read(playbackProvider.notifier)
          .playTrack(track, queue: queue),
    );
  }
}
