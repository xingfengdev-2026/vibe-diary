import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:diary/src/app.dart';
import 'package:diary/src/models/symptom_entry.dart';
import 'package:diary/src/models/sync_config.dart';
import 'package:diary/src/services/journal_controller.dart';

import 'helpers/memory_services.dart';

void main() {
  testWidgets('shows empty state then renders saved entries', (tester) async {
    final controller = JournalController(
      store: MemoryJournalStore(),
      secretStore: MemorySecretStore(),
      syncService: StubSyncService(),
    );
    await controller.initialize();

    await tester.pumpWidget(SymptomDiaryApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('症状日记'), findsOneWidget);
    expect(find.text('还没有记录'), findsOneWidget);

    await controller.saveEntry(
      SymptomEntry(
        id: 'entry-1',
        bodyArea: '腹部',
        symptom: '隐痛',
        intensity: 6,
        startAt: DateTime(2026, 3, 27, 9, 20),
        endAt: DateTime(2026, 3, 27, 10, 5),
        updatedAt: DateTime(2026, 3, 27, 10, 5),
        place: '公司',
        notes: '饭后更明显',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('腹部'), findsWidgets);
    expect(find.textContaining('隐痛'), findsWidgets);
    expect(find.textContaining('Lv6'), findsWidgets);
  });

  testWidgets('can configure gitea sync from the gui using git url', (
    tester,
  ) async {
    final controller = JournalController(
      store: MemoryJournalStore(),
      secretStore: MemorySecretStore(),
      syncService: StubSyncService(),
    );
    await controller.initialize();

    await tester.pumpWidget(SymptomDiaryApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<SyncProvider>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gitea').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      _textFormFieldWithLabel('仓库 Git 地址（可选）'),
      'https://git.example.com/demo/diary.git',
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.enterText(
      _textFormFieldWithLabel('服务器密码或 Token'),
      'dummy-password',
    );
    await tester.enterText(_textFormFieldWithLabel('PSK'), 'test-psk-123');

    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存并同步'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(controller.syncConfig?.provider, SyncProvider.gitea);
    expect(controller.syncConfig?.owner, 'demo');
    expect(controller.syncConfig?.repo, 'diary');
    expect(controller.syncConfig?.serverBaseUrl, 'https://git.example.com');
    expect(controller.lastSyncedAt, isNotNull);
    expect(controller.errorMessage, isNull);
  });
}

Finder _textFormFieldWithLabel(String label) {
  return find.bySemanticsLabel(label);
}
