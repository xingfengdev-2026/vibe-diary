import 'package:flutter/material.dart';

import '../models/intensity.dart';
import '../models/symptom_entry.dart';
import '../services/journal_controller.dart';
import '../utils/formatters.dart';
import 'intensity_style.dart';

class EntryEditorScreen extends StatefulWidget {
  const EntryEditorScreen({
    super.key,
    required this.controller,
    this.existingEntry,
  });

  final JournalController controller;
  final SymptomEntry? existingEntry;

  @override
  State<EntryEditorScreen> createState() => _EntryEditorScreenState();
}

class _EntryEditorScreenState extends State<EntryEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _bodyAreaController;
  late final TextEditingController _symptomController;
  late final TextEditingController _accompanyingSymptomsController;
  late final TextEditingController _placeController;
  late final TextEditingController _notesController;

  late DateTime _startAt;
  DateTime? _endAt;
  late int _intensity;
  bool _isSaving = false;

  static const _defaultBodyAreaSuggestions = [
    '头部',
    '眼睛',
    '咽喉',
    '肩颈',
    '胸口',
    '胃部',
    '腹部',
    '腰背',
  ];

  static const _defaultSymptomSuggestions = [
    '隐痛',
    '刺痛',
    '酸胀',
    '灼热',
    '恶心',
    '头晕',
  ];

  @override
  void initState() {
    super.initState();
    final entry = widget.existingEntry;
    final now = DateTime.now();
    _startAt = entry?.startAt ?? now.subtract(const Duration(minutes: 30));
    _endAt = entry?.endAt;
    _intensity = entry?.intensity ?? 5;
    _bodyAreaController = TextEditingController(text: entry?.bodyArea ?? '');
    _symptomController = TextEditingController(text: entry?.symptom ?? '');
    _accompanyingSymptomsController = TextEditingController(
      text: entry?.accompanyingSymptoms ?? '',
    );
    _placeController = TextEditingController(text: entry?.place ?? '');
    _notesController = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    _bodyAreaController.dispose();
    _symptomController.dispose();
    _accompanyingSymptomsController.dispose();
    _placeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.existingEntry != null;
  bool get _isOngoing => _endAt == null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑记录' : '新增记录'),
      ),
      body: Stack(
        children: [
          const _EditorBackdrop(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _SectionCard(
                    title: '发生时间',
                    subtitle: '结束时间不确定时，可以先标记为进行中。',
                    child: Column(
                      children: [
                        _DateTimeField(
                          label: '开始',
                          value: formatDateTime(_startAt),
                          onTap: () => _pickDateTime(isStart: true),
                        ),
                        const SizedBox(height: 12),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _isOngoing,
                          title: const Text('还没结束'),
                          subtitle: const Text('适合正在发生或结束时间不确定的情况'),
                          onChanged: (value) {
                            setState(() {
                              _endAt =
                                  value ? null : _startAt.add(const Duration(minutes: 30));
                            });
                          },
                        ),
                        if (!_isOngoing) ...[
                          const SizedBox(height: 12),
                          _DateTimeField(
                            label: '结束',
                            value: formatDateTime(_endAt!),
                            onTap: () => _pickDateTime(isStart: false),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '本次持续 ${formatDuration(_endAt!.difference(_startAt))}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: const Color(0xFF665E54)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: '症状信息',
                    subtitle: '部位、症状、强度和伴随症状都可以快速回填。',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _bodyAreaController,
                          decoration: const InputDecoration(
                            labelText: '不舒服部位',
                            hintText: '例如：胃部、头部、肩颈',
                          ),
                          validator: _requiredValidator('请填写不舒服的部位'),
                        ),
                        const SizedBox(height: 10),
                        _SuggestionWrap(
                          values: _mergeSuggestions(
                            widget.controller.suggestionsFor(SuggestionField.bodyArea),
                            _defaultBodyAreaSuggestions,
                          ),
                          onTap: (value) => _bodyAreaController.text = value,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _symptomController,
                          decoration: const InputDecoration(
                            labelText: '症状描述',
                            hintText: '例如：隐痛、刺痛、酸胀、发热',
                          ),
                          validator: _requiredValidator('请填写症状描述'),
                        ),
                        const SizedBox(height: 10),
                        _SuggestionWrap(
                          values: _mergeSuggestions(
                            widget.controller.suggestionsFor(SuggestionField.symptom),
                            _defaultSymptomSuggestions,
                          ),
                          onTap: (value) => _symptomController.text = value,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _accompanyingSymptomsController,
                          decoration: const InputDecoration(
                            labelText: '伴随症状（选填）',
                            hintText: '例如：头晕、恶心、乏力',
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SuggestionWrap(
                          values: widget.controller
                              .suggestionsFor(SuggestionField.accompanyingSymptoms),
                          onTap: (value) =>
                              _accompanyingSymptomsController.text = value,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '强度',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: intensityColor(_intensity),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Lv$_intensity ${intensityLabel(_intensity)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: intensityColor(_intensity),
                                        ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _intensity.toDouble(),
                                min: minIntensity.toDouble(),
                                max: maxIntensity.toDouble(),
                                divisions: maxIntensity - minIntensity,
                                label:
                                    'Lv$_intensity ${intensityLabel(_intensity)}',
                                onChanged: (value) {
                                  setState(() {
                                    _intensity = value.round();
                                  });
                                },
                              ),
                              Text(
                                '1 表示几乎不影响，10 表示非常强烈或难忍。',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: const Color(0xFF665E54),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: '补充信息',
                    subtitle: '地点和备注也支持按历史快速填。',
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _placeController,
                          decoration: const InputDecoration(
                            labelText: '所在地点（选填）',
                            hintText: '例如：公司、地铁、家里',
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SuggestionWrap(
                          values: widget.controller
                              .suggestionsFor(SuggestionField.place),
                          onTap: (value) => _placeController.text = value,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _notesController,
                          minLines: 4,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: '备注（选填）',
                            hintText: '例如：饭后加重、坐久后发作、冷风刺激后更明显',
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SuggestionWrap(
                          values: widget.controller
                              .suggestionsFor(SuggestionField.notes),
                          onTap: (value) => _notesController.text = value,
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
                        : const Icon(Icons.check_rounded),
                    label: Text(_isSaving ? '保存中...' : '保存记录'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart ? _startAt : (_endAt ?? DateTime.now());
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted || pickedDate == null) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || pickedTime == null) {
      return;
    }

    final next = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    setState(() {
      if (isStart) {
        _startAt = next;
        if (_endAt != null && !_endAt!.isAfter(_startAt)) {
          _endAt = _startAt.add(const Duration(minutes: 30));
        }
      } else {
        _endAt = next;
      }
    });
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_endAt != null && !_endAt!.isAfter(_startAt)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('结束时间必须晚于开始时间。')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final existing = widget.existingEntry;
    final entry = SymptomEntry(
      id: existing?.id ?? SymptomEntry.createId(),
      bodyArea: _bodyAreaController.text.trim(),
      symptom: _symptomController.text.trim(),
      intensity: _intensity,
      startAt: _startAt,
      endAt: _endAt,
      updatedAt: DateTime.now(),
      place: _placeController.text.trim().isEmpty
          ? null
          : _placeController.text.trim(),
      accompanyingSymptoms: _accompanyingSymptomsController.text.trim().isEmpty
          ? null
          : _accompanyingSymptomsController.text.trim(),
      notes: _notesController.text.trim(),
    );

    try {
      await widget.controller.saveEntry(entry);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('保存失败：$error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  FormFieldValidator<String> _requiredValidator(String message) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return message;
      }
      return null;
    };
  }

  List<String> _mergeSuggestions(
    List<String> history,
    List<String> fallback,
  ) {
    final values = <String>[];
    for (final value in [...history, ...fallback]) {
      if (!values.contains(value)) {
        values.add(value);
      }
    }
    return values.take(8).toList(growable: false);
  }
}

class _EditorBackdrop extends StatelessWidget {
  const _EditorBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF4EBD9),
            Color(0xFFF7F1E8),
          ],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: -40,
            left: -40,
            child: _EditorBlob(
              size: 180,
              colors: [Color(0xFFCBE4E0), Color(0x00CBE4E0)],
            ),
          ),
          Positioned(
            top: 160,
            right: -30,
            child: _EditorBlob(
              size: 200,
              colors: [Color(0xFFFFDCCB), Color(0x00FFDCCB)],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorBlob extends StatelessWidget {
  const _EditorBlob({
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF665E54),
                ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _DateTimeField extends StatelessWidget {
  const _DateTimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: const Color(0xFF665E54),
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(value, style: Theme.of(context).textTheme.bodyLarge),
                  ],
                ),
              ),
              const Icon(Icons.schedule_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionWrap extends StatelessWidget {
  const _SuggestionWrap({
    required this.values,
    required this.onTap,
  });

  final List<String> values;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values
          .map(
            (value) => ActionChip(
              label: Text(value),
              onPressed: () => onTap(value),
            ),
          )
          .toList(growable: false),
    );
  }
}
