import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'contracts/audio.dart';
import 'data/progress.dart';
import 'game/art/art_assets.dart';
import 'ui/screens/title_screen.dart';
import 'ui/style.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await ArtAssets.load();
  await TitleArt.load();
  await Ui.loadLettering();
  final progress = await Progress.load();
  if (!progress.soundOn) {
    GameAudio.sfxVolume = 0;
    GameAudio.musicVolume = 0;
  }
  runApp(const JumpApp());
  GameAudio.preload();
}

class JumpApp extends StatelessWidget {
  const JumpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JUMP',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Amarante',
        scaffoldBackgroundColor: Ui.ink,
        colorScheme: const ColorScheme.dark(primary: Ui.gold, surface: Ui.ink),
      ),
      home: const TitleScreen(),
    );
  }
}
