import 'package:material_ui/material_ui.dart';
import 'package:nobodywho/nobodywho.dart' as nw;

import 'game/game_controller.dart';
import 'game/question.dart';
import 'services/model_store.dart';
import 'ui/game_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await nw.NobodyWho.init();
  final bank = await QuestionBank.load();
  final store = ModelStore();
  await store.init();
  runApp(
    MillionClimbApp(
      game: GameController(bank: bank, store: store),
    ),
  );
}

class MillionClimbApp extends StatelessWidget {
  const MillionClimbApp({super.key, required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'The Million Climb',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2B3BB5),
        useMaterial3: true,
      ),
      home: GameScreen(game: game),
    );
  }
}
