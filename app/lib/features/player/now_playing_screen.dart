import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/artwork_palette.dart';
import '../../core/theme/expressive_theme.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';
import '../artist/artist_detail_screen.dart';
import 'audio_quality_sheet.dart';
import 'lyrics_sheet.dart';
import 'queue_sheet.dart';
import 'track_menu_sheet.dart';

/// Full-screen Now Playing player matching Screenshot 7:
/// - Full-bleed artwork blending smoothly into tinted blurred lower canvas
/// - "Playing from ..." top header with drag handle
/// - Title/artist + 3 circular frosted icons (Audio Quality/Spatial, Like, ••• Menu)
/// - Inline "Lyrics ›" row
/// - Thin seek bar + elapsed | "~+ Lifelike Audio · 142 kbps • Dolby Atmos" | remaining
/// - Bold centered transport controls (prev / play-pause / next)
/// - Volume slider
/// - Bottom frosted pill bar (Lyrics | Device/Spatial toggle | Queue)
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: ExpressiveMotion.medium,
        reverseTransitionDuration: ExpressiveMotion.quick,
        pageBuilder: (context, animation, secondaryAnimation) =>
            FadeTransition(
          opacity: animation,
          child: const NowPlayingScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final sourceLabel =
        ref.watch(playbackProvider.select((s) => s.sourceLabel));
    final isPlaying = ref.watch(playbackProvider.select((s) => s.isPlaying));
    final isLoading = ref.watch(playbackProvider.select((s) => s.isLoading));
    final volume = ref.watch(playbackProvider.select((s) => s.volume));
    final spatialActive =
        ref.watch(playbackProvider.select((s) => s.spatialActive));
    final activeBitrate =
        ref.watch(playbackProvider.select((s) => s.activeBitrateKbps));
    final activeCodec =
        ref.watch(playbackProvider.select((s) => s.activeCodecLabel));
    final settings = ref.watch(settingsProvider);
    final artworkColors = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c, orElse: () => ArtworkColors.fallback);

    if (track == null) {
      return const Scaffold(body: Center(child: Text('Nothing playing')));
    }

    final isLiked = ref.watch(
      libraryProvider.select((s) => s.isLiked(track.videoId)),
    );
    final spatialOption = SpatialAudioOption.byId(settings.spatialMode);

    return Scaffold(
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 400) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Base blurred artwork tint (downscaled 240px texture for silky 120Hz!)
            if (track.thumbnailUrl != null)
              CachedNetworkImage(
                imageUrl: track.thumbnailUrl!,
                fit: BoxFit.cover,
                memCacheWidth: 240,
              )
            else
              ColoredBox(color: artworkColors.primary),
            BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: (22 * settings.blurIntensity).clamp(6.0, 28.0),
                sigmaY: (22 * settings.blurIntensity).clamp(6.0, 28.0),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      artworkColors.primary.withValues(alpha: 0.25),
                      artworkColors.secondary.withValues(alpha: 0.65),
                      const Color(0xFF0A0A10).withValues(alpha: 0.88),
                    ],
                  ),
                ),
              ),
            ),
            // Full-bleed upper artwork fading smoothly into lower controls
            if (track.thumbnailUrl != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: MediaQuery.of(context).size.height * 0.60,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.72, 1.0],
                    colors: [Colors.white, Colors.white, Colors.transparent],
                  ).createShader(rect),
                  child: Hero(
                    tag: 'artwork_${track.videoId}',
                    child: CachedNetworkImage(
                      imageUrl: track.thumbnailUrl!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            // Soft top scrim for status bar & header readability
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 110,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.48),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Playing from "$sourceLabel"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    const Spacer(),
                    // Title + artist + 3 circular frosted icons
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              GestureDetector(
                                onTap: () async {
                                  final nav = Navigator.of(context);
                                  final api = ref.read(apiClientProvider);
                                  final artistName = track.primaryArtistName;
                                  String? artistId = track.artists.isNotEmpty
                                      ? track.artists.first.id
                                      : null;
                                  String? thumb = track.thumbnailUrl;
                                  if (artistId == null || artistId.isEmpty) {
                                    final found = await api.searchArtists(
                                      artistName,
                                      limit: 1,
                                    );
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
                                child: Text(
                                  track.artistDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CircleIconButton(
                          icon: Icons.graphic_eq_rounded,
                          onTap: () => AudioQualitySheet.show(context),
                        ),
                        const SizedBox(width: 6),
                        _CircleIconButton(
                          icon: isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isLiked
                              ? const Color(0xFFFF4F79)
                              : Colors.white,
                          onTap: () => ref
                              .read(libraryProvider.notifier)
                              .toggleLike(track),
                        ),
                        const SizedBox(width: 6),
                        _CircleIconButton(
                          icon: Icons.more_horiz_rounded,
                          onTap: () => TrackMenuSheet.show(context, track),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Inline Lyrics quick-open row
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => LyricsSheet.show(context, track.videoId),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.music_note_rounded, size: 17),
                              const SizedBox(width: 6),
                              const Text(
                                'Lyrics',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Leaf-isolated Seek Bar & real stream metadata
                    _SeekBarSection(
                      bitrateKbps: activeBitrate ?? settings.displayBitrateKbps,
                      codecLabel: activeCodec,
                      spatialLabel: spatialOption.shortTag,
                      showBadge: settings.audioQuality == 'adaptive' ||
                          settings.lifelikeFirstSeconds,
                    ),
                    const SizedBox(height: 22),
                    // Bold centered transport controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          iconSize: 46,
                          onPressed: () => ref
                              .read(playbackProvider.notifier)
                              .skipPrevious(),
                          icon: const Icon(Icons.fast_rewind_rounded),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(36),
                            onTap: () => ref
                                .read(playbackProvider.notifier)
                                .togglePlayPause(),
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: Center(
                                child: isLoading && !isPlaying
                                    ? const SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 3,
                                        ),
                                      )
                                    : Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 58,
                                        color: Colors.white,
                                      ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          iconSize: 46,
                          onPressed: () =>
                              ref.read(playbackProvider.notifier).skipNext(),
                          icon: const Icon(Icons.fast_forward_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    // Volume slider
                    Row(
                      children: [
                        Icon(
                          Icons.volume_off_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 0,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12,
                              ),
                              activeTrackColor:
                                  Colors.white.withValues(alpha: 0.85),
                              inactiveTrackColor:
                                  Colors.white.withValues(alpha: 0.2),
                            ),
                            child: Slider(
                              value: volume,
                              onChanged: (v) => ref
                                  .read(playbackProvider.notifier)
                                  .setVolume(v),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.volume_up_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Bottom bar: Lyrics | Device/Spatial segmented toggle | Queue
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () =>
                              LyricsSheet.show(context, track.videoId),
                          icon: const Icon(Icons.format_quote_rounded, size: 26),
                        ),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius:
                                BorderRadius.circular(ExpressiveRadii.pill),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _SegmentIcon(
                                icon: Icons.smartphone_rounded,
                                selected: !spatialActive,
                                onTap: () async {
                                  ref
                                      .read(playbackProvider.notifier)
                                      .setSpatialActive(false);
                                  await ref
                                      .read(playbackProvider.notifier)
                                      .applyEqualizerNow();
                                },
                              ),
                              _SegmentIcon(
                                icon: Icons.waves_rounded,
                                selected: spatialActive,
                                onTap: () async {
                                  ref
                                      .read(playbackProvider.notifier)
                                      .setSpatialActive(true);
                                  await ref
                                      .read(playbackProvider.notifier)
                                      .applyEqualizerNow();
                                  if (context.mounted) {
                                    AudioQualitySheet.show(context);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => QueueSheet.show(context),
                          icon: const Icon(Icons.queue_music_rounded, size: 26),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeekBarSection extends ConsumerWidget {
  final int bitrateKbps;
  final String? codecLabel;
  final String spatialLabel;
  final bool showBadge;

  const _SeekBarSection({
    required this.bitrateKbps,
    this.codecLabel,
    required this.spatialLabel,
    required this.showBadge,
  });

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(playbackProvider.select((s) => s.position));
    final duration = ref.watch(playbackProvider.select((s) => s.duration));
    final totalMs = duration.inMilliseconds.clamp(1, 1 << 30);
    final posMs = position.inMilliseconds.clamp(0, totalMs);
    final remaining = Duration(milliseconds: (totalMs - posMs).clamp(0, totalMs));

    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: Colors.white.withValues(alpha: 0.92),
            inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
          ),
          child: Slider(
            value: posMs.toDouble(),
            min: 0,
            max: totalMs.toDouble(),
            onChanged: (v) => ref
                .read(playbackProvider.notifier)
                .seek(Duration(milliseconds: v.round())),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Text(
                _fmt(position),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.68),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => AudioQualitySheet.show(context),
                  child: Text(
                    codecLabel == 'Offline'
                        ? '⬇ Offline • $spatialLabel'
                        : showBadge
                            ? '✦ Lifelike · $bitrateKbps kbps${codecLabel != null ? ' $codecLabel' : ''} • $spatialLabel'
                            : '$bitrateKbps kbps${codecLabel != null ? ' $codecLabel' : ''} • $spatialLabel',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ),
              Text(
                '-${_fmt(remaining)}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.68),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.icon,
    this.color = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }
}

class _SegmentIcon extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentIcon({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: ExpressiveMotion.quick,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(ExpressiveRadii.pill),
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
