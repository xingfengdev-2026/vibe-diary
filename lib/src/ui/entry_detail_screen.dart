import 'package:flutter/material.dart';

import '../models/intensity.dart';
import '../models/symptom_entry.dart';
import '../services/journal_controller.dart';
import '../utils/formatters.dart';
import 'entry_editor_screen.dart';
import 'intensity_style.dart';

class EntryDetailScreen extends StatelessWidget {
  const EntryDetailScreen({
    super.key,
    required this.controller,
    required this.entryId,
  });

  final JournalController controller;
  final String entryId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final entry = controller.findById(entryId);
        if (entry == null) {
          return const Scaffold(
            body: Center(child: Text('记录不存在或已删除。')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('记录详情'),
            actions: [
              IconButton(
                tooltip: '编辑',
                onPressed: () => _edit(context, entry),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          body: Stack(
            children: [
              const _DetailBackdrop(),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    _HeadlineCard(entry: entry),
                    const SizedBox(height: 16),
                    _DetailCard(
                      title: '时间',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LineItem(
                            label: '开始',
                            value: formatDateTime(entry.startAt),
                          ),
                          const SizedBox(height: 10),
                          _LineItem(
                            label: '结束',
                            value: entry.endAt == null
                                ? '进行中'
                                : formatDateTime(entry.endAt!),
                          ),
                          const SizedBox(height: 10),
                          _LineItem(
                            label: '持续',
                            value: entry.duration == null
                                ? '尚未结束'
                                : formatDuration(entry.duration!),
                          ),
                          const SizedBox(height: 10),
                          _LineItem(
                            label: '更新于',
                            value: formatDateTime(entry.updatedAt),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DetailCard(
                      title: '症状',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LineItem(label: '部位', value: entry.bodyArea),
                          const SizedBox(height: 10),
                          _LineItem(label: '描述', value: entry.symptom),
                          const SizedBox(height: 10),
                          _LineItem(
                            label: '强度',
                            value: 'Lv${entry.intensity} ${intensityLabel(entry.intensity)}',
                          ),
                          if ((entry.accompanyingSymptoms ?? '').trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _LineItem(
                              label: '伴随症状',
                              value: entry.accompanyingSymptoms!,
                            ),
                          ],
                          if ((entry.place ?? '').trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _LineItem(label: '地点', value: entry.place!),
                          ],
                        ],
                      ),
                    ),
                    if (entry.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _DetailCard(
                        title: '备注',
                        child: Text(entry.notes),
                      ),
                    ],
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () => _delete(context, entry.id),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('删除这条记录'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, SymptomEntry entry) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EntryEditorScreen(
          controller: controller,
          existingEntry: entry,
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, String id) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('删除记录？'),
          content: const Text('这条记录会从本地和远端同步队列中标记为删除。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !context.mounted) {
      return;
    }

    await controller.deleteEntry(id);
    if (!context.mounted) {
      return;
    }
    Navigator.of(context).pop();
  }
}

class _DetailBackdrop extends StatelessWidget {
  const _DetailBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF5EBDE),
            Color(0xFFF7F1E8),
          ],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: 20,
            right: -20,
            child: _Bubble(
              size: 160,
              colors: [Color(0xFFE0EDEA), Color(0x00E0EDEA)],
            ),
          ),
          Positioned(
            top: 220,
            left: -40,
            child: _Bubble(
              size: 180,
              colors: [Color(0xFFFFDCCF), Color(0x00FFDCCF)],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.size,
    required this.colors,
  });

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: colors),
      ),
    );
  }
}

class _HeadlineCard extends StatelessWidget {
  const _HeadlineCard({required this.entry});

  final SymptomEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E5D65),
            Color(0xFF488C8A),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${entry.bodyArea} · ${entry.symptom}',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '${formatCalendarDay(entry.startAt)} · ${formatTimeRange(entry.startAt, entry.endAt)}',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFFE9F4F1),
                ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: intensityColor(entry.intensity).withAlpha(46),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Lv${entry.intensity} · ${intensityLabel(entry.intensity)}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xCCFFFFFF),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5D9C9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _LineItem extends StatelessWidget {
  const _LineItem({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF7B7267),
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}
