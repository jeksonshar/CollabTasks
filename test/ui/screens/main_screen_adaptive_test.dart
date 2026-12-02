import 'package:bloc_test/bloc_test.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_bloc.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_event.dart';
import 'package:collab_tasks/features/tasks/ui/blocs/task_bloc/task_state.dart';
import 'package:collab_tasks/features/tasks/ui/screens/main_screen/main_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockTaskBloc extends MockBloc<TaskEvent, TaskState> implements TaskBloc {}

class _FakeTaskEvent extends Fake implements TaskEvent {}

void main() {
  late _MockTaskBloc taskBloc;

  setUpAll(() => registerFallbackValue(_FakeTaskEvent()));

  setUp(() async {
    await getIt.reset();
    taskBloc = _MockTaskBloc();
    when(() => taskBloc.add(any())).thenReturn(null);
    when(() => taskBloc.close()).thenAnswer((_) async {});
    whenListen(
      taskBloc,
      const Stream<TaskState>.empty(),
      initialState: const TaskState(status: TaskStatus.success),
    );
    getIt.registerFactory<TaskBloc>(() => taskBloc);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await getIt.reset();
  });

  testWidgets('keeps the selected screen and its local state when navigation widens', (
    tester,
  ) async {
    try {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: MainScreen(),
        ),
      );
      await tester.pump();

      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 0);
      expect(find.byType(NavigationRail), findsNothing);
      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'resize draft');

      tester.view.physicalSize = const Size(600, 800);
      await tester.pumpAndSettle();

      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex, 0);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'resize draft');
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
