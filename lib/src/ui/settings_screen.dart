import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sync_config.dart';
import '../services/journal_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final JournalController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late SyncProvider _provider;
  late final TextEditingController _repositoryUrlController;
  late final TextEditingController _serverBaseUrlController;
  late final TextEditingController _authHeaderPrefixController;
  late final TextEditingController _serverUsernameController;
  late final TextEditingController _ownerController;
  late final TextEditingController _repoController;
  late final TextEditingController _branchController;
  late final TextEditingController _commitNameController;
  late final TextEditingController _commitEmailController;
  late final TextEditingController _serverPasswordController;
  late final TextEditingController _pskController;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final config = widget.controller.syncConfig;
    _provider = config?.provider ?? SyncProvider.github;
    _repositoryUrlController = TextEditingController(
      text: _buildRepositoryUrl(config),
    );
    _serverBaseUrlController = TextEditingController(
      text: config?.serverBaseUrl ?? '',
    );
    _authHeaderPrefixController = TextEditingController(
      text: config?.authHeaderPrefix ?? 'Bearer',
    );
    _serverUsernameController = TextEditingController(
      text: config?.serverUsername ?? config?.owner ?? '',
    );
    _ownerController = TextEditingController(text: config?.owner ?? '');
    _repoController = TextEditingController(text: config?.repo ?? '');
    _branchController = TextEditingController(text: config?.branch ?? 'main');
    _commitNameController = TextEditingController(
      text: config?.commitName ?? '症状日记',
    );
    _commitEmailController = TextEditingController(
      text: config?.commitEmail ?? 'symptom-diary@example.com',
    );
    _serverPasswordController = TextEditingController();
    _pskController = TextEditingController();
  }

  @override
  void dispose() {
    _repositoryUrlController.dispose();
    _serverBaseUrlController.dispose();
    _authHeaderPrefixController.dispose();
    _serverUsernameController.dispose();
    _ownerController.dispose();
    _repoController.dispose();
    _branchController.dispose();
    _commitNameController.dispose();
    _commitEmailController.dispose();
    _serverPasswordController.dispose();
    _pskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('服务器设置')),
      body: Stack(
        children: [
          const _SettingsBackdrop(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _Card(
                    title: '同步说明',
                    subtitle: '仓库里保存的是加密事件流。公开仓库也只能看到密文，拿不到 PSK 无法解密。',
                    child: Text(
                      '首次保存后会自动初始化远端密钥包装信息。以后每次保存记录，应用都会尝试立刻上传改动。',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF665E54),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Card(
                    title: '仓库',
                    subtitle: '支持直接粘贴 Git 仓库地址，也支持手填 owner/repo。',
                    child: Column(
                      children: [
                        DropdownButtonFormField<SyncProvider>(
                          initialValue: _provider,
                          items: SyncProvider.values
                              .map(
                                (provider) => DropdownMenuItem(
                                  value: provider,
                                  child: Text(provider.label),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setState(() {
                              _provider = value;
                            });
                          },
                          decoration: const InputDecoration(labelText: '服务类型'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _repositoryUrlController,
                          decoration: const InputDecoration(
                            labelText: '仓库 Git 地址（可选）',
                            hintText:
                                '例如：https://git.example.com/yourname/diary.git',
                          ),
                        ),
                        if (_provider == SyncProvider.gitea ||
                            _provider == SyncProvider.custom) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _serverBaseUrlController,
                            decoration: InputDecoration(
                              labelText: _provider == SyncProvider.gitea
                                  ? 'Gitea 地址'
                                  : '自定义 API 基地址',
                              hintText: _provider == SyncProvider.gitea
                                  ? '例如：https://git.example.com'
                                  : '例如：https://example.com/api/v1',
                            ),
                            validator: (value) {
                              if (_provider == SyncProvider.gitea &&
                                  _repositoryUrlController.text
                                      .trim()
                                      .isNotEmpty) {
                                return null;
                              }
                              if ((_provider == SyncProvider.gitea ||
                                      _provider == SyncProvider.custom) &&
                                  (value == null || value.trim().isEmpty)) {
                                return _provider == SyncProvider.gitea
                                    ? '请填写 Gitea 地址'
                                    : '请填写自定义 API 基地址';
                              }
                              return null;
                            },
                          ),
                        ],
                        if (_provider == SyncProvider.custom) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _authHeaderPrefixController,
                            decoration: const InputDecoration(
                              labelText: '认证头前缀',
                              hintText: '例如：Bearer / token',
                            ),
                            validator: _requiredValidator('请填写认证头前缀'),
                          ),
                        ],
                        if (_provider == SyncProvider.gitea) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _serverUsernameController,
                            decoration: const InputDecoration(
                              labelText: '登录用户名',
                              hintText: '留空则默认用 owner',
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _ownerController,
                          decoration: const InputDecoration(
                            labelText: '仓库所有者',
                            hintText: '例如：yourname',
                          ),
                          validator: (value) {
                            if (_repositoryUrlController.text
                                .trim()
                                .isNotEmpty) {
                              return null;
                            }
                            return _requiredValidator('请填写仓库所有者')(value);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _repoController,
                          decoration: const InputDecoration(
                            labelText: '仓库名',
                            hintText: '例如：symptom-diary-data',
                          ),
                          validator: (value) {
                            if (_repositoryUrlController.text
                                .trim()
                                .isNotEmpty) {
                              return null;
                            }
                            return _requiredValidator('请填写仓库名')(value);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _branchController,
                          decoration: const InputDecoration(
                            labelText: '分支',
                            hintText: 'main',
                          ),
                          validator: _requiredValidator('请填写分支名'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Card(
                    title: '认证与加密',
                    subtitle: '服务器密码用于写仓库；PSK 只用于解密数据。',
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _serverPasswordController,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: widget.controller.hasSecrets
                                ? '服务器密码或 Token（留空则保持不变）'
                                : '服务器密码或 Token',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _pskController,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: widget.controller.hasSecrets
                                ? 'PSK（留空则保持不变）'
                                : 'PSK',
                          ),
                          validator: (value) {
                            if (!widget.controller.hasSecrets &&
                                (value == null || value.trim().length < 8)) {
                              return '首次配置时，PSK 至少 8 位';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'PSK 修改不会重新加密整库，只会重包裹数据密钥。',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF665E54),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: widget.controller.hasSyncConfigured
                                ? () => _showRotatePassphraseDialog(context)
                                : null,
                            icon: const Icon(Icons.lock_reset_rounded),
                            label: const Text('修改 PSK'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Card(
                    title: '提交身份',
                    subtitle: '用于远端 API 创建提交记录。',
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _commitNameController,
                          decoration: const InputDecoration(labelText: '显示名称'),
                          validator: _requiredValidator('请填写显示名称'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _commitEmailController,
                          decoration: const InputDecoration(labelText: '邮箱'),
                          validator: _requiredValidator('请填写邮箱'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_done_rounded),
                    label: Text(_isSaving ? '保存中...' : '保存并同步'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final parsedRepository = _repositoryUrlController.text.trim().isEmpty
        ? null
        : _parseRepositoryUrl(_repositoryUrlController.text.trim());

    final config = SyncConfig(
      provider: _provider,
      serverBaseUrl:
          (_provider == SyncProvider.gitea || _provider == SyncProvider.custom)
          ? (parsedRepository?.serverBaseUrl ??
                _serverBaseUrlController.text.trim())
          : null,
      authHeaderPrefix: _provider == SyncProvider.custom
          ? _authHeaderPrefixController.text.trim()
          : null,
      serverUsername: _provider == SyncProvider.gitea
          ? (_serverUsernameController.text.trim().isEmpty
                ? null
                : _serverUsernameController.text.trim())
          : null,
      owner: parsedRepository?.owner ?? _ownerController.text.trim(),
      repo: parsedRepository?.repo ?? _repoController.text.trim(),
      branch: _branchController.text.trim(),
      commitName: _commitNameController.text.trim(),
      commitEmail: _commitEmailController.text.trim(),
    );

    try {
      await widget.controller.saveSyncSettings(
        config: config,
        serverPassword: _serverPasswordController.text.trim().isEmpty
            ? null
            : _serverPasswordController.text.trim(),
        passphrase: _pskController.text.trim().isEmpty
            ? null
            : _pskController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(const SnackBar(content: Text('设置已保存并完成同步。')));
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      await _showCopyableError(
        context,
        title: '保存失败',
        errorText: error.toString(),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _showRotatePassphraseDialog(BuildContext context) async {
    final currentController = TextEditingController();
    final nextController = TextEditingController();
    final confirmController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    String? validationMessage;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('修改 PSK'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: currentController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '当前 PSK'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nextController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '新 PSK'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '确认新 PSK'),
                    ),
                    if (validationMessage != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          validationMessage!,
                          style: const TextStyle(color: Color(0xFFAE3F2F)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () async {
                    final current = currentController.text.trim();
                    final next = nextController.text.trim();
                    final confirm = confirmController.text.trim();
                    if (current.isEmpty) {
                      setState(() {
                        validationMessage = '请填写当前 PSK。';
                      });
                      return;
                    }
                    if (next.length < 8) {
                      setState(() {
                        validationMessage = '新 PSK 至少 8 位。';
                      });
                      return;
                    }
                    if (next != confirm) {
                      setState(() {
                        validationMessage = '两次新 PSK 不一致。';
                      });
                      return;
                    }

                    try {
                      await widget.controller.rotatePassphrase(
                        currentPassphrase: current,
                        newPassphrase: next,
                      );
                      if (!context.mounted) {
                        return;
                      }
                      messenger.showSnackBar(
                        const SnackBar(content: Text('PSK 已更新。')),
                      );
                      Navigator.of(dialogContext).pop();
                    } catch (error) {
                      if (!context.mounted) {
                        return;
                      }
                      await _showCopyableError(
                        context,
                        title: '修改失败',
                        errorText: error.toString(),
                      );
                    }
                  },
                  child: const Text('确认修改'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  FormFieldValidator<String> _requiredValidator(String message) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return message;
      }
      return null;
    };
  }

  String _buildRepositoryUrl(SyncConfig? config) {
    if (config == null) {
      return '';
    }
    return switch (config.provider) {
      SyncProvider.github =>
        'https://github.com/${config.owner}/${config.repo}.git',
      SyncProvider.gitea =>
        '${config.serverBaseUrl}/${config.owner}/${config.repo}.git',
      SyncProvider.custom => '',
    };
  }

  _ParsedRepositoryUrl _parseRepositoryUrl(String raw) {
    final uri = Uri.parse(raw);
    final segments = uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (!uri.hasScheme || segments.length < 2) {
      throw Exception('仓库地址格式不正确，请使用 http(s)://host/owner/repo.git');
    }

    final owner = segments[segments.length - 2];
    var repo = segments.last;
    if (repo.endsWith('.git')) {
      repo = repo.substring(0, repo.length - 4);
    }
    final prefixSegments = segments.sublist(0, segments.length - 2);
    final prefix = prefixSegments.isEmpty ? '' : '/${prefixSegments.join('/')}';

    return _ParsedRepositoryUrl(
      serverBaseUrl: '${uri.scheme}://${uri.authority}$prefix',
      owner: owner,
      repo: repo,
    );
  }

  Future<void> _showCopyableError(
    BuildContext context, {
    required String title,
    required String errorText,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(width: 520, child: SelectableText(errorText)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: errorText));
                if (!context.mounted) {
                  return;
                }
                messenger.showSnackBar(
                  const SnackBar(content: Text('错误信息已复制。')),
                );
                Navigator.of(dialogContext).pop();
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('复制错误'),
            ),
          ],
        );
      },
    );
  }
}

class _ParsedRepositoryUrl {
  const _ParsedRepositoryUrl({
    required this.serverBaseUrl,
    required this.owner,
    required this.repo,
  });

  final String serverBaseUrl;
  final String owner;
  final String repo;
}

class _SettingsBackdrop extends StatelessWidget {
  const _SettingsBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4EAD8), Color(0xFFF7F1E8)],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: -20,
            right: -20,
            child: _Blob(
              size: 180,
              colors: [Color(0xFFFFDCCB), Color(0x00FFDCCB)],
            ),
          ),
          Positioned(
            top: 200,
            left: -40,
            child: _Blob(
              size: 200,
              colors: [Color(0xFFCDE6E1), Color(0x00CDE6E1)],
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.colors});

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

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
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
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: const Color(0xFF665E54)),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
