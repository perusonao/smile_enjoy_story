import '../../game/public_demo/public_demo_play_mode.dart';

/// [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
///
/// 体験版の「1年（3月決算）まで」を、プレイヤーが先に読める一文. 判定は
/// [PublicDemoPlayMode.canContinueAfterYearEnd] と同じもの（体験版で、年度末
/// から先へ進めないとき）なので、年度末の挙動（「○年目へ進む」が出ない）と
/// 食い違わない. 制限のない遊び方では null.
String? publicDemoTrialLimitNotice(PublicDemoPlayMode mode) =>
    mode.isTrial && !mode.canContinueAfterYearEnd
    ? '体験版は1年（4月〜翌年3月の決算）までです。2年目へは進めません。'
    : null;
