import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:million_climb/game/question.dart';
import 'package:million_climb/services/ai_helper.dart';
import 'package:million_climb/services/model_store.dart';
import 'package:nobodywho/nobodywho.dart' as nw;

/// Downloads Qwen3 0.6B (the smallest chat model) through
/// background_downloader, then runs the AI friend with every downloaded model.
/// `flutter test integration_test -d macos`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('download + AI friend answers a question', (tester) async {
    await nw.NobodyWho.init();
    final store = ModelStore();
    await store.init();

    final qwen = modelCatalog.firstWhere((m) => m.id == 'qwen3-0.6b');
    if (!store.isDownloaded(qwen)) {
      await store.downloadMissing(only: [qwen]);
    }
    // ignore: avoid_print
    print(
      'error=${store.error} downloaded='
      '${store.downloaded.map((m) => '${m.displayName} @ ${store.pathOf(m)}')}',
    );
    expect(store.isDownloaded(qwen), isTrue);

    const q = Question(
      text: 'What is the capital city of France?',
      answers: ['Lyon', 'Marseille', 'Nice', 'Paris'],
      correctIndex: 3,
      difficulty: 1,
    );
    final helper = AiHelper(store);
    for (final model in store.downloaded) {
      final last = await helper
          .ask(question: q, available: {0, 1, 2, 3}, model: model)
          .last;
      // ignore: avoid_print
      print(
        '${model.displayName}: phase=${last.phase} pick=${last.pick} '
        'error=${last.error}\n  text="${last.text}"',
      );
      expect(last.phase, AiPhase.done);
      expect(last.pick, isNotNull);
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
