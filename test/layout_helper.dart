import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What the scenes add to titles and captions to make them long.
const longTitle = ', and everything we want to remember about it';

/// A phone or tablet, in logical pixels, with what the system takes from the screen.
class Device {
  const Device(
    this.name,
    this.size, {
    this.padding = const FakeViewPadding(top: 24, bottom: 24),
    this.text = 1,
    this.keyboard = 0,
  });
  final String name;
  final Size size;
  final FakeViewPadding padding;

  /// The system's font size setting.
  final double text;
  final double keyboard;

  void apply(WidgetTester t) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.view.padding = keyboard > 0
        ? FakeViewPadding(
            top: padding.top,
            left: padding.left,
            right: padding.right,
          )
        : padding;
    t.view.viewPadding = padding;
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }
}

const _notch = FakeViewPadding(top: 59, bottom: 34);
const _side = FakeViewPadding(left: 59, right: 59, bottom: 21);

const devices = [
  Device('small phone', Size(320, 568)),
  Device('folded phone', Size(344, 882)),
  Device('phone', Size(360, 640)),
  Device('phone, big text', Size(360, 640), text: 1.3),
  Device('phone, huge text', Size(360, 740), text: 2),
  Device('phone, keyboard', Size(360, 640), keyboard: 280),
  Device('tall phone', Size(393, 852), padding: _notch),
  Device('large phone', Size(440, 956), padding: _notch),
  Device('small landscape', Size(568, 320)),
  Device('landscape', Size(852, 393), padding: _side),
  Device('landscape, big text', Size(852, 393), padding: _side, text: 1.3),
  Device('landscape, keyboard', Size(780, 360), keyboard: 200),
  Device('small tablet', Size(600, 960)),
  Device('unfolded phone', Size(673, 841)),
  Device('tablet', Size(800, 1280)),
  Device('tablet, huge text', Size(800, 1280), text: 2),
  Device('tablet landscape', Size(1280, 800)),
  Device('large tablet', Size(1024, 1366)),
];

/// Whether [d] has something to show: the keyboard is only ever up on a page with a text field.
bool applies(Device d) =>
    d.keyboard == 0 || find.byType(EditableText).evaluate().isNotEmpty;

/// Collects "overflowed" errors while [body] runs (a test stops at the first one otherwise).
Future<List<String>> collectOverflows(Future<void> Function() body) async {
  final found = <String>[];
  final before = FlutterError.onError;
  FlutterError.onError = (d) {
    final text = d.exceptionAsString();
    if (!text.contains('overflowed')) return before?.call(d);
    final where = RegExp(r'(\w+):file:.*/lib/(.*\.dart:\d+)').firstMatch('$d');
    found.add(
      '${text.split('\n').first} ${where == null ? '' : '${where[1]} ${where[2]}'}',
    );
  };
  try {
    await body();
  } finally {
    FlutterError.onError = before;
  }
  return found;
}

class _Item {
  _Item(this.name, this.element, this.rect, this.seen, {required this.isText});
  final String name;
  final Element element;
  final Rect rect; // where it is
  final Rect seen; // the part of it that is drawn
  final bool isText;
}

bool _isControl(Widget w) => switch (w) {
  ButtonStyleButton() => true,
  IconButton() => true,
  RawChip() => true,
  TextField() => true,
  Switch() || Checkbox() => true,
  FloatingActionButton() => true,
  GestureDetector(:final onTap) => onTap != null,
  InkResponse(:final onTap) => onTap != null,
  _ => false,
};

/// Null when [e] is not drawn at all; otherwise the part of [rect] its ancestors let through.
Rect? _visible(RenderBox box, Rect rect) {
  Rect clip = rect;
  RenderObject child = box;
  for (RenderObject? r = box.parent; r != null; r = r.parent) {
    if (r is RenderOffstage && r.offstage) return null;
    if (r is RenderOpacity && r.opacity == 0) return null;
    if (r is RenderAnimatedOpacity && r.opacity.value == 0) return null;
    if (r is RenderSliverMultiBoxAdaptor || r is RenderAbstractViewport) {
      // fall through to the clip
    }
    final c = r.describeApproximatePaintClip(child);
    if (c != null) {
      clip = clip.intersect(
        MatrixUtils.transformRect(r.getTransformTo(null), c),
      );
      if (clip.width <= 0 || clip.height <= 0) return null;
    }
    child = r;
  }
  return clip;
}

