import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../models/journal_event.dart';
import '../models/symptom_entry.dart';
import '../models/sync_config.dart';
import 'secret_store.dart';

class SyncRunResult {
  const SyncRunResult({
    required this.entries,
    required this.syncedAt,
  });

  final List<SymptomEntry> entries;
  final DateTime syncedAt;
}

abstract class SyncService {
  Future<SyncRunResult> synchronize({
    required SyncConfig config,
    required SyncSecrets secrets,
    required List<JournalEvent> pendingEvents,
    required List<SymptomEntry> currentEntries,
  });

  Future<void> rotatePassphrase({
    required SyncConfig config,
    required String serverPassword,
    required String currentPassphrase,
    required String newPassphrase,
  });
}

class EncryptedGitSyncService implements SyncService {
  EncryptedGitSyncService({
    Random? random,
  }) : _random = random ?? Random.secure();

  static const _manifestPath = 'symptom-diary/manifest.json';
  static const _eventsPath = 'symptom-diary/events';
  static const _kdfIterations = 210000;

  final Random _random;

  @override
  Future<SyncRunResult> synchronize({
    required SyncConfig config,
    required SyncSecrets secrets,
    required List<JournalEvent> pendingEvents,
    required List<SymptomEntry> currentEntries,
  }) async {
    final client = _RepositoryContentsClient(
      config: config,
      serverPassword: secrets.serverPassword,
    );

    var manifestFile = await client.getFile(_manifestPath);
    Uint8List dataKeyBytes;

    if (manifestFile == null) {
      dataKeyBytes = _randomBytes(32);
      final manifestPayload = await _createManifestPayload(
        dataKeyBytes: dataKeyBytes,
        passphrase: secrets.passphrase,
      );
      manifestFile = await client.putFile(
        _manifestPath,
        utf8.encode(
          const JsonEncoder.withIndent('  ').convert(manifestPayload),
        ),
        message: 'Initialize symptom diary vault',
      );
    } else {
      final manifest = jsonDecode(utf8.decode(manifestFile.bytes))
          as Map<String, dynamic>;
      dataKeyBytes = await _unwrapDataKey(
        manifest: manifest,
        passphrase: secrets.passphrase,
      );
    }

    final remoteEventsBeforeUpload = await _downloadRemoteEvents(
      client: client,
      dataKeyBytes: dataKeyBytes,
    );

    final effectivePending = _buildEffectivePendingEvents(
      pendingEvents: pendingEvents,
      remoteEvents: remoteEventsBeforeUpload,
      currentEntries: currentEntries,
    );

    for (final event in effectivePending) {
      await _uploadEvent(
        client: client,
        dataKeyBytes: dataKeyBytes,
        event: event,
      );
    }

    final remoteEvents = await _downloadRemoteEvents(
      client: client,
      dataKeyBytes: dataKeyBytes,
    );
    final entries = _materializeEntries(remoteEvents);

    return SyncRunResult(
      entries: entries,
      syncedAt: DateTime.now(),
    );
  }

  @override
  Future<void> rotatePassphrase({
    required SyncConfig config,
    required String serverPassword,
    required String currentPassphrase,
    required String newPassphrase,
  }) async {
    final client = _RepositoryContentsClient(
      config: config,
      serverPassword: serverPassword,
    );
    final manifestFile = await client.getFile(_manifestPath);
    if (manifestFile == null) {
      throw Exception('远端仓库还没有初始化加密仓。');
    }

    final manifest =
        jsonDecode(utf8.decode(manifestFile.bytes)) as Map<String, dynamic>;
    final dataKeyBytes = await _unwrapDataKey(
      manifest: manifest,
      passphrase: currentPassphrase,
    );
    final nextPayload = await _createManifestPayload(
      dataKeyBytes: dataKeyBytes,
      passphrase: newPassphrase,
    );

    await client.putFile(
      _manifestPath,
      utf8.encode(const JsonEncoder.withIndent('  ').convert(nextPayload)),
      message: 'Rotate symptom diary passphrase',
      sha: manifestFile.sha,
    );
  }

