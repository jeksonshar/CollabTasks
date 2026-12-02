import 'package:collab_tasks/features/working_groups/domain/models/working_group.dart';
import 'package:collab_tasks/features/working_groups/ui/dialogs/create_group_dialog.dart';
import 'package:collab_tasks/features/working_groups/ui/dialogs/edit_group_dialog.dart';
import 'package:collab_tasks/features/working_groups/ui/dialogs/invite_participant_dialog.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpDialog(WidgetTester tester, Widget dialog) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 480);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showDialog<void>(context: context, builder: (_) => dialog),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> expectFieldAndActionReachable(
    WidgetTester tester,
    Finder field,
    String value,
  ) async {
    await tester.enterText(field, value);
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();
    final widget = field.evaluate().single.widget;
    final text = widget is TextFormField
        ? widget.controller?.text
        : (widget as TextField).controller?.text;
    expect(text, value);
    expect(tester.binding.focusManager.primaryFocus?.hasFocus, isTrue);
    final action = find.byType(ElevatedButton).last;
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    expect(tester.getRect(action).bottom, lessThanOrEqualTo(260));
    expect(tester.takeException(), isNull);
  }

  testWidgets('create group fields and action remain reachable with IME', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpDialog(tester, const CreateGroupDialog());
    await expectFieldAndActionReachable(tester, find.byType(TextFormField).first, 'Adaptive group');
  });

  testWidgets('edit group fields and action remain reachable with IME', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final group = WorkingGroup(
      id: 'group-1',
      title: 'Group',
      description: 'Description',
      createdAt: DateTime(2026),
      updatedAt: 0,
    );
    await pumpDialog(tester, EditGroupDialog(group: group));
    await expectFieldAndActionReachable(tester, find.byType(TextField).first, 'Updated group');
  });

  testWidgets('invite field and action remain reachable with IME', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpDialog(tester, const InviteParticipantDialog());
    await expectFieldAndActionReachable(
      tester,
      find.byType(TextFormField).first,
      'person@example.com',
    );
  });
}
