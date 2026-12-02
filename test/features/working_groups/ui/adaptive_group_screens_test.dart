import 'package:bloc_test/bloc_test.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/working_groups/domain/models/group_participant.dart';
import 'package:collab_tasks/features/working_groups/domain/models/group_task.dart';
import 'package:collab_tasks/features/working_groups/domain/models/working_group.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_details/group_details_bloc.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_details/group_details_event.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_details/group_details_state.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_task_details/group_task_details_bloc.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_task_details/group_task_details_event.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_group_task_details/group_task_details_state.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_bloc.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_event.dart';
import 'package:collab_tasks/features/working_groups/ui/blocs/working_groups/working_groups_state.dart';
import 'package:collab_tasks/features/working_groups/ui/screens/working_group_details_screen.dart';
import 'package:collab_tasks/features/working_groups/ui/screens/working_group_task_details_screen.dart';
import 'package:collab_tasks/features/working_groups/ui/screens/working_groups_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockWorkingGroupsBloc extends MockBloc<WorkingGroupsEvent, WorkingGroupsState>
    implements WorkingGroupsBloc {}

class _MockGroupDetailsBloc extends MockBloc<GroupDetailsEvent, GroupDetailsState>
    implements GroupDetailsBloc {}

class _MockGroupTaskDetailsBloc extends MockBloc<GroupTaskDetailsEvent, GroupTaskDetailsState>
    implements GroupTaskDetailsBloc {}

void main() {
  final group = WorkingGroup(
    id: 'group-1',
    title: 'Long working group title that should stay constrained',
    description: 'A group description',
    createdAt: DateTime(2026),
    updatedAt: 1,
  );
  const participant = GroupParticipant(
    id: 'member-1',
    groupId: 'group-1',
    userId: 'user-1',
    name: 'Member One',
    updatedAt: 1,
  );
  final task = GroupTask(
    id: 'task-1',
    groupId: 'group-1',
    createdAt: DateTime(2026),
    title: 'Shared task',
    description: '[{"insert":"Readable task description\\n"}]',
  );

  late _MockWorkingGroupsBloc groupsBloc;
  late _MockGroupDetailsBloc groupDetailsBloc;
  late _MockGroupTaskDetailsBloc groupTaskDetailsBloc;

  setUpAll(() {
    registerFallbackValue(const WorkingGroupsStarted());
    registerFallbackValue(const GroupDetailsStarted());
    registerFallbackValue(const GroupTaskClaimRequested());
  });

  setUp(() async {
    await getIt.reset();
    groupsBloc = _MockWorkingGroupsBloc();
    groupDetailsBloc = _MockGroupDetailsBloc();
    groupTaskDetailsBloc = _MockGroupTaskDetailsBloc();
    when(() => groupsBloc.close()).thenAnswer((_) async {});
    when(() => groupDetailsBloc.close()).thenAnswer((_) async {});
    when(() => groupTaskDetailsBloc.close()).thenAnswer((_) async {});
    when(() => groupsBloc.add(any())).thenReturn(null);
    when(() => groupDetailsBloc.add(any())).thenReturn(null);
    when(() => groupTaskDetailsBloc.add(any())).thenReturn(null);
    getIt.registerFactory<WorkingGroupsBloc>(() => groupsBloc);
    getIt.registerFactoryParam<GroupDetailsBloc, String, void>((_, _) => groupDetailsBloc);
    getIt.registerFactoryParam<GroupTaskDetailsBloc, GroupTask, void>(
      (_, _) => groupTaskDetailsBloc,
    );
  });

  tearDown(() async => getIt.reset());

  Widget testApp(Widget child) => MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  void setViewport(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('bounds the working group list in a wide window', (tester) async {
    setViewport(tester, const Size(1200, 800));
    whenListen(
      groupsBloc,
      const Stream<WorkingGroupsState>.empty(),
      initialState: WorkingGroupsState(status: WorkingGroupsStatus.loaded, groups: [group]),
    );

    await tester.pumpWidget(testApp(const WorkingGroupsScreen()));
    final listRect = tester.getRect(find.byType(ListView));
    expect(listRect.width, 700);
    expect(listRect.center.dx, 600);
    expect(find.text(group.title), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(ListView)).width, 360);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps group tabs and actions reachable at compact and wide widths', (tester) async {
    setViewport(tester, const Size(360, 800));
    whenListen(
      groupDetailsBloc,
      const Stream<GroupDetailsState>.empty(),
      initialState: GroupDetailsState(
        status: GroupDetailsStatus.loaded,
        group: group,
        participants: const [participant],
        tasks: [task],
        currentUserId: 'user-1',
        currentUserEmail: 'user@example.com',
      ),
    );

    await tester.pumpWidget(testApp(WorkingGroupDetailsScreen(group: group)));
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    final groupActions = find.byWidgetPredicate((widget) => widget is PopupMenuButton);
    expect(groupActions, findsOneWidget);
    expect(tester.takeException(), isNull);

    final localization = AppLocalizations.of(
      tester.element(find.byType(WorkingGroupDetailsScreen)),
    )!;
    await tester.tap(groupActions.first);
    await tester.pumpAndSettle();
    expect(find.text(localization.group_details_popupItemEditGroup), findsOneWidget);
    expect(find.text(localization.group_details_popupItemInviteParticipant), findsOneWidget);
    expect(find.text(localization.group_chat_toolbarSabTitle), findsOneWidget);
    await tester.tapAt(const Offset(8, 700));
    await tester.pumpAndSettle();

    await tester.tap(find.text(localization.group_details_bottomNavItemTasks));
    await tester.pumpAndSettle();
    expect(find.text(task.title), findsOneWidget);

    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    final contentRect = tester.getRect(find.byType(IndexedStack));
    expect(contentRect.width, 700);
    expect(contentRect.center.dx, 600);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bounds group task details and keeps the assignment action visible', (tester) async {
    setViewport(tester, const Size(1200, 800));
    whenListen(
      groupTaskDetailsBloc,
      const Stream<GroupTaskDetailsState>.empty(),
      initialState: GroupTaskDetailsState(task: task),
    );

    await tester.pumpWidget(
      testApp(WorkingGroupTaskDetailsScreen(task: task, participants: const [participant])),
    );
    final listRect = tester.getRect(find.byType(ListView));
    expect(listRect.width, 700);
    expect(listRect.center.dx, 600);
    final localization = AppLocalizations.of(
      tester.element(find.byType(WorkingGroupTaskDetailsScreen)),
    )!;
    final assignmentAction = find.text(localization.group_task_details_takeTaskBtn);
    expect(assignmentAction, findsOneWidget);
    expect(tester.getRect(assignmentAction).right, lessThanOrEqualTo(1200));

    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(ListView)).width, 360);
    expect(tester.getRect(assignmentAction).right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });
}