bool _inScroller(RenderObject box, Axis axis) {
  for (RenderObject? r = box.parent; r != null; r = r.parent) {
    if (r is RenderViewportBase && r.axis == axis) return true;
    // SingleChildScrollView's own render object is private
    if (r.runtimeType.toString() == '_RenderSingleChildViewport' &&
        (r as dynamic).axis == axis) {
      return true;
    }
  }
  return false;
}

bool _under(Element e, bool Function(Widget w) test) {
  var found = false;
  e.visitAncestorElements((a) {
    found = test(a.widget);
    return !found;
  });
  return found;
}

/// What floats above the page on purpose and goes away by itself, or is meant to lie over a scrolling list.
bool _floats(Widget w) => w is SnackBar || w is Badge || _isFab(w);

/// Whatever a Scaffold has as its floating button.
bool _isFab(Widget w) =>
    '${w.runtimeType}' == '_FloatingActionButtonTransition';

/// Everything wrong with the layout on screen now: text or buttons over each other, cut off, off the screen,
/// or a word broken in two. [atEnd]: the list is at its end, so nothing may be left behind a floating button.
List<String> badLayout(WidgetTester tester, {bool atEnd = true}) {
  final bad = <String>[];
  final screen = Offset.zero & tester.view.physicalSize;
  final items = <_Item>[];
  for (final e in find.byWidgetPredicate((w) => true).evaluate()) {
    final w = e.widget;
    final control = _isControl(w);
    if (!control && w is! RichText) continue;
    final box = e.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    if (ModalRoute.of(e)?.isCurrent == false) continue;
    // A picture that fills the screen and closes on a tap; the handles of selected text.
    if (w is GestureDetector &&
        (box.size.width * box.size.height > screen.width * screen.height * .9 ||
            _under(e, (a) => '${a.runtimeType}'.contains('SelectionHandle')))) {
      continue;
    }
    var local = Offset.zero & box.size;
    var name = w.runtimeType.toString();
    if (box is RenderParagraph) {
      final plain = box.text.toPlainText();
      if (plain.trim().isEmpty) continue;
      final icon =
          box.text.style?.fontFamily?.contains('MaterialIcons') ?? false;
      final boxes = box.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: plain.length),
      );
      if (boxes.isEmpty) continue;
      local = boxes
          .map((b) => b.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      name = icon
          ? 'icon ${plain.runes.first.toRadixString(16)}'
          : '"${plain.length > 40 ? plain.substring(0, 40) : plain}"';
      if (!icon) {
        // Titles people typed may be shortened, the app's own words never.
        if (box.didExceedMaxLines && !plain.contains(longTitle)) {
          bad.add('$name is shortened');
        }
        // One line that fades out at the end (chips): no line limit is passed, it is just cut.
        if (!box.softWrap &&
            !plain.contains(longTitle) &&
            box.getMaxIntrinsicWidth(double.infinity) > box.size.width + 1) {
          bad.add('$name is cut off at the end');
        }
        if (!box.didExceedMaxLines &&
            box.getMaxIntrinsicHeight(box.size.width) > box.size.height + 1) {
          bad.add('$name is taller than its box');
        }
        for (final m in RegExp(r'[\w’\x27]{2,}').allMatches(plain)) {
          final lines = box
              .getBoxesForSelection(
                TextSelection(baseOffset: m.start, extentOffset: m.end),
              )
              .map((b) => b.top.round())
              .toSet();
          if (lines.length > 1 && lines.reduce((a, b) => (a - b).abs()) > 5) {
            bad.add('$name breaks inside "${m[0]}"');
            break;
          }
        }
      }
    }
    // Without the space after a line's last word, and the room above and below tight lines.
    if (box is RenderParagraph) {
      local = local.intersect(Offset.zero & box.size);
    }
    final rect = MatrixUtils.transformRect(box.getTransformTo(null), local);
    final seen = _visible(box, rect);
    if (seen == null) continue;
    final scrollsX = _inScroller(box, Axis.horizontal);
    final scrollsY = _inScroller(box, Axis.vertical);
    final paged = _under(e, (a) => a is PageView);
    if (!paged) {
      final onScreen = seen.intersect(screen);
      if (!scrollsX && onScreen.width < rect.width - 2) {
        bad.add('$name is cut off at the side');
      }
      if (rect.left < tester.view.padding.left - 1 ||
          rect.right > screen.right - tester.view.padding.right + 1) {
        if (!scrollsX && rect.width < screen.width * 0.9) {
          bad.add('$name is under the notch');
        }
      }
      if (!scrollsY && onScreen.height < rect.height - 2) {
        bad.add('$name is cut off at the top or bottom');
      }
    }
    final on = seen.intersect(screen);
    if (on.width <= 0 || on.height <= 0) continue;
    items.add(_Item(name, e, rect, on, isText: !control));
  }

  bool related(Element a, Element b) =>
      _under(a, (w) => identical(w, b.widget)) ||
      _under(b, (w) => identical(w, a.widget));
  for (var i = 0; i < items.length; i++) {
    for (var j = i + 1; j < items.length; j++) {
      final a = items[i], b = items[j];
      final both = a.seen.intersect(b.seen);
      // Line boxes are a little taller than the letters.
      if (both.width < 3 || both.height < 4) continue;
      if (related(a.element, b.element)) continue;
      final fa = _floats(a.element.widget) || _under(a.element, _floats);
      final fb = _floats(b.element.widget) || _under(b.element, _floats);
      if (fa && fb) continue;
      if (fa != fb) {
        final f = fa ? a : b;
        if (!_under(f.element, _isFab) || !atEnd) continue;
      }
      bad.add(
        '${a.name} and ${b.name} overlap (${both.width.round()}x${both.height.round()})',
      );
    }
  }
  return bad.toSet().toList();
}

