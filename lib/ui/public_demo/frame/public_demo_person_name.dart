import 'package:flutter/material.dart';

/// 1行で出す人名。長い名前（外国籍の「姓 名」など）は「…」で欠かさず、
/// 入らないときだけ縮めて全部見せる.
class PublicDemoPersonName extends StatelessWidget {
  const PublicDemoPersonName(
    this.name, {
    super.key,
    this.textKey,
    this.style,
    this.textAlign,
    this.alignment = Alignment.centerLeft,
  });

  final String name;

  /// 名前の [Text] に付けるキー.
  final Key? textKey;
  final TextStyle? style;
  final TextAlign? textAlign;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      name,
      key: textKey,
      maxLines: 1,
      softWrap: false,
      textAlign: textAlign,
      style: style,
    ),
  );
}