  Future<List<JournalEvent>> _downloadRemoteEvents({
    required _RepositoryContentsClient client,
    required Uint8List dataKeyBytes,
  }) async {
    final files = await client.listDirectory(_eventsPath);
    final events = <JournalEvent>[];

    for (final file in files) {
      final detailed = await client.getFile(file.path);
      if (detailed == null) {
        continue;
      }
      final wrapper =
          jsonDecode(utf8.decode(detailed.bytes)) as Map<String, dynamic>;
      final decryptedBytes = await _decryptEventBytes(
        wrapper: wrapper,
        dataKeyBytes: dataKeyBytes,
      );
      final event = JournalEvent.fromJson(
        jsonDecode(utf8.decode(decryptedBytes)) as Map<String, dynamic>,
      );
      events.add(event);
    }

    events.sort((left, right) => left.createdAt.compareTo(right.createdAt));
    return events;
  }

  List<JournalEvent> _buildEffectivePendingEvents({
    required List<JournalEvent> pendingEvents,
    required List<JournalEvent> remoteEvents,
    required List<SymptomEntry> currentEntries,
  }) {
    if (pendingEvents.isNotEmpty) {
      return List<JournalEvent>.from(pendingEvents);
    }
    if (remoteEvents.isEmpty && currentEntries.isNotEmpty) {
      return currentEntries
          .map(
            (entry) => JournalEvent(
              id: 'bootstrap-${entry.id}-${entry.updatedAt.microsecondsSinceEpoch}',
              type: JournalEventType.upsertEntry,
              entryId: entry.id,
              deviceId: 'bootstrap',
              createdAt: entry.updatedAt,
              entry: entry,
            ),
          )
          .toList(growable: false);
    }
    return const [];
  }

  Future<void> _uploadEvent({
    required _RepositoryContentsClient client,
    required Uint8List dataKeyBytes,
    required JournalEvent event,
  }) async {
    final payload = utf8.encode(jsonEncode(event.toJson()));
    final encrypted = await _encryptEventBytes(
      eventId: event.id,
      bytes: Uint8List.fromList(payload),
      dataKeyBytes: dataKeyBytes,
    );
    final path = '$_eventsPath/${event.id}.json';

    final existing = await client.getFile(path);
    if (existing != null) {
      return;
    }

    await client.putFile(
      path,
      utf8.encode(const JsonEncoder.withIndent('  ').convert(encrypted)),
      message: 'Append symptom event ${event.id}',
    );
  }

  List<SymptomEntry> _materializeEntries(List<JournalEvent> events) {
    final resolved = <String, _ResolvedEntry>{};

    for (final event in events) {
      final changedAt = event.entry?.updatedAt ?? event.createdAt;
      final previous = resolved[event.entryId];
      if (previous != null) {
        final compare = changedAt.compareTo(previous.changedAt);
        if (compare < 0 ||
            (compare == 0 && event.id.compareTo(previous.eventId) <= 0)) {
          continue;
        }
      }

      resolved[event.entryId] = _ResolvedEntry(
        eventId: event.id,
        changedAt: changedAt,
        deleted: event.type == JournalEventType.deleteEntry,
        entry: event.entry,
      );
    }

    final entries = resolved.values
        .where((item) => !item.deleted && item.entry != null)
        .map((item) => item.entry!)
        .toList()
      ..sort((left, right) => right.startAt.compareTo(left.startAt));

    return entries;
  }

