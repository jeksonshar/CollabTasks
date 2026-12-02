import 'package:collab_tasks/core/ui/responsive/responsive_breakpoints.dart';
import 'package:collab_tasks/core/ui/responsive/responsive_layout_builder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('uses the compact branch immediately below the action cutoff', (tester) async {
    await _pumpAtWidth(tester, 319, ResponsiveBreakpoints.compactActions);
    expect(find.text('compact'), findsOneWidget);
  });

  testWidgets('uses the wide branch at the action cutoff', (tester) async {
    await _pumpAtWidth(tester, 320, ResponsiveBreakpoints.compactActions);
    expect(find.text('wide'), findsOneWidget);
  });

  testWidgets('uses compact navigation immediately below its cutoff', (tester) async {
    await _pumpAtWidth(tester, 479, ResponsiveBreakpoints.navigationRail);
    expect(find.text('compact'), findsOneWidget);
  });

  testWidgets('uses wide navigation at its cutoff', (tester) async {
    await _pumpAtWidth(tester, 480, ResponsiveBreakpoints.navigationRail);
    expect(find.text('wide'), findsOneWidget);
  });
}

Future<void> _pumpAtWidth(WidgetTester tester, double width, double breakpoint) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 400);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: ResponsiveLayoutBuilder(
        breakpoint: breakpoint,
        builder: (context, constraints, isWide) => Text(isWide ? 'wide' : 'compact'),
      ),
    ),
  );
}
