import '../../domain/domain.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_workflow_state.dart';

/// 入社前の提案の1件分: 単価・人件費・見込み粗利と、本人の経験・点.
class PublicDemoPreEntryOffer {
  const PublicDemoPreEntryOffer({
    required this.projectId,
    required this.language,
    required this.requiredYears,
    required this.languageMonths,
    required this.monthlyRate,
    required this.laborCost,
    required this.rawScore,
  });

  final String projectId;
  final ProgrammingLanguage language;
  final int requiredYears;

  /// 案件の技術の実際の経験（月）.
  final int languageMonths;
  final int monthlyRate;

  /// 月の人件費（給与×1.15）.
  final int laborCost;
  final int rawScore;

  /// 見込み粗利（月）. 負なら赤字.
  int get margin => monthlyRate - laborCost;

  bool get unexperienced => languageMonths <= 0;

  /// 面談で判定する点.
  int get score => PublicDemoApplicant.preEntryScoreFor(
    salesSkillFit: rawScore,
    unexperienced: unexperienced,
    projectId: projectId,
  );

  /// 未経験のため、単価の高い案件では点にかかわらず通らない.
  bool get blockedByBand => PublicDemoApplicant.preEntryBandBlocks(
    unexperienced: unexperienced,
    projectId: projectId,
  );

  /// 入社前の面談は点で決まる: この案件で受かるか.
  bool get passes => score >= PublicDemoWorkflowState.preEntryPassScore;
}
