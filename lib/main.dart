import 'package:flutter/widgets.dart';

import 'src/app.dart';
import 'src/services/journal_controller.dart';
import 'src/services/journal_store.dart';
import 'src/services/secret_store.dart';
import 'src/services/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final controller = JournalController(
    store: LocalJournalStore(),
    secretStore: SecureSecretStore(),
    syncService: EncryptedGitSyncService(),
  );
  await controller.initialize();

  runApp(SymptomDiaryApp(controller: controller));
}
