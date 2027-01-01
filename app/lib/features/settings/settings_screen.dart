import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/expressive_theme.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/glass_surface.dart';
import '../../state/providers.dart';
import '../player/equalizer_sheet.dart';
import 'ytmusic_login_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _urlController;
  String? _statusMessage;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: ref.read(settingsProvider).backendUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveAndTest() async {
    setState(() {
      _testing = true;
      _statusMessage = null;
    });
    await ref.read(settingsProvider.notifier).setBackendUrl(_urlController.text);
    final ok = await ref.read(apiClientProvider).checkHealth();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _statusMessage = ok
          ? 'Connected to companion backend'
          : 'Could not reach backend at that URL';
    });
    if (ok) {
      ref.invalidate(homeShelvesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final blurIntensity = settings.blurIntensity;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 180),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 18),
          GlassSurface(
            blurSigma: 24 * blurIntensity,
            opacity: 0.48,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Companion Backend',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Android emulator: http://10.0.2.2:8000\niOS simulator: http://127.0.0.1:8000\nPhysical device: http://<your-pc-lan-ip>:8000',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.65),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    hintText: 'http://10.0.2.2:8000',
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.08),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(ExpressiveRadii.md),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: _testing ? null : _saveAndTest,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bolt_rounded),
                      label: const Text('Save & Test'),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassSurface(
            blurSigma: 24 * blurIntensity,
            opacity: 0.48,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Audio Quality',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in const [
                      ('adaptive', 'Adaptive · Lifelike'),
                      ('low', 'Low · 70k'),
                      ('medium', 'Medium · 130k'),
                      ('high', 'High · 256k'),
                    ])
                      ExpressivePillChip(
                        label: entry.$2,
                        selected: settings.audioQuality == entry.$1,
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .setAudioQuality(entry.$1),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassSurface(
            useBlur: false,
            opacity: 0.48,
            padding: const EdgeInsets.all(6),
            child: ListTile(
              leading: const Icon(Icons.account_circle_rounded, color: Color(0xFFFF4F79)),
              title: Text(
                settings.isYtMusicLoggedIn
                    ? 'YouTube Music Connected'
                    : 'Sign in to YouTube Music',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Sync playlists, liked songs & recommendations'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => YTMusicLoginSheet.show(context),
            ),
          ),
          const SizedBox(height: 16),
          GlassSurface(
            useBlur: false,
            opacity: 0.48,
            padding: const EdgeInsets.all(6),
            child: ListTile(
              leading: const Icon(Icons.equalizer_rounded, color: Color(0xFF64D2FF)),
              title: const Text(
                '5-band EQ, Crossfade & True Shuffle',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                settings.eqEnabled
                    ? '${settings.eqPreset} · Crossfade ${settings.crossfadeSeconds}s'
                    : 'Crossfade ${settings.crossfadeSeconds}s',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => EqualizerSheet.show(context),
            ),
          ),
          const SizedBox(height: 16),
          GlassSurface(
            blurSigma: 24 * blurIntensity,
            opacity: 0.48,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Blur Intensity',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    Text('${(settings.blurIntensity * 100).round()}%'),
                  ],
                ),
                const SizedBox(height: 6),
                Slider(
                  value: settings.blurIntensity,
                  min: 0.2,
                  max: 1.8,
                  divisions: 16,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setBlurIntensity(v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
