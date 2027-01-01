import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';
import '../artist/artist_detail_screen.dart';
import '../replay/replay_screen.dart';
import '../settings/ytmusic_login_sheet.dart';
import 'playlist_detail_screen.dart';

/// Library tab matching Screenshot 2:
/// Hero Replay banner card, Favorites + Downloaded + On this device bento grid,
/// Followed / Most played / Liked albums row, and Playlists with
/// New playlist / Collaborate / Import a playlist actions.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  Future<void> _showCreatePlaylistDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(libraryProvider.notifier).createPlaylist(name);
    }
  }

  Future<void> _showImportPlaylistDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final nameCtrl = TextEditingController(text: 'Imported Playlist');
    final inputCtrl = TextEditingController();
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import a playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: inputCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText:
                    'Paste a YT Music playlist URL/ID\nOR Spotify/CSV lines like:\nBlinding Lights, The Weeknd\nStarboy, The Weeknd',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'go'),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (mode != 'go' || inputCtrl.text.trim().isEmpty) return;

    final raw = inputCtrl.text.trim();
    final isMultiline = raw.contains('\n') || raw.contains(',');
    final api = ref.read(apiClientProvider);

    final imported = isMultiline
        ? await api.resolveLinesPlaylist(
            name: nameCtrl.text.trim().isEmpty
                ? 'Imported Playlist'
                : nameCtrl.text.trim(),
            lines: raw.split(RegExp(r'\r?\n')),
          )
        : await api.fetchPlaylistForImport(
            RegExp(r'list=([A-Za-z0-9_-]+)').firstMatch(raw)?.group(1) ?? raw,
          );

    if (!context.mounted) return;
    if (imported != null && imported.tracks.isNotEmpty) {
      await ref.read(libraryProvider.notifier).addPlaylist(imported);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported "${imported.name}" (${imported.tracks.length} tracks)',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not import tracks from input')),
      );
    }
  }

  Future<void> _showBackupRestoreDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final storage = ref.read(localStorageProvider);
    final pasteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup & Restore (JSON)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.tonalIcon(
              onPressed: () {
                final json = storage.exportBackupJson();
                Clipboard.setData(ClipboardData(text: json));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Full library & Replay backup copied to clipboard'),
                  ),
                );
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy Backup JSON'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: pasteCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Paste backup JSON here to restore…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await storage.importBackupJson(pasteCtrl.text.trim());
              if (ok) {
                ref.read(libraryProvider.notifier).reloadFromStorage();
              }
              if (!context.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'Library restored from JSON backup' : 'Invalid backup JSON',
                  ),
                ),
              );
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final stats = ref.watch(replayStatsProvider(ReplayPeriod.all));
    final blurIntensity =
        ref.watch(settingsProvider.select((s) => s.blurIntensity));

    final topArtistName = stats.topArtist?.name ?? 'Your top artist';
    final mostPlayedTracks = stats.topSongs.map((e) => e.track).toList();
    final albumTracks = library.likedAlbums.expand((a) => a.tracks).toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Library',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          // Hero Replay experience card
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: GestureDetector(
                onTap: () => ReplayStorySheet.show(context, stats, 'All time'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ExpressiveRadii.lg),
                  child: Container(
                    height: 184,
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF4A2545),
                          Color(0xFF281812),
                          Color(0xFF121216),
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(painter: _DiagonalStripePainter()),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'YOUR LISTENING EXPERIENCE',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white.withValues(alpha: 0.78),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.waves_rounded,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              topArtistName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'REPLAY',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.8,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'MUSICA LISTENER',
                                        style: TextStyle(
                                          fontSize: 11,
                                          letterSpacing: 1.1,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        'Your top artist',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${DateTime.now().year}',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFF7A30),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          // Bento Grid: Favorites (tall left) + Downloaded & On this device (right)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 212,
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaylistDetailScreen(
                              title: 'Favorites',
                              tracks: library.liked,
                            ),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(ExpressiveRadii.lg),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFFFF2F68),
                                Color(0xFF6B0F2E),
                                Color(0xFF1A0912),
                              ],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  color: Color(0xFFFF2F68),
                                  size: 22,
                                ),
                              ),
                              const Spacer(),
                              const Text(
                                'Favorites',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                              Text(
                                '${library.liked.length} songs',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: _SmallLibraryCard(
                              icon: Icons.download_for_offline_rounded,
                              label: 'Downloaded',
                              count: '${library.downloaded.length}',
                              blurIntensity: blurIntensity,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PlaylistDetailScreen(
                                    title: 'Downloaded',
                                    tracks: library.downloaded,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: _SmallLibraryCard(
                              icon: Icons.smartphone_rounded,
                              label: 'On this device',
                              count: '${library.recent.length}',
                              blurIntensity: blurIntensity,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PlaylistDetailScreen(
                                    title: 'On this device',
                                    tracks: library.recent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          // 3-column row: Followed / Most played / Liked albums
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 112,
                child: Row(
                  children: [
                    Expanded(
                      child: _SmallLibraryCard(
                        icon: Icons.groups_rounded,
                        label: 'Followed',
                        count: '${library.followedArtists.length}',
                        blurIntensity: blurIntensity,
                        onTap: () => _showFollowedSheet(context, ref),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SmallLibraryCard(
                        icon: Icons.bar_chart_rounded,
                        label: 'Most played',
                        count: '${mostPlayedTracks.length}',
                        blurIntensity: blurIntensity,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaylistDetailScreen(
                              title: 'Most played',
                              tracks: mostPlayedTracks,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SmallLibraryCard(
                        icon: Icons.album_rounded,
                        label: 'Liked albums',
                        count: '${library.likedAlbums.length}',
                        blurIntensity: blurIntensity,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaylistDetailScreen(
                              title: 'Liked albums',
                              tracks: albumTracks,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
          // Playlists section + actions
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Playlists',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _showCreatePlaylistDialog(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New playlist'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      final playlists = ref.read(libraryProvider).playlists;
                      if (playlists.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Create a playlist first to share it'),
                          ),
                        );
                        return;
                      }
                      final lines = playlists.first.tracks
                          .map((t) => '${t.title}, ${t.primaryArtistName}')
                          .join('\n');
                      Clipboard.setData(ClipboardData(text: lines));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Copied "${playlists.first.name}" invite list — paste in Import CSV / YT',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.group_add_rounded, size: 18),
                    label: const Text('Collaborate'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showImportPlaylistDialog(context, ref),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Import CSV / YT'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showBackupRestoreDialog(context, ref),
                    icon: const Icon(Icons.save_alt_rounded, size: 18),
                    label: const Text('Backup / Restore'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => YTMusicLoginSheet.show(context),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('YT Music Login'),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          if (library.playlists.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.separated(
                itemCount: library.playlists.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final playlist = library.playlists[idx];
                  return GlassSurface(
                    blurSigma: 20 * blurIntensity,
                    opacity: 0.42,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlaylistDetailScreen(
                          title: playlist.name,
                          tracks: playlist.tracks,
                          playlistId: playlist.id,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.library_music_rounded),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                playlist.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${playlist.tracks.length} tracks',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white.withValues(alpha: 0.62),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .deletePlaylist(playlist.id),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 190)),
        ],
      ),
    );
  }

  void _showFollowedSheet(BuildContext context, WidgetRef ref) {
    final artists = ref.read(libraryProvider).followedArtists;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GlassSurface(
        borderRadius: ExpressiveRadii.xl,
        opacity: 0.74,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Followed artists', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (artists.isEmpty)
              Text(
                'Follow artists from any song menu.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
              )
            else
              ...artists.map(
                (a) => ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
                  title: Text(a.name),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ArtistDetailScreen(
                          artistId: a.id,
                          artistName: a.name,
                          initialThumbnailUrl: a.thumbnailUrl,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SmallLibraryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final double blurIntensity;
  final VoidCallback onTap;

  const _SmallLibraryCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.blurIntensity,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      useBlur: false,
      borderRadius: ExpressiveRadii.md,
      opacity: 0.44,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17),
          ),
          const Spacer(),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

class _DiagonalStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 10;
    for (var x = -size.height; x < size.width + size.height; x += 26) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - size.height * 0.65, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
