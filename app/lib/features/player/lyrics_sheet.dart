import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';

/// Upgraded Lyrics sheet:
/// - Tap any synced lyric line to seek straight to that timestamp
/// - Instant Translation toggle (calls backend /api/lyrics/translate)
/// - Romanization subtitle toggle for non-Latin scripts
class LyricsSheet extends ConsumerStatefulWidget {
  final String videoId;

  const LyricsSheet({super.key, required this.videoId});

  static Future<void> show(BuildContext context, String videoId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.84,
        child: LyricsSheet(videoId: videoId),
      ),
    );
  }

  @override
  ConsumerState<LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends ConsumerState<LyricsSheet> {
  bool _showTranslation = false;
  bool _showRomanized = false;
  bool _translating = false;
  List<String> _translatedLines = const [];
  List<String> _romanizedLines = const [];

  Future<void> _toggleTranslate(List<String> lines) async {
    if (_showTranslation) {
      setState(() => _showTranslation = false);
      return;
    }
    if (_translatedLines.isNotEmpty) {
      setState(() => _showTranslation = true);
      return;
    }
    setState(() => _translating = true);
    final res = await ref
        .read(apiClientProvider)
        .translateLyrics(lines: lines, targetLang: 'en');
    if (!mounted) return;
    setState(() {
      _translatedLines = res.translated;
      _romanizedLines = res.romanized;
      _showTranslation = true;
      _translating = false;
    });
  }

  Future<void> _toggleRomanize(List<String> lines) async {
    if (_showRomanized) {
      setState(() => _showRomanized = false);
      return;
    }
    if (_romanizedLines.isEmpty && !_translating) {
      setState(() => _translating = true);
      final res = await ref
          .read(apiClientProvider)
          .translateLyrics(lines: lines, targetLang: 'en');
      if (!mounted) return;
      setState(() {
        _translatedLines = res.translated;
        _romanizedLines = res.romanized;
        _translating = false;
        _showRomanized = true;
      });
      return;
    }
    setState(() => _showRomanized = true);
  }

  @override
  Widget build(BuildContext context) {
    final lyricsAsync = ref.watch(lyricsProvider(widget.videoId));
    final lyricsMode =
        ref.watch(settingsProvider.select((s) => s.lyricsProvider));
    final positionMs = ref.watch(
      playbackProvider.select((s) => s.position.inMilliseconds),
    );
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 32 * blurIntensity,
      opacity: 0.72,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
          Row(
            children: [
              Text('Lyrics', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(width: 8),
              lyricsAsync.maybeWhen(
                data: (d) => d.isSynced
                    ? Text(
                        'Tap line to seek',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      )
                    : const SizedBox.shrink(),
                orElse: () => const SizedBox.shrink(),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          lyricsAsync.maybeWhen(
            data: (d) => d.hasLyrics && d.lines.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        ExpressivePillChip(
                          label: _translating ? 'Translating…' : 'Translate',
                          icon: Icons.translate_rounded,
                          selected: _showTranslation,
                          onTap: () => _toggleTranslate(
                            d.lines.map((l) => l.text).toList(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ExpressivePillChip(
                          label: 'Romanize',
                          icon: Icons.abc_rounded,
                          selected: _showRomanized,
                          onTap: () => _toggleRomanize(
                            d.lines.map((l) => l.text).toList(),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
          Expanded(
            child: lyricsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) =>
                  const Center(child: Text('Could not load lyrics.')),
              data: (data) {
                if (!data.hasLyrics || data.lines.isEmpty) {
                  return Center(
                    child: Text(
                      'No lyrics available for this track.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ),
                  );
                }

                final isSyncedActive =
                    data.isSynced && lyricsMode != 'plain';
                int activeIndex = -1;
                if (isSyncedActive) {
                  for (var i = 0; i < data.lines.length; i++) {
                    final t = data.lines[i].timeMs;
                    if (t != null && t <= positionMs) {
                      activeIndex = i;
                    }
                  }
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  itemCount: data.lines.length,
                  itemBuilder: (context, idx) {
                    final line = data.lines[idx];
                    final isActive = isSyncedActive && idx == activeIndex;
                    final translation =
                        _showTranslation && idx < _translatedLines.length
                            ? _translatedLines[idx]
                            : null;
                    final roman = _showRomanized && idx < _romanizedLines.length
                        ? _romanizedLines[idx]
                        : null;

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: isSyncedActive && line.timeMs != null
                          ? () => ref
                              .read(playbackProvider.notifier)
                              .seek(Duration(milliseconds: line.timeMs!))
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 9,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedDefaultTextStyle(
                              duration: ExpressiveMotion.quick,
                              style: TextStyle(
                                fontSize: isActive ? 24 : 19,
                                fontWeight: isActive
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isActive
                                    ? Colors.white
                                    : Colors.white.withValues(
                                        alpha: isSyncedActive ? 0.42 : 0.88,
                                      ),
                                height: 1.32,
                              ),
                              child: Text(line.text),
                            ),
                            if (roman != null &&
                                roman.trim().isNotEmpty &&
                                roman != line.text) ...[
                              const SizedBox(height: 3),
                              Text(
                                roman,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.white.withValues(
                                    alpha: isActive ? 0.82 : 0.45,
                                  ),
                                ),
                              ),
                            ],
                            if (translation != null &&
                                translation.trim().isNotEmpty &&
                                translation != line.text) ...[
                              const SizedBox(height: 3),
                              Text(
                                translation,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF64D2FF).withValues(
                                    alpha: isActive ? 0.95 : 0.58,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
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
