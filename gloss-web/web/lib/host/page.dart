import 'dart:js_interop';

import 'package:gloss_editor/host/editor_host.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/services/server/page_activity.dart';
import 'package:web/web.dart' as web;

final class BrowserPage implements HostPage {
  /// Follows from the start whether the tab is hidden, ahead of every
  /// listener that acts on it.
  BrowserPage() {
    void note() => PageActivity.hidden = _hidden;
    note();
    _listen(web.document, 'visibilitychange', note);
  }

  static const String _darkQuery = '(prefers-color-scheme: dark)';
  static const String _calmQuery = '(prefers-reduced-motion: reduce)';

  static bool get _hidden => web.document.visibilityState == 'hidden';

  static void Function() _listen(
    web.EventTarget target,
    String event,
    void Function() listener,
  ) {
    final JSFunction heard = ((web.Event _) => listener()).toJS;
    target.addEventListener(event, heard);
    return () => target.removeEventListener(event, heard);
  }

  static void Function() _all(List<void Function()> ends) => () {
    for (final void Function() end in ends) {
      end();
    }
  };

  @override
  String get origin => web.window.origin;

  @override
  bool get fromDisk => web.window.location.protocol == 'file:';

  @override
  String link(String hash) {
    final String address = web.window.location.href;
    final int at = address.indexOf('#');
    return '${at < 0 ? address : address.substring(0, at)}$hash';
  }

  @override
  String get userAgent => web.window.navigator.userAgent;

  @override
  List<String> get languages {
    final List<String> languages = web.window.navigator.languages.toDart
        .map((JSString language) => language.toDart)
        .where((String language) => language.isNotEmpty)
        .toList(growable: false);
    if (languages.isNotEmpty) return languages;
    final String only = web.window.navigator.language;
    return only.isEmpty ? const <String>[] : <String>[only];
  }

  @override
  int get now => DateTime.now().millisecondsSinceEpoch;

  @override
  bool get prefersDark => web.window.matchMedia(_darkQuery).matches;

  @override
  bool get reducesMotion => web.window.matchMedia(_calmQuery).matches;

  @override
  void Function() onPreference(void Function() listener) =>
      _all(<void Function()>[
        for (final String query in const <String>[_darkQuery, _calmQuery])
          _listen(web.window.matchMedia(query), 'change', listener),
      ]);

  @override
  void Function() onExit(void Function() listener) => _all(<void Function()>[
    _listen(web.window, 'pagehide', listener),
    _listen(web.document, 'visibilitychange', () {
      if (_hidden) listener();
    }),
  ]);

  @override
  void Function() onClose(void Function() listener) =>
      _listen(web.window, 'pagehide', listener);

  @override
  void Function() onWake(void Function() listener) => _all(<void Function()>[
    _listen(web.window, 'online', listener),
    _listen(web.document, 'visibilitychange', () {
      if (!_hidden) listener();
    }),
  ]);

  @override
  set title(String title) => web.document.title = title;

  @override
  void stamp({
    required HuiLocale locale,
    required String title,
    required String description,
    required String manifestPath,
    required bool dark,
  }) {
    final web.Element root = web.document.documentElement!;
    root
      ..setAttribute('lang', locale.htmlLanguage)
      ..setAttribute('dir', locale.rightToLeft ? 'rtl' : 'ltr')
      ..classList.toggle('dark', dark);
    _set('meta[name="description"]', 'content', description);
    _set('meta[property="og:title"]', 'content', title);
    _set('meta[property="og:description"]', 'content', description);
    _set('link[rel="manifest"]', 'href', manifestPath);
    // The rule in page.css is the only place that knows the two grounds.
    _set(
      'meta[name="theme-color"]',
      'content',
      web.window.getComputedStyle(root).getPropertyValue('--ground').trim(),
    );
  }

  static void _set(String selector, String attribute, String value) =>
      web.document.querySelector(selector)?.setAttribute(attribute, value);

  @override
  void reload() => web.window.location.reload();
}