/// [badLayout] on the page on screen now and, scrolling down, on all the rest of it.
Future<List<String>> badLayoutAllTheWayDown(
  WidgetTester tester,
  Future<void> Function() settle, {
  Future<void> Function(int page)? shot,
}) async {
  final bad = <String>{};
  ScrollPosition? at;
  for (final e
      in find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .evaluate()) {
    // the biggest one on the top route; a text field has a Scrollable too
    if (ModalRoute.of(e)?.isCurrent == false) continue;
    final p = ((e as StatefulElement).state as ScrollableState).position;
    if (!p.hasContentDimensions || _under(e, (w) => w is EditableText)) {
      continue;
    }
    if (at == null || p.viewportDimension > at.viewportDimension) at = p;
  }
  for (var page = 1; page <= 14; page++) {
    final end = at == null || at.pixels >= at.maxScrollExtent - 1;
    bad.addAll(badLayout(tester, atEnd: end));
    await shot?.call(page);
    if (end) break;
    at.jumpTo(
      (at.pixels + at.viewportDimension * 0.8).clamp(0, at.maxScrollExtent),
    );
    await settle();
  }
  return bad.toList();
}

/// Scrolls down to [f] (a list only builds what is near the screen) and returns it.
Future<Finder> reach(WidgetTester t, Finder f) async {
  for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
    final at = t
        .stateList<ScrollableState>(
          find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .reduce(
          (a, b) => a.position.viewportDimension >= b.position.viewportDimension
              ? a
              : b,
        )
        .position;
    at.jumpTo((at.pixels + 150).clamp(0, at.maxScrollExtent));
    await t.pump(const Duration(milliseconds: 400));
  }
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 400));
  return f.first;
}
