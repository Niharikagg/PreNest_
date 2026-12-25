import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/timeline/timeline_screen.dart';

void main() {
  for (final size in [const Size(360, 640), const Size(412, 915)]) {
    testWidgets('Timeline fits a ${size.width.toInt()}dp screen', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: TimelineScreen())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('Journey'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byTooltip('Switch partner'));
      await tester.tap(find.byTooltip('Switch partner'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('For You, Both & Her'), findsOneWidget);

      await tester.ensureVisible(find.text('Planning ▾'));
      await tester.tap(find.text('Planning ▾'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Period Tracker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Period Tracker ▾'), findsOneWidget);

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Expand'));
      await tester.tap(find.text('Expand'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }
}
