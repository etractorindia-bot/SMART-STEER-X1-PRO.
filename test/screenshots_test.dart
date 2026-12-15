// Renders the main screens to build/screenshots/*.png so the UI can be
// reviewed without a device. Run: flutter test test/screenshots_test.dart
@Tags(['screenshots'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/ui/terminal_screen.dart';
import 'package:steer/src/ui/theme.dart';

const _shotKey = Key('shot');

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String f) async {
    final bytes = File('$dir/$f').readAsBytesSync();
    return ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.lengthInBytes);
  }

  final roboto = FontLoader('Roboto');
  for (final f in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]) {
    if (File('$dir/$f').existsSync()) roboto.addFont(read(f));
  }
  await roboto.load();
  if (File('$dir/MaterialIcons-Regular.otf').existsSync()) {
    final icons = FontLoader('MaterialIcons')..addFont(read('MaterialIcons-Regular.otf'));
    await icons.load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screenshots').createSync(recursive: true);
    File('build/screenshots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _app() => RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme().copyWith(
          textTheme: buildTheme().textTheme.apply(fontFamily: 'Roboto'),
        ),
        home: const TerminalScreen(),
      ),
    );

Future<void> _precacheImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      final img = e.widget as Image;
      await precacheImage(img.image, e);
    }
  });
  await tester.pump();
}

/// Taps a text that may sit below the fold of the mission panel.
Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 60, scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

Future<void> _run(WidgetTester tester, Size size, String prefix) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_app());
  await tester.pump();
  await _precacheImages(tester);
  await _shot(tester, '${prefix}1_ready');

  // Run at 60x for a while: real time must pass for the stopwatch.
  await _tapText(tester, '60×');
  await _tapText(tester, 'Start simulation');
  for (var i = 0; i < 24; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 550)));
    await tester.pump(const Duration(milliseconds: 40));
  }
  await _shot(tester, '${prefix}2_running');

  await _tapText(tester, 'Pause');
  await tester.pump();
  await _shot(tester, '${prefix}3_paused');

  // Toggle the setup panel (hidden by default on phones).
  final hide = find.byTooltip('Hide field setup');
  await tester.tap(hide.evaluate().isNotEmpty ? hide : find.byTooltip('Show field setup'));
  await tester.pump();
  await _shot(tester, '${prefix}4_setup_toggled');

  // Cloud account screen.
  await tester.tap(find.text('CLOUD OFF'));
  await tester.pumpAndSettle();
  await _shot(tester, '${prefix}5_account');
  await tester.pageBack();
  await tester.pumpAndSettle();

  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('tablet screenshots', (tester) async {
    await _run(tester, const Size(1280, 800), 'tablet_');
  });

  testWidgets('phone screenshots', (tester) async {
    await _run(tester, const Size(800, 380), 'phone_');
  });
}
