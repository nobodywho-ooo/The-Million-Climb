import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';

/// A model the game can download.
class LocalModel {
  const LocalModel({
    required this.id,
    required this.displayName,
    required this.url,
    required this.filename,
    required this.sizeBytes,
  });

  final String id;
  final String displayName;
  final String url;
  final String filename;
  final int sizeBytes;

  DownloadTask get task => DownloadTask(
    taskId: 'model-$id',
    url: url,
    filename: filename,
    directory: ModelStore.directory,
    baseDirectory: BaseDirectory.applicationSupport,
    updates: Updates.statusAndProgress,
    allowPause: true,
    retries: 3,
    displayName: displayName,
    transferHints: {TransferHint.userInitiated, TransferHint.largeFile},
  );
}

const modelCatalog = <LocalModel>[
  LocalModel(
    id: 'qwen3-0.6b',
    displayName: 'Qwen3 0.6B',
    url:
        'https://huggingface.co/NobodyWho/Qwen_Qwen3-0.6B-GGUF/resolve/main/'
        'Qwen_Qwen3-0.6B-Q4_K_M.gguf',
    filename: 'Qwen_Qwen3-0.6B-Q4_K_M.gguf',
    sizeBytes: 484220608,
  ),
  LocalModel(
    id: 'lfm3-1.7b',
    displayName: 'LFM3 1.7B',
    url:
        'https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF/resolve/main/'
        'LFM3-1.7B-Q4_K_M.gguf',
    filename: 'LFM3-1.7B-Q4_K_M.gguf',
    sizeBytes: 1099627808,
  ),
];

String formatBytes(num bytes) {
  if (bytes >= 1e9) return '${(bytes / 1e9).toStringAsFixed(2)} GB';
  if (bytes >= 1e6) return '${(bytes / 1e6).toStringAsFixed(0)} MB';
  return '${(bytes / 1e3).toStringAsFixed(0)} KB';
}

/// Downloads the catalog models into the app's private support folder
/// (not user-visible, not deletable by accident) and tracks which are ready.
class ModelStore extends ChangeNotifier {
  static const directory = 'models';

  final Map<String, String> _paths = {};

  bool downloading = false;
  LocalModel? current;
  int doneBytes = 0; // bytes of fully downloaded models this session
  double currentProgress = 0;
  String? error;

  bool _cancelled = false;

  int get totalBytes => modelCatalog.fold(0, (a, m) => a + m.sizeBytes);
  int get missingBytes => modelCatalog
      .where((m) => !isDownloaded(m))
      .fold(0, (a, m) => a + m.sizeBytes);

  bool isDownloaded(LocalModel m) => _paths.containsKey(m.id);
  String? pathOf(LocalModel m) => _paths[m.id];
  bool get allDownloaded => modelCatalog.every(isDownloaded);

  List<LocalModel> get downloaded => modelCatalog.where(isDownloaded).toList();

  /// Bytes downloaded so far in the current download run.
  int get receivedBytes =>
      doneBytes + ((current?.sizeBytes ?? 0) * currentProgress).round();

  /// Size of the current run (models that were missing when it started).
  int _runBytes = 0;
  double get overallProgress =>
      _runBytes == 0 ? 0 : (receivedBytes / _runBytes).clamp(0, 1);
  int get runBytes => _runBytes;

  Future<void> init() async {
    await FileDownloader().start(autoCleanDatabase: true);
    await _pruneUnknownModels();
    await refresh();
  }

  /// Delete model files left over from models no longer in the catalog.
  Future<void> _pruneUnknownModels() async {
    try {
      final dir = File(await modelCatalog.first.task.filePath()).parent;
      if (!await dir.exists()) return;
      final known = modelCatalog.map((m) => m.filename).toSet();
      await for (final f in dir.list()) {
        final name = f.uri.pathSegments.last;
        if (f is File && name.endsWith('.gguf') && !known.contains(name)) {
          await f.delete();
        }
      }
    } catch (_) {
      // Best effort: a leftover file only wastes disk space.
    }
  }

  /// Re-check which model files are fully present on disk.
  Future<void> refresh() async {
    _paths.clear();
    for (final m in modelCatalog) {
      final path = await m.task.filePath();
      final f = File(path);
      if (await f.exists() && await f.length() == m.sizeBytes) {
        _paths[m.id] = path;
      }
    }
    notifyListeners();
  }

  /// Download every missing model, or only those in [only].
  Future<void> downloadMissing({Iterable<LocalModel>? only}) async {
    if (downloading) return;
    downloading = true;
    _cancelled = false;
    error = null;
    doneBytes = 0;
    final todo = (only ?? modelCatalog).where((m) => !isDownloaded(m)).toList();
    _runBytes = todo.fold(0, (a, m) => a + m.sizeBytes);
    notifyListeners();

    try {
      for (final m in todo) {
        if (_cancelled) break;
        current = m;
        currentProgress = 0;
        notifyListeners();

        final result = await FileDownloader().download(
          m.task,
          onProgress: (p) {
            if (p < 0) return; // negative values signal failure/cancel
            currentProgress = p;
            notifyListeners();
          },
        );
        if (_cancelled || result.status == TaskStatus.canceled) break;
        if (result.status != TaskStatus.complete) {
          error =
              'Could not download ${m.displayName}: '
              '${result.exception?.description ?? result.status.name}';
          break;
        }
        doneBytes += m.sizeBytes;
        currentProgress = 0;
        _paths[m.id] = await m.task.filePath();
        notifyListeners();
      }
    } catch (e) {
      error = e.toString();
    } finally {
      downloading = false;
      current = null;
      currentProgress = 0;
      await refresh();
    }
  }

  Future<void> cancel() async {
    final m = current;
    _cancelled = true;
    if (m != null) await FileDownloader().cancelTaskWithId(m.task.taskId);
  }

  /// Delete all downloaded models to free disk space.
  Future<void> deleteAll() async {
    if (downloading) return;
    for (final m in modelCatalog) {
      final f = File(await m.task.filePath());
      if (await f.exists()) await f.delete();
    }
    await refresh();
  }
}
