enum SyncProvider {
  github,
  gitea,
  custom;

  String get label => switch (this) {
        SyncProvider.github => 'GitHub',
        SyncProvider.gitea => 'Gitea',
        SyncProvider.custom => '自定义',
      };
}

class SyncConfig {
  const SyncConfig({
    required this.provider,
    required this.owner,
    required this.repo,
    required this.branch,
    required this.commitName,
    required this.commitEmail,
    this.serverBaseUrl,
    this.authHeaderPrefix,
    this.serverUsername,
  });

  final SyncProvider provider;
  final String owner;
  final String repo;
  final String branch;
  final String commitName;
  final String commitEmail;
  final String? serverBaseUrl;
  final String? authHeaderPrefix;
  final String? serverUsername;

  bool get needsServerBaseUrl => provider != SyncProvider.github;
  bool get needsAuthHeaderPrefix => provider == SyncProvider.custom;

  String get displayName => '${provider.label} / $owner/$repo';

  String get repoWebUrl => switch (provider) {
        SyncProvider.github => 'https://github.com/$owner/$repo',
        SyncProvider.gitea => '${_normalizedServerBaseUrl()}/$owner/$repo',
        SyncProvider.custom => '${_normalizedServerBaseUrl()}/$owner/$repo',
      };

  String get apiBaseUrl => switch (provider) {
        SyncProvider.github => 'https://api.github.com',
        SyncProvider.gitea => '${_normalizedServerBaseUrl()}/api/v1',
        SyncProvider.custom => _normalizedServerBaseUrl(),
      };

  SyncConfig copyWith({
    SyncProvider? provider,
    String? owner,
    String? repo,
    String? branch,
    String? commitName,
    String? commitEmail,
    String? serverBaseUrl,
    String? authHeaderPrefix,
    String? serverUsername,
    bool clearServerBaseUrl = false,
    bool clearAuthHeaderPrefix = false,
    bool clearServerUsername = false,
  }) {
    return SyncConfig(
      provider: provider ?? this.provider,
      owner: owner ?? this.owner,
      repo: repo ?? this.repo,
      branch: branch ?? this.branch,
      commitName: commitName ?? this.commitName,
      commitEmail: commitEmail ?? this.commitEmail,
      serverBaseUrl:
          clearServerBaseUrl ? null : (serverBaseUrl ?? this.serverBaseUrl),
      authHeaderPrefix: clearAuthHeaderPrefix
          ? null
          : (authHeaderPrefix ?? this.authHeaderPrefix),
      serverUsername:
          clearServerUsername ? null : (serverUsername ?? this.serverUsername),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'provider': provider.name,
      'owner': owner,
      'repo': repo,
      'branch': branch,
      'commitName': commitName,
      'commitEmail': commitEmail,
      'serverBaseUrl': serverBaseUrl,
      'authHeaderPrefix': authHeaderPrefix,
      'serverUsername': serverUsername,
    };
  }

  static SyncConfig fromJson(Map<String, dynamic> json) {
    return SyncConfig(
      provider: SyncProvider.values.byName(json['provider'] as String),
      owner: json['owner'] as String,
      repo: json['repo'] as String,
      branch: json['branch'] as String,
      commitName: (json['commitName'] as String?) ?? '症状日记',
      commitEmail:
          (json['commitEmail'] as String?) ?? 'symptom-diary@example.com',
      serverBaseUrl: json['serverBaseUrl'] as String?,
      authHeaderPrefix: json['authHeaderPrefix'] as String?,
      serverUsername: json['serverUsername'] as String?,
    );
  }

  String _normalizedServerBaseUrl() {
    final value = (serverBaseUrl ?? '').trim();
    if (value.isEmpty) {
      return '';
    }
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }
}
