import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const only = String.fromEnvironment('ONLY');
const _out = String.fromEnvironment('OUT');

/// Writes what is on screen to OUT, if given.
Future<void> shoot(WidgetTester tester, GlobalKey key, String name) async {
  if (_out.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/${name.replaceAll(RegExp('[ ,]+'), '-')}.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}
