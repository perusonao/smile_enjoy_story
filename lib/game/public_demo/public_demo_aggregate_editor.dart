part of 'public_demo_aggregate.dart';

/// 社員エディット（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）の操作.
///
/// - 名前・顔・性格はお金も行動もかからず、いつでも何度でも変えられる.
/// - 能力は1人1回、[PublicDemoEditorBudget.total] 点を8つに配る（平均的な社員と
///   同じ合計）。決めた能力は本人が作ったものなので全部分かる.
/// - 経済（お金・行動・契約）には一切触れない。ボットは使わないので、1000シード
///   の検証結果は変わらない.
extension PublicDemoEditorCommands on PublicDemoAggregate {
  /// 名前の最大文字数.
  static const int maxNameLength = 12;

  PublicDemoEditor get editor => management.editor;

  PublicDemoPersonEdit? editOf(String engineerId) => editor.of(engineerId);

  PublicDemoPersonality? personalityOf(String engineerId) =>
      editor.of(engineerId)?.personality;

  /// 顔の鍵（エディットしていなければ null＝元の絵）.
  String? faceKeyOf(String engineerId) => editor.of(engineerId)?.face;

  /// 能力を決めてある.
  bool hasAuthoredAbilities(String engineerId) =>
      editor.hasAbilities(engineerId);

  /// 画面に出すエディットの済みの人（顔・性格・能力のどれか）.
  Set<String> get editedIds => {
    for (final entry in editor.people.entries)
      if (!entry.value.isEmpty) entry.key,
  };

  /// エディットを決められない理由（決められるなら null）.
  String? editBlockReason(String engineerId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (!_isOnRoster(engineerId)) return 'この社員はいない';
    return null;
  }

  /// 名前として使える形に整える（使えなければ null）.
  static String? cleanName(String raw) {
    final name = raw.trim().replaceAll(RegExp(r'[\s\u3000]+'), ' ');
    if (name.isEmpty || name.runes.length > maxNameLength) return null;
    if (RegExp(r'[\u0000-\u001f\u007f<>]').hasMatch(name)) return null;
    return name;
  }

  PublicDemoAggregate _withEdit(
    String engineerId,
    PublicDemoPersonEdit edit, {
    required String eventText,
    PublicDemoWorkflowState? flow,
    PublicDemoManagementState? managed,
  }) {
    final m = (managed ?? management)
        .copyWith(editor: editor.withEdit(engineerId, edit))
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: engineerId,
            text: eventText,
          ),
        );
    return _copyWith(state: state.withManagement(m), workflow: flow);
  }

  /// 名前を変える. 使えない名前・同じ名前・いない人は何もしない.
  PublicDemoAggregate renameEmployee(String engineerId, String raw) {
    final name = cleanName(raw);
    if (name == null || editBlockReason(engineerId) != null) return this;
    final old = _engineerName(engineerId);
    if (old == name) return this;
    final flow = workflow.withPersonRenamed(engineerId, name);
    final m = management.withEvent(
      PublicDemoManagementEvent(
        month: state.month,
        kind: PublicDemoManagementEventKind.nurture,
        engineerId: engineerId,
        text: '$oldの名前を「$name」にした',
      ),
    );
    return _copyWith(state: state.withManagement(m), workflow: flow);
  }

  /// 顔を変える.
  PublicDemoAggregate setFace(String engineerId, String faceKey) {
    if (!PublicDemoFaceChoice.isValid(faceKey) ||
        editBlockReason(engineerId) != null ||
        faceKeyOf(engineerId) == faceKey) {
      return this;
    }
    final edit = (editOf(engineerId) ?? const PublicDemoPersonEdit()).copyWith(
      face: faceKey,
    );
    return _withEdit(
      engineerId,
      edit,
      eventText: '${_engineerName(engineerId)}の顔を変えた',
    );
  }

  /// 性格を変える（能力の配分は変わらない）.
  PublicDemoAggregate setPersonality(
    String engineerId,
    PublicDemoPersonality personality,
  ) {
    if (editBlockReason(engineerId) != null ||
        personalityOf(engineerId) == personality) {
      return this;
    }
    final edit = (editOf(engineerId) ?? const PublicDemoPersonEdit()).copyWith(
      personality: personality,
    );
    return _withEdit(
      engineerId,
      edit,
      eventText: '${_engineerName(engineerId)}の性格を「${personality.label}」にした',
    );
  }

  /// 能力を決める（1人1回）。[points] は8つの能力に0〜2点、合計
  /// [PublicDemoEditorBudget.total]。決めた能力は全部分かる.
  PublicDemoAggregate authorAbilities(
    String engineerId,
    Map<PublicDemoTrait, int> points,
  ) {
    if (editBlockReason(engineerId) != null ||
        hasAuthoredAbilities(engineerId) ||
        !PublicDemoEditorBudget.isValid(points)) {
      return this;
    }
    final bands = {
      for (final trait in PublicDemoEditorBudget.traits)
        trait: PublicDemoEditorBudget.bandOfPoints(points[trait]!),
    };
    final edit = (editOf(engineerId) ?? const PublicDemoPersonEdit()).copyWith(
      abilities: Map.unmodifiable(bands),
    );
    final known = management.withKnowledge(
      engineerId,
      (k) =>
          k.reveal(PublicDemoEditorBudget.traits, PublicDemoTraitClarity.clear),
    );
    return _withEdit(
      engineerId,
      edit,
      managed: known,
      eventText: '${_engineerName(engineerId)}の能力を決めた（8項目に8点）',
    );
  }

  /// 画面に出す性格の一言（名札の下）. 決めていなければ null.
  String? taglineOf(String engineerId) => personalityOf(engineerId)?.tagline;
}
