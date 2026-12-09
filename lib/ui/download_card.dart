import 'package:material_ui/material_ui.dart';

import '../services/model_store.dart';
import 'lozenge.dart';

/// Intro card asking the player to download the AI friends' models.
class ModelDownloadCard extends StatelessWidget {
  const ModelDownloadCard({super.key, required this.store, this.onSkip});

  final ModelStore store;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final missing = store.missingBytes;
        final runTotal = store.downloading ? store.runBytes : missing;
        return Container(
          width: 520,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                StageColors.panelTop.withValues(alpha: 0.95),
                StageColors.panelBottom.withValues(alpha: 0.95),
              ],
            ),
            border: Border.all(
              color: StageColors.silver.withValues(alpha: 0.6),
            ),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.smart_toy_outlined, color: StageColors.gold),
                  SizedBox(width: 10),
                  Text(
                    'Download your AI friends',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Each question, one of these models can help you (or not). They run '
                'entirely on you device: no internet needed once downloaded.',
                style: TextStyle(color: Colors.white70, height: 1.35),
              ),
              const SizedBox(height: 14),
              for (final m in modelCatalog) _ModelRow(store: store, model: m),
              const SizedBox(height: 14),
              _Disclaimer(total: store.totalBytes, remaining: missing),
              const SizedBox(height: 16),
              if (store.downloading) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: store.overallProgress,
                    minHeight: 12,
                    backgroundColor: Colors.white12,
                    color: StageColors.gold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${formatBytes(store.receivedBytes)} of '
                        '${formatBytes(runTotal)}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    Text(
                      '${(store.overallProgress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: StageColors.gold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (store.current != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Downloading ${store.current!.displayName}…',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: store.cancel,
                    child: const Text('Cancel'),
                  ),
                ),
              ] else ...[
                if (store.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      store.error!,
                      style: const TextStyle(color: StageColors.red),
                    ),
                  ),
                Center(
                  child: SizedBox(
                    width: 320,
                    child: Lozenge(
                      style: LozengeStyle.selected,
                      showWires: false,
                      onTap: store.downloadMissing,
                      child: Center(
                        child: Text(
                          store.error != null
                              ? 'RETRY · ${formatBytes(missing)}'
                              : 'DOWNLOAD ${formatBytes(missing)}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (onSkip != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: TextButton(
                        onPressed: onSkip,
                        child: const Text(
                          'Play without AI friends',
                          style: TextStyle(color: StageColors.silver),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.total, required this.remaining});

  final int total;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final partial = remaining != total;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: StageColors.orange.withValues(alpha: 0.12),
        border: Border.all(color: StageColors.orange.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: StageColors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This downloads ${formatBytes(remaining)}'
              '${partial ? ' (${formatBytes(total)} in total)' : ''} ',
              style: const TextStyle(color: Colors.white, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({required this.store, required this.model});

  final ModelStore store;
  final LocalModel model;

  @override
  Widget build(BuildContext context) {
    final downloaded = store.isDownloaded(model);
    final active = store.current?.id == model.id;
    final role = model.kind == ModelKind.laya
        ? 'decision model: turns replies into a pick'
        : 'chat model: answers the question';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: downloaded
                ? const Icon(
                    Icons.check_circle,
                    color: StageColors.green,
                    size: 18,
                  )
                : active
                ? const Center(
                    child: SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: StageColors.gold,
                      ),
                    ),
                  )
                : const Icon(Icons.download, color: Colors.white38, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: model.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: '  $role',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          Text(
            active
                ? '${(store.currentProgress * 100).toStringAsFixed(0)}%'
                : formatBytes(model.sizeBytes),
            style: TextStyle(
              color: active ? StageColors.gold : StageColors.silver,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
