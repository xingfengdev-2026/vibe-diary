import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:diary/src/models/symptom_entry.dart';
import 'package:diary/src/models/sync_config.dart';
import 'package:diary/src/services/secret_store.dart';
import 'package:diary/src/services/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('synchronize sends UTF-8 JSON for non-ASCII commit metadata', () async {
    final requests = <_CapturedRequest>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final subscriptions = <StreamSubscription<dynamic>>[];

    subscriptions.add(
      server.listen((request) async {
        final bodyBytes = await request.fold<List<int>>(
          <int>[],
          (buffer, chunk) => buffer..addAll(chunk),
        );
        requests.add(
          _CapturedRequest(
            method: request.method,
            path: request.uri.path,
            query: request.uri.query,
            contentType: request.headers.value(HttpHeaders.contentTypeHeader),
            body: utf8.decode(bodyBytes),
          ),
        );

        if (request.method == 'GET' &&
            request.uri.path.endsWith(
              '/contents/symptom-diary/manifest.json',
            )) {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('{}');
          await request.response.close();
          return;
        }

        if (request.method == 'POST' &&
            request.uri.path.endsWith(
              '/contents/symptom-diary/manifest.json',
            )) {
          request.response.statusCode = HttpStatus.created;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'content': {
                'name': 'manifest.json',
                'path': 'symptom-diary/manifest.json',
                'sha': 'manifest-sha',
              },
            }),
          );
          await request.response.close();
          return;
        }

        if (request.method == 'GET' &&
            request.uri.path.endsWith('/contents/symptom-diary/events')) {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('[]');
          await request.response.close();
          return;
        }

        request.response.statusCode = HttpStatus.internalServerError;
        request.response.write(
          jsonEncode({
            'message': 'Unexpected request ${request.method} ${request.uri}',
          }),
        );
        await request.response.close();
      }),
    );

    addTearDown(() async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      await server.close(force: true);
    });

    final config = SyncConfig(
      provider: SyncProvider.gitea,
      owner: 'demo',
      repo: 'diary',
      branch: 'main',
      commitName: '症状日记',
      commitEmail: 'symptom-diary@example.com',
      serverBaseUrl: 'http://${server.address.address}:${server.port}',
      serverUsername: 'demo-user',
    );

    final service = EncryptedGitSyncService();
    final result = await service.synchronize(
      config: config,
      secrets: const SyncSecrets(
        serverPassword: 'demo-password-123',
        passphrase: 'test-psk-123',
      ),
      pendingEvents: const [],
      currentEntries: const <SymptomEntry>[],
    );

    expect(result.entries, isEmpty);

    final manifestPut = requests.singleWhere(
      (request) =>
          request.method == 'POST' &&
          request.path.endsWith('/contents/symptom-diary/manifest.json'),
    );
    final json = jsonDecode(manifestPut.body) as Map<String, dynamic>;

    expect(manifestPut.contentType, contains('charset=utf-8'));
    expect((json['committer'] as Map<String, dynamic>)['name'], '症状日记');
    expect((json['author'] as Map<String, dynamic>)['name'], '症状日记');
    expect(json['message'], 'Initialize symptom diary vault');
  });
}

class _CapturedRequest {
  const _CapturedRequest({
    required this.method,
    required this.path,
    required this.query,
    required this.contentType,
    required this.body,
  });

  final String method;
  final String path;
  final String query;
  final String? contentType;
  final String body;
}
