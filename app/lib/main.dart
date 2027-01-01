import 'package:audio_service/audio_service.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/artwork_palette.dart';
import 'core/theme/expressive_theme.dart';
import 'data/services/audio_handler.dart';
import 'features/shell/app_shell.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Edge-to-edge immersive canvas for Android 15/16/17 & iOS
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final audioHandler = await AudioService.init(
    builder: MusicaAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.musica.player.audio',
      androidNotificationChannelName: 'Musica Playback',
      androidNotificationOngoing: true,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const MusicaApp(),
    ),
  );
}

class MusicaApp extends ConsumerWidget {
  const MusicaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artworkSeed = ref
        .watch(artworkColorsProvider)
        .maybeWhen(data: (c) => c.primary, orElse: () => ArtworkColors.fallback.primary);

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp(
          title: 'Musica',
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.dark,
          theme: ExpressiveTheme.dark(
            dynamicScheme: darkDynamic,
            seed: artworkSeed,
          ),
          darkTheme: ExpressiveTheme.dark(
            dynamicScheme: darkDynamic,
            seed: artworkSeed,
          ),
          home: const AppShell(),
        );
      },
    );
  }
}
