import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_editor.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import 'public_demo_face.dart';
import 'public_demo_images.dart';
import 'public_demo_portraits.dart';

/// 社員エディット（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）.
///
/// 名前・顔・性格・能力を自分で決める。名前・顔・性格は無料で何度でも、能力は
/// 1人1回だけ、8つの能力に [PublicDemoEditorBudget.total] 点を配る.
Future<void> showPublicDemoEditorSheet(
  BuildContext context, {
  required PublicDemoAggregate Function() read,
  required void Function(PublicDemoAggregate next) commit,
  String? engineerId,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: height > 0 ? height * 0.92 : double.infinity,
    ),
    builder: (_) => PublicDemoEditorSheet(
      read: read,
      commit: commit,
      engineerId: engineerId,
    ),
  );
}

enum _EditTab { name, face, personality, ability }

class PublicDemoEditorSheet extends StatefulWidget {
  const PublicDemoEditorSheet({
    super.key,
    required this.read,
    required this.commit,
    this.engineerId,
  });

  final PublicDemoAggregate Function() read;
  final void Function(PublicDemoAggregate next) commit;
  final String? engineerId;

  @override
  State<PublicDemoEditorSheet> createState() => _PublicDemoEditorSheetState();
}

class _PublicDemoEditorSheetState extends State<PublicDemoEditorSheet> {
  late String _id;
  _EditTab _tab = _EditTab.name;
  final _name = TextEditingController();
  Map<PublicDemoTrait, int> _draft = {};
  String? _message;

  PublicDemoAggregate get _a => widget.read();

