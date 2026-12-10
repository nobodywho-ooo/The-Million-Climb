# The Million Climb

A general-knowledge quiz game inspired by Who Wants to Be a Millionaire. 
15 questions climbing a money ladder up to 1.000.000 $, with safe havens at levels 5 and 10, a 50:50
and an Ask-the-Audience lifeline, and an **AI friend** each question, running fully on-device with [NobodyWho](https://github.com/nobodywho-ooo/nobodywho).

## Preview

![The Million Climb Preview](./preview.png)

## Download and play

You can find the latest build `.app` zipped in [releases](https://github.com/nobodywho-ooo/The-Million-Climb/releases), or just click [here](https://github.com/nobodywho-ooo/The-Million-Climb/releases/download/v1.0.2/The.Million.Climb.zip) to download the zip. Just drag and drop the app in Applications on macOS. For other platforms, follow the running steps below.

## Run

```bash
flutter pub get
flutter run -d macos # Replace macos by your platform
```

You can use the keyboard: `A`–`D` to choose an answer, `Enter` to lock it in or start a game.

## AI friends

On first launch the intro screen asks you to download the models:

| Model | Role | Size |
| --- | --- | --- |
| [Qwen3 0.6B](https://huggingface.co/NobodyWho/Qwen_Qwen3-0.6B-GGUF/) | chat: answers the question | 0.48 GB |
| [LFM3 1.7B](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF) | chat: answers the question | 1.10 GB |

Files are stored privately in the app's Application Support folder, under
`models/`. Each question, one of the two chat models is picked at random as
your AI friend. Its reply is constrained (regex + greedy sampling) to a
single letter among the options still on the board, so it always commits to
its most likely answer. You can remove the
models from the main menu, or skip them and play without AI friends.

The model list lives in `lib/services/model_store.dart`.

## Questions

Questions live in `assets/questions.json` (`d` = difficulty 1–3, `c` = index
of the correct answer). Each game draws 5 easy, 5 medium and 5 hard questions
and shuffles the answers.