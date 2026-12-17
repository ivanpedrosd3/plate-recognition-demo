import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_recognition_demo/main.dart';

void main() {
  testWidgets(
    'scan fixture, change scene, reject missing plate and clear history',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const PlateLab());
      expect(find.text('Ready to scan'), findsOneWidget);
      await tester.ensureVisible(find.text('Run recognition'));
      await tester.tap(find.text('Run recognition'));
      await tester.pumpAndSettle();
      expect(find.text('Recognized'), findsOneWidget);
      expect(find.text('DEMO42'), findsWidgets);
      await tester.ensureVisible(find.text('No plate'));
      await tester.tap(find.text('No plate'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Run recognition'));
      await tester.tap(find.text('Run recognition'));
      await tester.pumpAndSettle();
      expect(find.text('No plate detected'), findsWidgets);
      await tester.ensureVisible(find.text('Clear'));
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Run a scan to see results here.'), findsOneWidget);
    },
  );
  testWidgets('narrow layout remains usable without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const PlateLab());
    await tester.ensureVisible(find.text('Run recognition'));
    await tester.tap(find.text('Run recognition'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Recognized'), findsOneWidget);
  });
  testWidgets('accessible labels and touch targets', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const PlateLab());
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(
      find.bySemanticsLabel(RegExp('Synthetic grayscale vehicle scene')),
      findsOneWidget,
    );
    semantics.dispose();
  });
  testWidgets('text scale 200 percent at 320 pixels', (tester) async {
    tester.view.physicalSize = const Size(320, 780);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const PlateLab());
    await tester.ensureVisible(find.text('Run recognition'));
    await tester.tap(find.text('Run recognition'));
    await tester.pumpAndSettle();

    expect(find.text('Recognized'), findsOneWidget);
  });
}
