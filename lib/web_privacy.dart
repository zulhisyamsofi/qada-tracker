import 'dart:js_interop';

@JS('window.open')
external void _open(JSString url, JSString target, JSString features);

void openWebPrivacy(bool malay) {
  final page = Uri.base.resolve(
    malay ? 'privacy.html#bahasa-melayu' : 'privacy.html',
  );
  _open(page.toString().toJS, '_blank'.toJS, 'noopener,noreferrer'.toJS);
}
