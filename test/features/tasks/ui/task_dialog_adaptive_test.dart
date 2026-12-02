import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/confirmation_dialog_bloc/confirmation_dialog_bloc.dart';
import 'package:collab_tasks/features/tasks/ui/dialogs/task_dialog/task_dialog.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    getIt.registerFactory<ConfirmationDialogBloc>(ConfirmationDialogBloc.new);
  });

  tearDown(() async => getIt.reset());

  testWidgets('bounds task dialog width and keeps fields and actions reachable with IME', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          FlutterQuillLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showDialog<void>(context: context, builder: (_) => const TaskDialog()),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final dialogBounds = find.descendant(
      of: find.byType(Dialog),
      matching: find.byWidgetPredicate(
        (widget) => widget is ConstrainedBox && widget.constraints.maxWidth == 700,
      ),
    );
    expect(dialogBounds, findsOneWidget);
    expect(tester.getSize(dialogBounds).width, lessThanOrEqualTo(700));
    final cancelLabel = AppLocalizations.of(tester.element(find.byType(AlertDialog)))!.cancel;

    final title = find.byType(TextField).first;
    await tester.enterText(title, 'Adaptive task');
    tester.view.physicalSize = const Size(360, 480);
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(title).controller!.text, 'Adaptive task');
    final cancel = find.text(cancelLabel);
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    expect(tester.getRect(cancel).bottom, lessThanOrEqualTo(260));
    expect(tester.takeException(), isNull);
  });
}
