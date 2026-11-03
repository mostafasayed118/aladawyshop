// Generic screenshot driver helpers for Flutter apps.
// Copied into the app as tool/screenshots/shots.dart — app-agnostic, do not edit per app.
//
// The app-specific entrypoint (tool/screenshots/shots_main.dart) must:
//   1. wrap the app root in [ShotsRoot] (fresh widget tree + fresh state per [open]);
//   2. give MaterialApp `navigatorKey: Shots.navigatorKey` (or set Shots.navigatorKey
//      to the app's own key) and an inert initial route (e.g. '/__blank');
//   3. call [Shots.run] with the scenario script.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _mock = String.fromEnvironment(
  'MOCK_API',
  defaultValue: 'http://127.0.0.1:8787',
);
const _only = String.fromEnvironment('ONLY');

class Shots {
  static GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Override for router-based apps (GoRouter etc.): navigate to [route] replacing the stack.
  static Future<void> Function(String route, Object? args)? navigate;

  static _ShotsRootState? _root;
  static int _n = 0;
  static String _group = '';
  static String _prefix = '';
  static bool _skip = false;

  /// Runs [script] after the first frame. Logs `SHOTS: DONE` at the end (run.sh waits for it).
  static void run(Future<void> Function() script) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      runZonedGuarded(
        () async {
          await wait(1.5);
          log('start');
          await script();
          log('DONE');
        },
        (e, st) {
          log('ERR $e\n$st');
          log('DONE');
        },
      );
    });
  }
}

/// Rebuilds its subtree with a new key on every [open], so blocs/providers created
/// inside start fresh. Put state providers *inside* the builder.
class ShotsRoot extends StatefulWidget {
  const ShotsRoot({super.key, required this.builder});
  final WidgetBuilder builder;
  @override
  State<ShotsRoot> createState() => _ShotsRootState();
}

class _ShotsRootState extends State<ShotsRoot> {
  Key _key = UniqueKey();

  @override
  void initState() {
    super.initState();
    Shots._root = this;
  }

  void restart() => setState(() => _key = UniqueKey());

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: _key,
    child: Builder(builder: widget.builder),
  );
}

// ------------------------------------------------------------------ mock server

Future<Map<String, dynamic>> _call(
  String method,
  String path, [
  Object? body,
]) async {
  final c = HttpClient();
  try {
    final req = await c.openUrl(method, Uri.parse('$_mock$path'));
    req.headers.contentType = ContentType.json;
    // Always send Content-Length: the mock server reads exactly that many bytes.
    final bytes = utf8.encode(body == null ? '' : jsonEncode(body));
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    final s = await res.transform(utf8.decoder).join();
    return s.isEmpty ? {} : jsonDecode(s) as Map<String, dynamic>;
  } finally {
    c.close();
  }
}

void log(String m) {
  // ignore: avoid_print
  print('SHOTS: $m');
  _call('POST', '/__log', {'m': m}).ignore();
}

/// Next frame, but never hang: a backgrounded/locked app produces no frames.
Future<void> _frame() async {
  try {
    await WidgetsBinding.instance.endOfFrame.timeout(
      const Duration(seconds: 3),
    );
  } on TimeoutException {
    log('no frame for 3 s — is the app in the background / screen locked?');
  }
}

Future<void> wait([double s = 1]) =>
    Future.delayed(Duration(milliseconds: (s * 1000).round()));

/// Resets mock fixtures and applies [patch] (see mock_server.py for keys).
Future<void> scenario(String name, [Map<String, dynamic> patch = const {}]) =>
    _call('POST', '/__scenario', {'name': name, 'patch': patch});

/// Starts a group of shots. Files are named `<group>__<NNN>_<prefix><name>.png`.
void group(String g, {String prefix = ''}) {
  Shots._group = g;
  Shots._prefix = prefix;
}

/// True when [g] is selected via --dart-define=ONLY=a,b (or ONLY is empty).
bool want(String g) => _only.isEmpty || _only.split(',').contains(g);

// ------------------------------------------------------------------ capture

