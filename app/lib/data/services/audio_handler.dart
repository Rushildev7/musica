import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../models/track.dart';

/// Background audio handler backed by `just_audio` for both Android & iOS.
/// On Android, attaches an `AndroidEqualizer` for real 5-band hardware DSP EQ.
class MusicaAudioHandler extends BaseAudioHandler with SeekHandler {
  late final AndroidEqualizer? androidEqualizer;
  late final AudioPlayer player;
  Future<void> Function()? onSkipToNext;
  Future<void> Function()? onSkipToPrevious;

  MusicaAudioHandler() {
    const loadConfig = AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 20),
        maxBufferDuration: Duration(seconds: 60),
        bufferForPlaybackDuration: Duration(milliseconds: 2000),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 4),
      ),
      darwinLoadControl: DarwinLoadControl(
        preferredForwardBufferDuration: Duration(seconds: 30),
      ),
    );
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      androidEqualizer = AndroidEqualizer();
      player = AudioPlayer(
        audioLoadConfiguration: loadConfig,
        audioPipeline: AudioPipeline(
          androidAudioEffects: [androidEqualizer!],
        ),
      );
    } else {
      androidEqualizer = null;
      player = AudioPlayer(audioLoadConfiguration: loadConfig);
    }
    _initSession();
    _pipePlaybackEvents();
  }

  Future<void> _initSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  void _pipePlaybackEvents() {
    player.playbackEventStream.listen(
      (event) {
        final playing = player.playing;
        playbackState.add(
          playbackState.value.copyWith(
            controls: [
              MediaControl.skipToPrevious,
              if (playing) MediaControl.pause else MediaControl.play,
              MediaControl.skipToNext,
            ],
            systemActions: const {
              MediaAction.seek,
              MediaAction.seekForward,
              MediaAction.seekBackward,
            },
            androidCompactActionIndices: const [0, 1, 2],
            processingState: const {
              ProcessingState.idle: AudioProcessingState.idle,
              ProcessingState.loading: AudioProcessingState.loading,
              ProcessingState.buffering: AudioProcessingState.buffering,
              ProcessingState.ready: AudioProcessingState.ready,
              ProcessingState.completed: AudioProcessingState.completed,
            }[player.processingState]!,
            playing: playing,
            updatePosition: player.position,
            bufferedPosition: player.bufferedPosition,
            speed: player.speed,
          ),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        // Errors are handled and recovered in PlaybackController.
      },
    );
  }

  Future<void> applyEqualizer({
    required bool enabled,
    required List<double> gainsDb,
  }) async {
    final eq = androidEqualizer;
    if (eq == null) return;
    try {
      await eq.setEnabled(enabled).timeout(const Duration(seconds: 2));
      final params = await eq.parameters.timeout(const Duration(seconds: 2));
      final bands = params.bands;
      for (var i = 0; i < bands.length && i < gainsDb.length; i++) {
        final clamped = gainsDb[i].clamp(params.minDecibels, params.maxDecibels);
        await bands[i].setGain(clamped);
      }
    } catch (_) {
      // Safe no-op if device audio session isn't ready yet
    }
  }

  Future<void> playUrl({
    required Track track,
    required String url,
    bool isLocalFile = false,
    Map<String, String>? headers,
    Duration? initialPosition,
  }) async {
    mediaItem.add(
      MediaItem(
        id: track.videoId,
        title: track.title,
        artist: track.artistDisplay,
        album: track.album?.name,
        duration: track.durationSeconds != null
            ? Duration(seconds: track.durationSeconds!)
            : null,
        artUri: track.thumbnailUrl != null ? Uri.tryParse(track.thumbnailUrl!) : null,
      ),
    );
    if (isLocalFile) {
      await player.setFilePath(url, initialPosition: initialPosition);
    } else {
      await player.setAudioSource(
        AudioSource.uri(Uri.parse(url), headers: headers),
        initialPosition: initialPosition,
      );
    }
    // IMPORTANT: In just_audio, player.play() does NOT complete until playback
    // is paused, stopped, or finishes. Never await it inside playUrl() or play()
    // or callers will deadlock / hit timeouts while audio is actually playing.
    unawaited(player.play().catchError((Object _) {}));
  }

  Future<void> setVolume(double volume) =>
      player.setVolume(volume.clamp(0.0, 1.0));

  Future<void> setSpeed(double speed) =>
      player.setSpeed(speed.clamp(0.5, 2.0));

  Future<void> setPitch(double pitch) =>
      player.setPitch(pitch.clamp(0.5, 2.0));

  @override
  Future<void> play() async {
    unawaited(player.play().catchError((Object _) {}));
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    await onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onSkipToPrevious?.call();
  }

  @override
  Future<void> stop() => player.stop();
}
