/// 外部ページを新しいタブで開く. ブラウザ以外（アプリ・`flutter test`）では
/// 何もしない（アプリ版への導線はブラウザ体験版にしか出ない）.
library;

export 'external_link_stub.dart'
    if (dart.library.js_interop) 'external_link_web.dart';
