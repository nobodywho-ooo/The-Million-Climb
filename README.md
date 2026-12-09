# The Million Climb

A TV-style general-knowledge quiz game in Flutter: 15 questions climbing a
money ladder up to 1.000.000 $, with safe havens at levels 5 and 10, a 50:50
and an Ask-the-Audience lifeline, and an **AI friend** each question, running
fully on-device with [NobodyWho](https://pub.dev/packages/nobodywho).

## Run

```bash
flutter pub get
flutter run -d macos
```

Keyboard: `A`–`D` to choose an answer, `Enter` to lock it in or start a game.

## AI friends

On first launch the intro screen asks you to download the models
(about 2.03 GB in total), with a progress bar. It uses
[background_downloader](https://pub.dev/packages/background_downloader).

| Model | Role | Size |
| --- | --- | --- |
| [Qwen3 0.6B](https://huggingface.co/NobodyWho/Qwen_Qwen3-0.6B-GGUF/) | chat: answers the question | 0.48 GB |
| [LFM3 1.7B](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF) | chat: answers the question | 1.10 GB |
| [Laya](https://huggingface.co/ggml-org/Laya-GGUF) | decision: turns the reply into a pick | 449 MB |

Files are stored privately in the app's Application Support folder, under
`models/`. Each question, one of the two chat models is picked at random as
your AI friend. Its reply is constrained to `<letter>: <reason>`. Then Laya
scores which option it chose, shown as probability bars. You can remove the
models from the main menu, or skip them and play without AI friends.

The model list lives in `lib/services/model_store.dart`.

## Questions

Questions live in `assets/questions.json` (`d` = difficulty 1–3, `c` = index
of the correct answer). Each game draws 5 easy, 5 medium and 5 hard questions
and shuffles the answers.

## Test the download and AI path

Downloads Laya (449 MB) if missing, then asks every downloaded model a question:

```bash
flutter test integration_test -d macos
```