/// Captures the device screen. The soft keyboard is hidden first unless [keyboard].
Future<void> shot(
  String name, {
  String desc = '',
  bool keyboard = false,
}) async {
  if (Shots._skip) {
    log('skip shot $name (previous open failed)');
    return;
  }
  Shots._n++;
  final file =
      '${Shots._group}__${Shots._n.toString().padLeft(3, '0')}_${Shots._prefix}$name'
          .replaceAll(RegExp(r'[^\w\-.]+'), '_');
  if (!keyboard) {
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await wait(0.4);
  }
  await _frame();
  await wait(0.4);
  await _call(
    'GET',
    '/__shot?name=${Uri.encodeQueryComponent(file)}&desc=${Uri.encodeQueryComponent(desc)}',
  );
  log('shot $file');
}

/// Screenshot, then scroll the largest visible vertical scrollable and keep
/// capturing (`_scrollN`) until the bottom is reached.
Future<void> shotLong(String name, {String desc = '', int max = 8}) async {
  await shot(name, desc: desc);
  for (var i = 1; i < max; i++) {
    final s = _mainScrollable();
    if (s == null) return;
    final pos = s.position;
    // Stop when what is left would mostly repeat the previous frame.
    if (pos.maxScrollExtent - pos.pixels < pos.viewportDimension * 0.15) return;
    pos.jumpTo(
      (pos.pixels + pos.viewportDimension * 0.75).clamp(
        0.0,
        pos.maxScrollExtent,
      ),
    );
    await wait(0.8);
    await shot('${name}_scroll$i', desc: desc);
  }
}

// ------------------------------------------------------------------ navigation

BuildContext get ctx => Shots.navigatorKey.currentContext!;
NavigatorState get nav => Shots.navigatorKey.currentState!;

/// Fresh app tree, then navigate to [route] replacing the whole stack.
///
/// The navigator is reached through a GlobalKey, which Flutter *reparents* on
/// rebuild — the old route stack survives a remount — so explicit navigation
/// after the restart is required.
Future<void> open(String route, {Object? args, double settle = 3}) async {
  Shots._root?.restart();
  // The remounted navigator can still be mid-reparent for a frame or two
  // ("deactivated widget's ancestor"), so retry across frames. If it keeps
  // failing (usually an exception thrown by the previous screen), skip this
  // step's shots instead of aborting the whole run.
  for (var attempt = 0; ; attempt++) {
    await _frame();
    await wait(0.2);
    try {
      if (Shots.navigate != null) {
        await Shots.navigate!(route, args);
      } else {
        nav.pushNamedAndRemoveUntil(route, (_) => false, arguments: args);
      }
      Shots._skip = false;
      break;
    } catch (e) {
      if (attempt >= 3) {
        log('OPEN FAILED $route: $e — skipping its shots');
        Shots._skip = true;
        return;
      }
      log('open($route) retry: $e');
    }
  }
  await wait(settle);
}

/// Push a screen widget directly (for screens not registered as named routes).
Future<void> push(Widget w, {double settle = 2.5}) async {
  nav.push(MaterialPageRoute(builder: (_) => w));
  await wait(settle);
}

/// Fresh tree on a blank route, then push [w].
Future<void> openWidget(
  Widget w, {
  String blankRoute = '/__blank',
  double settle = 2.5,
}) async {
  await open(blankRoute, settle: 0.5);
  await push(w, settle: settle);
}

Future<void> back({double after = 1}) async {
  nav.maybePop();
  await wait(after);
}

// ------------------------------------------------------------------ element tree

Iterable<Element> _all() sync* {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  final stack = <Element>[root];
  while (stack.isNotEmpty) {
    final e = stack.removeLast();
    yield e;
    final kids = <Element>[];
    e.visitChildren(kids.add);
    stack.addAll(kids.reversed);
  }
}

Size get _screen {
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  return v.physicalSize / v.devicePixelRatio;
}

bool _onScreen(Element e) {
  final ro = e.renderObject;
  if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
  var hidden = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    if ((w is Offstage && w.offstage) || (w is TickerMode && !w.enabled)) {
      hidden = true;
    }
    return !hidden;
  });
  if (hidden) return false;
  final p = ro.localToGlobal(ro.size.center(Offset.zero));
  return p.dx >= 0 &&
      p.dy >= 0 &&
      p.dx <= _screen.width &&
      p.dy <= _screen.height;
}

