import 'package:flutter/material.dart';

import '../models/intensity.dart';
import '../models/symptom_entry.dart';
import '../services/journal_controller.dart';
import '../utils/formatters.dart';
import 'entry_detail_screen.dart';
import 'entry_editor_screen.dart';
import 'intensity_style.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final JournalController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: controller.isLoading ? null : () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('新增记录'),
          ),
          body: Stack(
            children: [
              const _BackdropDecor(),
              SafeArea(
                child: controller.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
                        children: [
                          _TopBar(controller: controller),
                          const SizedBox(height: 12),
                          _HeroPanel(controller: controller),
                          const SizedBox(height: 18),
                          _SyncPanel(controller: controller),
                          if (controller.errorMessage != null) ...[
                            const SizedBox(height: 18),
                            _InfoBanner(message: controller.errorMessage!),
                          ],
                          const SizedBox(height: 24),
                          Text(
                            '时间线',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          if (controller.entries.isEmpty)
                            const _EmptyState()
                          else
                            ...controller.dayGroups.map(
                              (group) => Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: _DaySection(
                                  dayLabel: formatCalendarDay(group.day),
                                  entries: group.entries,
                                  onTap: (entry) =>
                                      _openDetail(context, entry.id),
                                ),
                              ),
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

  Future<void> _openEditor(
    BuildContext context, {
    SymptomEntry? existingEntry,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EntryEditorScreen(
          controller: controller,
          existingEntry: existingEntry,
        ),
      ),
    );
  }

  Future<void> _openDetail(BuildContext context, String entryId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EntryDetailScreen(
          controller: controller,
          entryId: entryId,
        ),
      ),
    );
  }

}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller});

  final JournalController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '症状日记',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                '记录时间、部位、症状和变化，让回看更清楚。',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF625A4F),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(controller: controller),
              ),
            );
          },
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

class _BackdropDecor extends StatelessWidget {
  const _BackdropDecor();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF3E8D4),
            Color(0xFFF6F0E6),
            Color(0xFFF8F4ED),
          ],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: -60,
            right: -30,
            child: _GlowBlob(
              size: 220,
              colors: [Color(0xFFFFCDBB), Color(0x00FFCDBB)],
            ),
          ),
          Positioned(
            top: 180,
            left: -90,
            child: _GlowBlob(
              size: 240,
              colors: [Color(0xFFB8DDD7), Color(0x00B8DDD7)],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({
    required this.size,
    required this.colors,
  });

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.controller});

  final JournalController controller;

  @override
  Widget build(BuildContext context) {
    final latestEntry = controller.latestEntry;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF154A51),
            Color(0xFF2B7A78),
          ],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22154A51),
            blurRadius: 24,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今天的身体状态',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '症状强度已细分到 10 级，未结束的记录也可以先记下来。',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFFEAF4F2),
                ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: '今天',
                  value: '${controller.todayCount} 条',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  label: '累计持续',
                  value: controller.todayTotalDuration == Duration.zero
                      ? '暂无'
                      : formatDuration(controller.todayTotalDuration),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  label: '近期最高',
                  value:
                      'Lv${controller.highestRecentIntensity} ${intensityLabel(controller.highestRecentIntensity)}',
                ),
              ),
            ],
          ),
          if (latestEntry != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: intensityColor(latestEntry.intensity),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '最近一条：${latestEntry.bodyArea} · ${latestEntry.symptom} · ${formatTimeRange(latestEntry.startAt, latestEntry.endAt)}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFCEE4E0),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncPanel extends StatelessWidget {
  const _SyncPanel({required this.controller});

  final JournalController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xFFE3F0EE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cloud_sync_rounded,
                    color: Color(0xFF1F6C74)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('同步仓', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      controller.hasSyncConfigured
                          ? '远端使用 GitHub / Gitea / 自定义兼容 API 的仓库，内容以加密事件流形式保存。'
                          : '还没有配置同步仓。先在设置里填好仓库和密码。',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF5D554A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (controller.syncConfig != null) ...[
            Text(
              controller.syncConfig!.displayName,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              formatSyncStatus(controller.lastSyncedAt),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF5D554A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              controller.pendingEventCount == 0
                  ? '待上传改动：0'
                  : '待上传改动：${controller.pendingEventCount}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: controller.pendingEventCount == 0
                    ? const Color(0xFF5D554A)
                    : const Color(0xFFAE5F43),
              ),
            ),
          ] else
            Text(
              '未连接',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: controller.isSyncReady && !controller.isSyncing
                    ? () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await controller.syncNow();
                          if (!context.mounted) {
                            return;
                          }
                          messenger.showSnackBar(
                            const SnackBar(content: Text('同步完成。')),
                          );
                        } catch (_) {}
                      }
                    : null,
                icon: controller.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded),
                label: Text(controller.isSyncing ? '同步中...' : '立即同步'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SettingsScreen(controller: controller),
                    ),
                  );
                },
                icon: const Icon(Icons.tune_rounded),
                label: const Text('服务器设置'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3ED),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF1C7B6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFFAE5F43)),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xCCFFFFFF),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5D9C9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('还没有记录', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            '先记下一次不舒服的开始时间、强度和部位。就算还没结束，也可以先保存。',
            style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF5D554A),
                ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: const [
              _SuggestionChip(label: '头痛 09:20 开始'),
              _SuggestionChip(label: '胃部隐痛 饭后加重'),
              _SuggestionChip(label: '肩颈酸胀 伴随头晕'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8D8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(label),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.dayLabel,
    required this.entries,
    required this.onTap,
  });

  final String dayLabel;
  final List<SymptomEntry> entries;
  final ValueChanged<SymptomEntry> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(dayLabel, style: Theme.of(context).textTheme.titleMedium),
        ),
        ...entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _EntryCard(
              entry: entry,
              onTap: () => onTap(entry),
            ),
          ),
        ),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.onTap,
  });

  final SymptomEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xCCFFFFFF),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFE5D9C9)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: intensityColor(entry.intensity),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.bodyArea} · ${entry.symptom}',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${formatTimeRange(entry.startAt, entry.endAt)}${entry.duration == null ? '' : ' · ${formatDuration(entry.duration!)}'}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                                color: const Color(0xFF665E54),
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: intensityColor(entry.intensity).withAlpha(28),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Lv${entry.intensity}',
                      style: TextStyle(
                        color: intensityColor(entry.intensity),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if ((entry.place ?? '').trim().isNotEmpty ||
                  (entry.accompanyingSymptoms ?? '').trim().isNotEmpty ||
                  entry.notes.trim().isNotEmpty)
                const SizedBox(height: 12),
              if ((entry.place ?? '').trim().isNotEmpty)
                _MetaRow(
                  icon: Icons.location_on_outlined,
                  text: entry.place!,
                ),
              if ((entry.accompanyingSymptoms ?? '').trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _MetaRow(
                    icon: Icons.bubble_chart_outlined,
                    text: '伴随：${entry.accompanyingSymptoms!}',
                  ),
                ),
              if (entry.notes.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _MetaRow(
                    icon: Icons.notes_rounded,
                    text: entry.notes.trim(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF7E756A)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF665E54),
                ),
          ),
        ),
      ],
    );
  }
}