  Future<Map<String, Object?>> _createManifestPayload({
    required Uint8List dataKeyBytes,
    required String passphrase,
  }) async {
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final derivedKey = await _derivePassphraseKey(
      passphrase: passphrase,
      salt: salt,
    );
    final secretBox = await AesGcm.with256bits().encrypt(
      dataKeyBytes,
      secretKey: derivedKey,
      nonce: nonce,
    );

    return {
      'format': 'symptom-diary-vault',
      'version': 1,
      'kdf': {
        'name': 'pbkdf2-hmac-sha256',
        'iterations': _kdfIterations,
        'salt': base64Encode(salt),
      },
      'wrap': {
        'cipher': 'aes-256-gcm',
        'nonce': base64Encode(nonce),
        'mac': base64Encode(secretBox.mac.bytes),
        'ciphertext': base64Encode(secretBox.cipherText),
      },
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  Future<Uint8List> _unwrapDataKey({
    required Map<String, dynamic> manifest,
    required String passphrase,
  }) async {
    final kdf = manifest['kdf'] as Map<String, dynamic>;
    final wrap = manifest['wrap'] as Map<String, dynamic>;
    final salt = base64Decode(kdf['salt'] as String);
    final derivedKey = await _derivePassphraseKey(
      passphrase: passphrase,
      salt: salt,
    );

    final secretBox = SecretBox(
      base64Decode(wrap['ciphertext'] as String),
      nonce: base64Decode(wrap['nonce'] as String),
      mac: Mac(base64Decode(wrap['mac'] as String)),
    );
    final clear = await AesGcm.with256bits().decrypt(
      secretBox,
      secretKey: derivedKey,
    );
    return Uint8List.fromList(clear);
  }

  Future<SecretKey> _derivePassphraseKey({
    required String passphrase,
    required Uint8List salt,
  }) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _kdfIterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  Future<Map<String, Object?>> _encryptEventBytes({
    required String eventId,
    required Uint8List bytes,
    required Uint8List dataKeyBytes,
  }) async {
    final nonce = _randomBytes(12);
    final secretBox = await AesGcm.with256bits().encrypt(
      bytes,
      secretKey: SecretKey(dataKeyBytes),
      nonce: nonce,
    );
    return {
      'format': 'symptom-diary-event',
      'version': 1,
      'eventId': eventId,
      'nonce': base64Encode(nonce),
      'mac': base64Encode(secretBox.mac.bytes),
      'ciphertext': base64Encode(secretBox.cipherText),
    };
  }

  Future<Uint8List> _decryptEventBytes({
    required Map<String, dynamic> wrapper,
    required Uint8List dataKeyBytes,
  }) async {
    final secretBox = SecretBox(
      base64Decode(wrapper['ciphertext'] as String),
      nonce: base64Decode(wrapper['nonce'] as String),
      mac: Mac(base64Decode(wrapper['mac'] as String)),
    );
    final clear = await AesGcm.with256bits().decrypt(
      secretBox,
      secretKey: SecretKey(dataKeyBytes),
    );
    return Uint8List.fromList(clear);
  }

  Uint8List _randomBytes(int length) {
    final bytes = Uint8List(length);
    for (var index = 0; index < bytes.length; index++) {
      bytes[index] = _random.nextInt(256);
    }
    return bytes;
  }
}

class _ResolvedEntry {
  const _ResolvedEntry({
    required this.eventId,
    required this.changedAt,
    required this.deleted,
    required this.entry,
  });

  final String eventId;
  final DateTime changedAt;
  final bool deleted;
  final SymptomEntry? entry;
}

class _RemoteFile {
  const _RemoteFile({
    required this.name,
    required this.path,
    required this.sha,
    required this.bytes,
  });

  final String name;
  final String path;
  final String sha;
  final Uint8List bytes;
}

class _RepositoryContentsClient {
  _RepositoryContentsClient({
    required this.config,
    required this.serverPassword,
  });

  final SyncConfig config;
  final String serverPassword;

  Future<_RemoteFile?> getFile(String path) async {
    final response = await _sendJsonRequest(
      method: 'GET',
      path: _getContentsEndpoint(path),
    );
    if (response.statusCode == 404) {
      return null;
    }
    _ensureSuccess(response);

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final content = ((json['content'] as String?) ?? '').replaceAll('\n', '');
    return _RemoteFile(
      name: (json['name'] as String?) ?? '',
      path: (json['path'] as String?) ?? path,
      sha: (json['sha'] as String?) ?? '',
      bytes: Uint8List.fromList(base64Decode(content)),
    );
  }

  Future<List<_RemoteFile>> listDirectory(String path) async {
    final response = await _sendJsonRequest(
      method: 'GET',
      path: _getContentsEndpoint(path),
    );
    if (response.statusCode == 404) {
      return const [];
    }
    _ensureSuccess(response);

    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic>) {
      return const [];
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .where((item) => item['type'] == 'file')
        .map(
          (item) => _RemoteFile(
            name: item['name'] as String,
            path: item['path'] as String,
            sha: (item['sha'] as String?) ?? '',
            bytes: Uint8List(0),
          ),
        )
        .toList(growable: false);
  }

  Future<_RemoteFile> putFile(
    String path,
    List<int> bytes, {
    required String message,
    String? sha,
  }) async {
    final isCreate = sha == null || sha.isEmpty;
    final payload = <String, Object?>{
      'message': message,
      'content': base64Encode(bytes),
      'branch': config.branch,
      'committer': {
        'name': config.commitName,
        'email': config.commitEmail,
      },
      'author': {
        'name': config.commitName,
        'email': config.commitEmail,
      },
    };
    if (sha != null && sha.isNotEmpty) {
      payload['sha'] = sha;
    }

    final response = await _sendJsonRequest(
      method: config.provider == SyncProvider.gitea && isCreate ? 'POST' : 'PUT',
      path: _contentsEndpoint(path),
      body: payload,
    );
    _ensureSuccess(response);

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final content = json['content'] as Map<String, dynamic>;

    return _RemoteFile(
      name: (content['name'] as String?) ?? '',
      path: (content['path'] as String?) ?? path,
      sha: (content['sha'] as String?) ?? '',
      bytes: Uint8List.fromList(bytes),
    );
  }

  Future<_HttpResponse> _sendJsonRequest({
    required String method,
    required String path,
    Map<String, Object?>? body,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(method, Uri.parse(path));
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'symptom-diary/1.0');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      switch (config.provider) {
        case SyncProvider.github:
          request.headers.set('Authorization', 'Bearer $serverPassword');
          request.headers.set('X-GitHub-Api-Version', '2022-11-28');
        case SyncProvider.gitea:
          final username = (config.serverUsername ?? config.owner).trim();
          final basic = base64Encode(utf8.encode('$username:$serverPassword'));
          request.headers.set('Authorization', 'Basic $basic');
        case SyncProvider.custom:
          final prefix = (config.authHeaderPrefix ?? '').trim();
          request.headers.set(
            'Authorization',
            prefix.isEmpty ? serverPassword : '$prefix $serverPassword',
          );
      }

      if (body != null) {
        request.add(utf8.encode(jsonEncode(body)));
      }

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      return _HttpResponse(
        method: method,
        requestUri: path,
        statusCode: response.statusCode,
        body: responseBody,
      );
    } finally {
      client.close();
    }
  }

  String _getContentsEndpoint(String path) {
    final encodedPath = path
        .split('/')
        .where((part) => part.isNotEmpty)
        .map(Uri.encodeComponent)
        .join('/');
    final base =
        '${config.apiBaseUrl}/repos/${Uri.encodeComponent(config.owner)}/${Uri.encodeComponent(config.repo)}/contents/$encodedPath';
    return '$base?ref=${Uri.encodeQueryComponent(config.branch)}';
  }

  String _contentsEndpoint(String path) {
    final encodedPath = path
        .split('/')
        .where((part) => part.isNotEmpty)
        .map(Uri.encodeComponent)
        .join('/');
    return '${config.apiBaseUrl}/repos/${Uri.encodeComponent(config.owner)}/${Uri.encodeComponent(config.repo)}/contents/$encodedPath';
  }

  void _ensureSuccess(_HttpResponse response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw Exception(
      '仓库接口请求失败（${response.statusCode} ${response.method} ${response.requestUri}）：${response.body}',
    );
  }
}

class _HttpResponse {
  const _HttpResponse({
    required this.method,
    required this.requestUri,
    required this.statusCode,
    required this.body,
  });

  final String method;
  final String requestUri;
  final int statusCode;
  final String body;
}