String? _textOf(Widget w) {
  if (w is Text) return w.data ?? w.textSpan?.toPlainText();
  if (w is RichText) return w.text.toPlainText();
  if (w is EditableText) return w.controller.text;
  return null;
}

/// Last (topmost) element showing [t].
Element? findText(String t, {bool contains = false, bool visible = true}) {
  Element? last;
  for (final e in _all()) {
    if (e.widget is EditableText) continue;
    final s = _textOf(e.widget);
    if (s == null) continue;
    if ((contains ? s.contains(t) : s.trim() == t) &&
        (!visible || _onScreen(e))) {
      last = e;
    }
  }
  return last;
}

bool hasText(String t, {bool contains = true}) =>
    findText(t, contains: contains, visible: false) != null;

/// Logs all visible texts — use it to discover button labels on a new screen.
void dumpTexts([String tag = '']) {
  final out = <String>[];
  for (final e in _all()) {
    final s = _textOf(e.widget);
    if (s != null &&
        s.trim().isNotEmpty &&
        _onScreen(e) &&
        !out.contains(s.trim())) {
      out.add(s.trim());
    }
  }
  log('TEXTS[$tag]: ${out.join(' | ')}');
}

// ------------------------------------------------------------------ input

int _ptr = 100;

Future<void> tapAt(Offset c) async {
  final p = _ptr++;
  GestureBinding.instance.handlePointerEvent(
    PointerDownEvent(pointer: p, position: c),
  );
  await wait(0.08);
  GestureBinding.instance.handlePointerEvent(
    PointerUpEvent(pointer: p, position: c),
  );
}

/// Taps the widget showing [t], scrolling it into view first if needed.
Future<bool> tap(String t, {bool contains = false, double after = 1.5}) async {
  var e = findText(t, contains: contains);
  if (e == null) {
    final hidden = findText(t, contains: contains, visible: false);
    if (hidden != null) {
      try {
        await Scrollable.ensureVisible(hidden, alignment: 0.5);
        await wait(0.5);
      } catch (_) {}
      e = findText(t, contains: contains);
    }
  }
  if (e == null) {
    log('tap: not found "$t"');
    return false;
  }
  final ro = e.renderObject! as RenderBox;
  await tapAt(ro.localToGlobal(ro.size.center(Offset.zero)));
  await wait(after);
  return true;
}

/// Types [v] char by char into the [index]-th visible text field, running the
/// field's input formatters (masks) and onChanged like a real keyboard would.
Future<void> type(String v, {int index = 0}) async {
  final fields = [
    for (final e in _all())
      if (e.widget is EditableText && _onScreen(e)) e.widget as EditableText,
  ];
  if (fields.length <= index) {
    log('type: no field #$index');
    return;
  }
  final et = fields[index];
  var cur = et.controller.value;
  for (final ch in v.split('')) {
    final t = cur.text + ch;
    var next = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
    for (final f in et.inputFormatters ?? const <TextInputFormatter>[]) {
      next = f.formatEditUpdate(cur, next);
    }
    et.controller.value = next;
    et.onChanged?.call(next.text);
    cur = next;
    await wait(0.03);
  }
}

// ------------------------------------------------------------------ scrolling

ScrollableState? _mainScrollable() {
  ScrollableState? best;
  var bestH = 0.0;
  for (final e in _all()) {
    if (e is! StatefulElement || e.state is! ScrollableState || !_onScreen(e)) {
      continue;
    }
    final s = e.state as ScrollableState;
    final p = s.position;
    if (p.axis != Axis.vertical ||
        !p.hasContentDimensions ||
        p.maxScrollExtent <= 0) {
      continue;
    }
    if (p.viewportDimension >= bestH) {
      bestH = p.viewportDimension;
      best = s;
    }
  }
  return best;
}

Future<void> scrollTop() async {
  _mainScrollable()?.position.jumpTo(0);
  await wait(0.5);
}