  @override
  void initState() {
    super.initState();
    final roster = _a.workflow.engineers;
    _id = widget.engineerId ?? (roster.isEmpty ? '' : roster.first.id);
    _select(_id);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _select(String id) {
    _id = id;
    _name.text = _nameOf(id);
    // 配り直す出発点は「全部1点」。元の能力は分からないので出さない.
    _draft = {for (final t in PublicDemoEditorBudget.traits) t: 1};
    _message = null;
  }

  String _nameOf(String id) =>
      _a.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ?? '';

  void _do(PublicDemoAggregate next, [String? message]) {
    if (!identical(next, _a)) {
      widget.commit(next);
    }
    setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final roster = a.workflow.engineers;
    if (roster.isEmpty) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('エディットできる社員がいません'),
        ),
      );
    }
    final personality = a.personalityOf(_id);
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('public-demo-editor-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '社員エディット',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            _roster(roster.map((e) => e.id).toList()),
            const SizedBox(height: 8),
            _preview(a, personality),
            const SizedBox(height: 8),
            _tabs(),
            const SizedBox(height: 8),
            switch (_tab) {
              _EditTab.name => _nameTab(a),
              _EditTab.face => _faceTab(a),
              _EditTab.personality => _personalityTab(a),
              _EditTab.ability => _abilityTab(a),
            },
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _message!,
                  key: const Key('public-demo-editor-message'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('public-demo-editor-close'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('閉じる'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roster(List<String> ids) => SizedBox(
    height: 52,
    child: ListView.separated(
      key: const Key('public-demo-editor-roster'),
      scrollDirection: Axis.horizontal,
      itemCount: ids.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, i) {
        final id = ids[i];
        final selected = id == _id;
        return InkWell(
          key: Key('public-demo-editor-pick-$id'),
          onTap: () => setState(() => _select(id)),
          borderRadius: BorderRadius.circular(26),
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? const Color(0xFF1565C0) : Colors.transparent,
                width: 3,
              ),
            ),
            child: PublicDemoFace(
              personId: id,
              size: 40,
              semanticLabel: _nameOf(id),
            ),
          ),
        );
      },
    ),
  );

  Widget _preview(PublicDemoAggregate a, PublicDemoPersonality? personality) {
    final edited = a.editOf(_id);
    return Container(
      key: const Key('public-demo-editor-preview'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          PublicDemoFace(personId: _id, size: 56),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nameOf(_id),
                  key: const Key('public-demo-editor-preview-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  personality == null
                      ? '性格：まだ決めていない'
                      : '${personality.label}：${personality.tagline}',
                  key: const Key('public-demo-editor-preview-personality'),
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  edited?.hasAbilities ?? false
                      ? '能力：自分で決めた（変更できない）'
                      : '能力：まだ決めていない（1人1回）',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    Widget tab(_EditTab value, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: ChoiceChip(
          key: Key('public-demo-editor-tab-${value.name}'),
          label: SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
          ),
          labelPadding: EdgeInsets.zero,
          selected: _tab == value,
          onSelected: (_) => setState(() {
            _tab = value;
            _message = null;
          }),
        ),
      ),
    );
    return Row(
      children: [
        tab(_EditTab.name, '名前'),
        tab(_EditTab.face, '顔'),
        tab(_EditTab.personality, '性格'),
        tab(_EditTab.ability, '能力'),
      ],
    );
  }

  // ---- 名前 ----

  Widget _nameTab(PublicDemoAggregate a) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('public-demo-editor-name-field'),
        controller: _name,
        maxLength: PublicDemoEditorCommands.maxNameLength,
        decoration: const InputDecoration(
          labelText: '名前（姓と名の間は空けて）',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
      FilledButton(
        key: const Key('public-demo-editor-name-save'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () {
          final cleaned = PublicDemoEditorCommands.cleanName(_name.text);
          if (cleaned == null) {
            setState(
              () => _message =
                  '名前は1〜${PublicDemoEditorCommands.maxNameLength}文字で入れてください',
            );
            return;
          }
          final next = a.renameEmployee(_id, _name.text);
          _do(next, identical(next, a) ? '名前は変わりません' : '名前を「$cleaned」にしました');
          _name.text = cleaned;
        },
        child: const Text('この名前にする'),
      ),
    ],
  );

  // ---- 顔 ----

  Widget _faceTab(PublicDemoAggregate a) {
    final current = a.faceKeyOf(_id);
    return Wrap(
      key: const Key('public-demo-editor-faces'),
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in PublicDemoFaceChoice.keys)
          InkWell(
            key: Key('public-demo-editor-face-$key'),
            onTap: () => _do(a.setFace(_id, key), '顔を変えました'),
            borderRadius: BorderRadius.circular(30),
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: current == key
                      ? const Color(0xFF1565C0)
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: _FaceOption(asset: PublicDemoPortraits.faceAssets[key]!),
            ),
          ),
      ],
    );
  }

  // ---- 性格 ----

  Widget _personalityTab(PublicDemoAggregate a) {
    final current = a.personalityOf(_id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in PublicDemoPersonality.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: OutlinedButton(
              key: Key('public-demo-editor-personality-${p.name}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                alignment: Alignment.centerLeft,
                backgroundColor: current == p ? const Color(0xFFE3F2FD) : null,
              ),
              onPressed: () =>
                  _do(a.setPersonality(_id, p), '性格を「${p.label}」にしました'),
              child: Text(
                '${p.label}　${p.tagline}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
        const Text(
          '性格は名札の一言と観戦の台詞に出る。能力は「能力」タブで決める。',
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ],
    );
  }

  // ---- 能力 ----

  Widget _abilityTab(PublicDemoAggregate a) {
    if (a.hasAuthoredAbilities(_id)) {
      final traits = a.traitsOf(_id);
      return Column(
        key: const Key('public-demo-editor-ability-done'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'この人の能力は決めてあります（1人1回）。伸ばすなら育成で。',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 4),
          for (final t in PublicDemoEditorBudget.traits)
            Text(
              '${t.label}：${traits.bandOf(t).label}',
              style: const TextStyle(fontSize: 12),
            ),
        ],
      );
    }
    final remaining =
        PublicDemoEditorBudget.total - PublicDemoEditorBudget.sum(_draft);
    return Column(
      key: const Key('public-demo-editor-ability'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '8つの能力に${PublicDemoEditorBudget.total}点を配る（各0〜2点: 低・中・高）。'
          '決めたら変えられない。',
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              '残り $remaining 点',
              key: const Key('public-demo-editor-remaining'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            TextButton(
              key: const Key('public-demo-editor-preset'),
              onPressed: () => setState(() {
                _draft = {
                  ...(a.personalityOf(_id) ?? PublicDemoPersonality.steady)
                      .preset,
                };
              }),
              child: Text(
                '${(a.personalityOf(_id) ?? PublicDemoPersonality.steady).label}の配分',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        for (final t in PublicDemoEditorBudget.traits)
          _abilityRow(t, remaining),
        const SizedBox(height: 4),
        FilledButton(
          key: const Key('public-demo-editor-ability-save'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: remaining == 0 ? () => _confirmAbilities(a) : null,
          child: Text(remaining == 0 ? 'この能力で決める' : 'あと$remaining点配る'),
        ),
      ],
    );
  }

  Widget _abilityRow(PublicDemoTrait t, int remaining) {
    final value = _draft[t] ?? 0;
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(t.label, style: const TextStyle(fontSize: 13)),
          ),
          IconButton(
            key: Key('public-demo-editor-minus-${t.name}'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value > 0
                ? () => setState(() => _draft = {..._draft, t: value - 1})
                : null,
          ),
          SizedBox(
            width: 44,
            child: Text(
              PublicDemoEditorBudget.bandOfPoints(value).label,
              key: Key('public-demo-editor-value-${t.name}'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            key: Key('public-demo-editor-plus-${t.name}'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline),
            onPressed:
                value < PublicDemoEditorBudget.maxPerTrait && remaining > 0
                ? () => setState(() => _draft = {..._draft, t: value + 1})
                : null,
          ),
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < PublicDemoEditorBudget.maxPerTrait; i++)
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: const EdgeInsets.only(left: 2),
                      color: i < value
                          ? const Color(0xFF1565C0)
                          : const Color(0xFFCFD8DC),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAbilities(PublicDemoAggregate a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('この能力で決めますか？'),
        content: const Text('能力の配分は1人1回だけ。決めたあとは変えられません。'),
        actions: [
          TextButton(
            key: const Key('public-demo-editor-ability-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-editor-ability-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('決める'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _do(a.authorAbilities(_id, _draft), '能力を決めました');
  }
}

class _FaceOption extends StatelessWidget {
  const _FaceOption({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    return ClipOval(
      child: Image(
        image: PublicDemoImages.face(asset, size: 46, devicePixelRatio: ratio),
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const Icon(Icons.person, size: 32),
      ),
    );
  }
}
