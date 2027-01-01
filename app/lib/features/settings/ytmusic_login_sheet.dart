import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/track.dart';
import '../../state/providers.dart';

/// YouTube Music login sheet (local cookie auth stored only on device).
/// Sends `X-YTMusic-Cookie` per request so you can sync playlists & liked songs
/// without storing credentials on a shared server.
class YTMusicLoginSheet extends ConsumerStatefulWidget {
  const YTMusicLoginSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.80,
        child: YTMusicLoginSheet(),
      ),
    );
  }

  @override
  ConsumerState<YTMusicLoginSheet> createState() => _YTMusicLoginSheetState();
}

class _YTMusicLoginSheetState extends ConsumerState<YTMusicLoginSheet> {
  late final TextEditingController _cookieCtrl;
  bool _syncing = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _cookieCtrl = TextEditingController(
      text: ref.read(settingsProvider).ytMusicCookie,
    );
  }

  @override
  void dispose() {
    _cookieCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndSync() async {
    setState(() {
      _syncing = true;
      _status = 'Saving & syncing your YouTube Music library…';
    });
    await ref
        .read(settingsProvider.notifier)
        .setYtMusicCookie(_cookieCtrl.text);

    try {
      final api = ref.read(apiClientProvider);
      final playlists = await api.getMyPlaylists();
      final liked = await api.getMyLikedSongs(limit: 80);

      final lib = ref.read(libraryProvider.notifier);
      for (final track in liked.reversed) {
        if (!ref.read(libraryProvider).isLiked(track.videoId)) {
          await lib.toggleLike(track);
        }
      }
      var importedCount = 0;
      for (final p in playlists.take(10)) {
        final full = await api.fetchPlaylistForImport(p.id);
        if (full != null && full.tracks.isNotEmpty) {
          await lib.addPlaylist(
            LocalPlaylist(
              id: 'yt_${p.id}',
              name: full.name,
              tracks: full.tracks,
              createdAt: DateTime.now(),
            ),
          );
          importedCount++;
        }
      }

      if (!mounted) return;
      setState(() {
        _syncing = false;
        _status = 'Synced ${liked.length} liked songs & $importedCount playlists!';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _status = 'Could not authenticate. Check your Cookie header and retry.';
      });
    }
  }

  Future<void> _logout() async {
    _cookieCtrl.clear();
    await ref.read(settingsProvider.notifier).setYtMusicCookie('');
    if (!mounted) return;
    setState(() => _status = 'Signed out of YouTube Music.');
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = ref.watch(
      settingsProvider.select((s) => s.isYtMusicLoggedIn),
    );

    return GlassSurface(
      borderRadius: ExpressiveRadii.xl,
      blurSigma: 18,
      opacity: 0.80,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: ListView(
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.account_circle_rounded, size: 28, color: Color(0xFFFF4F79)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'YouTube Music Login',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (isLoggedIn)
                TextButton(
                  onPressed: _logout,
                  child: const Text('Sign out'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your cookie is stored locally on your device only and sent per request via header—never saved on the server.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(ExpressiveRadii.md),
            ),
            child: const Text(
              '1. Open music.youtube.com in a desktop browser (signed in).\n'
              '2. Press F12 → Network → click any "browse" request.\n'
              '3. Copy the value of the "Cookie" request header and paste it below.',
              style: TextStyle(fontSize: 12.5, height: 1.48),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _cookieCtrl,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: 'VISITOR_INFO1_LIVE=...; SAPISID=...; ...',
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.08),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ExpressiveRadii.md),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _syncing ? null : _saveAndSync,
            icon: _syncing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            label: Text(_syncing ? 'Syncing…' : 'Save & Sync Library'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 12),
            Text(
              _status!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64D2FF),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
