import 'programming_language.dart';
import 'sales_profile.dart';

/// One real-world project engagement in an engineer's actual career history.
///
/// This is deliberately separate from SkillSheet: career history records the
/// facts, while SkillSheet records the sales-facing representation of them.
class CareerHistoryEntry {
  final String id;
  final String projectName;
  final int experienceMonths;
  final List<ProgrammingLanguage> languages;
  final List<String> technologies;
  final List<String> processes;
  final String role;
  final int teamSize;
  final Industry? industry;
  final int? startWeek;
  final int? endWeek;
  final String? clientNameSnapshot;
  final String summary;

  /// 公開版（Owner決定 2026-12-20）: スキルシートの案件履歴に出す、その案件の
  /// 単価（円/月）・終わった月（内部月）・勤務形態（`onsite`/`hybrid`/
  /// `remote`）・契約の終わり方・盛って出した案件か. 古いセーブには無いので
  /// すべて省略可（無ければ画面は出せる項目だけ出す）.
  final int? monthlyRate;
  final int? endMonth;
  final String? workStyle;
  final String? endReason;
  final bool padded;

  const CareerHistoryEntry({
    required this.id,
    required this.projectName,
    required this.experienceMonths,
    this.languages = const [],
    this.technologies = const [],
    this.processes = const [],
    this.role = '',
    this.teamSize = 0,
    this.industry,
    this.startWeek,
    this.endWeek,
    this.clientNameSnapshot,
    this.summary = '',
    this.monthlyRate,
    this.endMonth,
    this.workStyle,
    this.endReason,
    this.padded = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'projectName': projectName,
    'experienceMonths': experienceMonths,
    'languages': languages.map((e) => e.jsonValue).toList(),
    'technologies': technologies,
    'processes': processes,
    'role': role,
    'teamSize': teamSize,
    'industry': industry?.name,
    'startWeek': startWeek,
    'endWeek': endWeek,
    'clientNameSnapshot': clientNameSnapshot,
    'summary': summary,
    if (monthlyRate != null) 'monthlyRate': monthlyRate,
    if (endMonth != null) 'endMonth': endMonth,
    if (workStyle != null) 'workStyle': workStyle,
    if (endReason != null) 'endReason': endReason,
    if (padded) 'padded': true,
  };

  factory CareerHistoryEntry.fromJson(Map<String, dynamic> json) =>
      CareerHistoryEntry(
        id: json['id'] as String,
        projectName: json['projectName'] as String,
        experienceMonths: json['experienceMonths'] as int,
        languages: (json['languages'] as List? ?? const [])
            .map((e) => ProgrammingLanguage.fromJson(e as String))
            .toList(),
        technologies: (json['technologies'] as List? ?? const []).cast<String>(),
        processes: (json['processes'] as List? ?? const []).cast<String>(),
        role: json['role'] as String? ?? '',
        teamSize: json['teamSize'] as int? ?? 0,
        industry: _industryFromJson(json['industry'] as String?),
        startWeek: json['startWeek'] as int?,
        endWeek: json['endWeek'] as int?,
        clientNameSnapshot: json['clientNameSnapshot'] as String?,
        summary: json['summary'] as String? ?? '',
        monthlyRate: json['monthlyRate'] is int
            ? json['monthlyRate'] as int
            : null,
        endMonth: json['endMonth'] is int ? json['endMonth'] as int : null,
        workStyle: json['workStyle'] is String
            ? json['workStyle'] as String
            : null,
        endReason: json['endReason'] is String
            ? json['endReason'] as String
            : null,
        padded: json['padded'] == true,
      );
}

Industry? _industryFromJson(String? value) {
  if (value == null) return null;
  return Industry.values.firstWhere(
    (industry) => industry.name == value,
    orElse: () => Industry.other,
  );
}
