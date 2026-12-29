import '../../game/public_demo/public_demo_annual_income.dart';
import '../../game/public_demo/public_demo_exact_man.dart';
import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_recruitment.dart';
import '../../game/public_demo/public_demo_salary_offer.dart';
import 'frame/public_demo_slot_sheet.dart';

/// Lets the player choose the salary offered after a successful interview.
class PublicDemoSalaryOfferDialog extends StatelessWidget {
  const PublicDemoSalaryOfferDialog({
    super.key,
    required this.applicant,
    this.slotWarns = false,
    this.slotLines = const [],
  });

  final PublicDemoApplicant applicant;

  /// 取引先枠の見込み（`hireSlotForecast`）.
  final bool slotWarns;
  final List<String> slotLines;

  List<int> get _choices => <int>{
    applicant.requestedMonthlySalary - 40000,
    applicant.requestedMonthlySalary,
    applicant.requestedMonthlySalary + 40000,
  }.where((salary) => salary > 0).toList()..sort();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('給与を提示'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${applicant.name}さんの希望'),
        const SizedBox(height: 4),
        Text(
          PublicDemoAnnualIncome.requestedLabel(applicant.requestedMonthlySalary),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        const Text('提示する月給を選んでください。給与は承諾だけでなく、入社後の満足度や会社への信頼にも影響します。'),
        if (slotLines.isNotEmpty) ...[
          const SizedBox(height: 8),
          PublicDemoHireSlotNote(warns: slotWarns, lines: slotLines),
        ],
      ],
    ),
    actions: [
      for (final salary in _choices)
        FilledButton.tonal(
          key: Key('public-demo-salary-offer-$salary'),
          onPressed: () => Navigator.of(context).pop(
            PublicDemoSalaryOfferEvaluator.evaluate(
              applicant: applicant,
              offeredMonthlySalary: salary,
            ),
          ),
          child: Text(publicDemoExactManYen(salary)),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('戻る'),
      ),
    ],
  );
}
