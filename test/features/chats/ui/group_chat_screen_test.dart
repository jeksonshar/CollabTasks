import 'package:bloc_test/bloc_test.dart';
import 'package:collab_tasks/core/notifications/chat_notification_service.dart';
import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/chats/ui/blocs/group_chat_bloc.dart';
import 'package:collab_tasks/features/chats/ui/blocs/group_chat_event.dart';
import 'package:collab_tasks/features/chats/ui/blocs/group_chat_state.dart';
import 'package:collab_tasks/features/chats/ui/screens/group_chat_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockGroupChatBloc extends MockBloc<GroupChatEvent, GroupChatState>
    implements GroupChatBloc {}

class _FakeGroupChatEvent extends Fake implements GroupChatEvent {}

class _MockChatNotificationService extends Mock implements ChatNotificationService {}

void main() {
  late _MockGroupChatBloc groupChatBloc;
  late _MockChatNotificationService notificationService;

  setUpAll(() => registerFallbackValue(_FakeGroupChatEvent()));

  setUp(() async {
    await getIt.reset();
    groupChatBloc = _MockGroupChatBloc();
    notificationService = _MockChatNotificationService();
    when(() => groupChatBloc.add(any())).thenReturn(null);
    when(() => groupChatBloc.close()).thenAnswer((_) async {});
    when(() => notificationService.activeGroupId).thenReturn(null);
    when(() => notificationService.activeGroupId = any()).thenReturn(null);
    getIt
      ..registerFactory<GroupChatBloc>(() => groupChatBloc)
      ..registerSingleton<ChatNotificationService>(notificationService);
  });

  tearDown(() async => getIt.reset());

  testWidgets('keeps group actions and draft available across compact resize', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(319, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    whenListen(
      groupChatBloc,
      const Stream<GroupChatState>.empty(),
      initialState: const GroupChatSuccess(
        messages: [],
        groupChatTitle: 'A long group conversation title that should truncate',
        groupChatDescription: 'Group description',
        currentUserId: 'current@example.com',
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupChatScreen(groupId: 'group-1'),
      ),
    );
    await tester.pump();

    final localization = AppLocalizations.of(tester.element(find.byType(GroupChatScreen)))!;
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text(localization.group_chat_videoCallTitle), findsOneWidget);
    expect(find.text(localization.group_chat_audioCallTitle), findsOneWidget);
    expect(find.text(localization.callHistoryTitle), findsOneWidget);

    await tester.tapAt(const Offset(8, 700));
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    await tester.enterText(input, 'group draft');
    tester.view.physicalSize = const Size(480, 800);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byTooltip(localization.group_chat_videoCallTitle), findsOneWidget);
    expect(find.byTooltip(localization.group_chat_audioCallTitle), findsOneWidget);
    expect(find.byTooltip(localization.callHistoryTitle), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, 'group draft');

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, 'group draft');
    expect(tester.binding.focusManager.primaryFocus?.hasFocus, isTrue);
    expect(tester.getRect(find.byIcon(Icons.send)).bottom, lessThanOrEqualTo(520));
    expect(tester.takeException(), isNull);
  });
}
