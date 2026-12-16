// Records the app frame by frame for the product demo video.
// Run: flutter test test/demo_video_test.dart  → build/demo/<scene>/*.png
@Tags(['demo'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/settings.dart';
import 'package:steer/src/simulation/simulation_controller.dart';
import 'package:steer/src/ui/strings.dart';
import 'package:steer/src/ui/terminal_screen.dart';
import 'package:steer/src/ui/theme.dart';

const _key = Key('demo');

/// Recording language: flutter test --dart-define=DEMO_LANG=hi
const _lang = String.fromEnvironment('DEMO_LANG', defaultValue: 'en');
AppLang get _appLang => AppLang.values.firstWhere((l) => l.name == _lang, orElse: () => AppLang.en);

Future<void> _loadFonts() async {
  Future<ByteData> read(String path) async {
    final b = File(path).readAsBytesSync();
    return ByteData.view(b.buffer, b.offsetInBytes, b.lengthInBytes);
  }

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final dir = '$root/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
      if (File('$dir/$f').existsSync()) roboto.addFont(read('$dir/$f'));
    }
    await roboto.load();
    if (File('$dir/MaterialIcons-Regular.otf').existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(read('$dir/MaterialIcons-Regular.otf'))).load();
    }
  }
  final deva = FontLoader('NotoDevanagari');
  for (final w in [400, 700]) {
    final f = 'test/fonts/NotoSansDevanagari-$w.ttf';
    if (File(f).existsSync()) deva.addFont(read(f));
  }
  await deva.load();
}

Widget _app(SimulationController sim) {
  final base = buildTheme();
  return RepaintBoundary(
    key: _key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: ['NotoDevanagari']),
      ),
      home: TerminalScreen(controller: sim),
    ),
  );
}

Future<void> _save(WidgetTester tester, String scene, int i) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = Directory('build/demo/$scene')..createSync(recursive: true);
    File('${dir.path}/${i.toString().padLeft(5, '0')}.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _still(WidgetTester tester, String name) async {
  await tester.pump();
  await _save(tester, name, 0);
}

/// Runs the tractor from the current progress to [until] over [frames] frames.
Future<void> _run(WidgetTester tester, SimulationController sim, String scene,
    double until, int frames) async {
  final plan = sim.plan!;
  for (var i = 0; i < frames; i++) {
    final target = plan.totalDistance * until;
    final remaining = (target - sim.distance).clamp(0.0, double.infinity);
    // Convert the distance still to go into simulated seconds for this frame.
    final perFrame = remaining / (frames - i);
    final v = sim.speedKmh / 3.6 * (sim.isWorking ? 1 : SimulationController.turnSpeedFactor);
    sim.advanceBy(perFrame / v / sim.timeScale);
    await tester.pump();
    await _save(tester, scene, i);
  }
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextField, tr(label)), text);
  await tester.pump();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('demo video frames', (tester) async {
    tester.view.physicalSize = const Size(1536, 960);
    tester.view.devicePixelRatio = 1.2;
    addTearDown(tester.view.reset);

    await settings.setLang(_appLang);
    final sim = SimulationController(manualClock: true);
    await tester.pumpWidget(_app(sim));
    await tester.pump();
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await _still(tester, 's01_ready');

    // Set up a field.
    await _type(tester, 'Field name', _appLang == AppLang.hi ? 'उत्तरी खेत' : _appLang == AppLang.mr ? 'उत्तर शेत' : 'North plot');
    await _type(tester, 'Field length', '120');
    await _type(tester, 'Field width', '72');
    await _type(tester, 'Implement width', '2.4');
    FocusManager.instance.primaryFocus?.unfocus();
    await _still(tester, 's02_edited');
    await tester.tap(find.text(tr('Generate AB plan')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _still(tester, 's03_planned');
    await tester.pump(const Duration(seconds: 3)); // let the message fade
    ScaffoldMessenger.of(tester.element(find.byType(TerminalScreen))).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Drive the field.
    sim.setTimeScale(60);
    await tester.tap(find.text(tr('Start simulation')));
    await tester.pump();
    await _run(tester, sim, 's04_run', 0.34, 300);

    await tester.tap(find.byTooltip('Hide field setup'));
    await tester.pump();
    await _run(tester, sim, 's05_map', 0.78, 240);
    await _run(tester, sim, 's06_finish', 1.0, 90);

    // Completion dialog.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _still(tester, 's07_complete');
    for (var i = 0; i < 5 && find.byType(AlertDialog).evaluate().isNotEmpty; i++) {
      await tester.tap(find.text(tr('Done')).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    // Languages.
    await tester.tap(find.byTooltip('Show field setup'));
    await tester.pump();
    // Show the two other languages.
    final others = AppLang.values.where((l) => l != _appLang).toList();
    await settings.setLang(others[0]);
    await _still(tester, 's08_lang1');
    await settings.setLang(others[1]);
    await _still(tester, 's09_lang2');
    await settings.setLang(AppLang.en);

    await tester.pumpWidget(const SizedBox());
    sim.dispose();
  });
}
