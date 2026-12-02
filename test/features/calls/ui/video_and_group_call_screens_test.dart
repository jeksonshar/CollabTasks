import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType, Rect;

import 'package:collab_tasks/di/service_locator.dart';
import 'package:collab_tasks/features/calls/data/repositories/in_memory_call_repository.dart';
import 'package:collab_tasks/features/calls/data/rtc/fake_rtc_service.dart';
import 'package:collab_tasks/features/calls/data/rtc/fake_video_view_factory.dart';
import 'package:collab_tasks/features/calls/data/services/call_picture_in_picture_service.dart';
import 'package:collab_tasks/features/calls/data/services/fake_call_permissions_service.dart';
import 'package:collab_tasks/features/calls/domain/models/call.dart';
import 'package:collab_tasks/features/calls/domain/models/call_participant.dart';
import 'package:collab_tasks/features/calls/domain/models/call_status.dart';
import 'package:collab_tasks/features/calls/domain/models/call_type.dart';
import 'package:collab_tasks/features/calls/domain/models/rtc_connection_state.dart';
import 'package:collab_tasks/features/calls/domain/models/rtc_participant_media_state.dart';
import 'package:collab_tasks/features/calls/domain/repositories/call_repository.dart';
import 'package:collab_tasks/features/calls/domain/services/call_permissions_service.dart';
import 'package:collab_tasks/features/calls/domain/services/rtc_service.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/accept_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/cancel_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/end_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/get_call_session_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/invite_participant_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/join_rtc_session_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/leave_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/leave_rtc_session_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/reject_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/request_call_permissions_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/start_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/switch_camera_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/toggle_camera_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/toggle_microphone_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/toggle_speaker_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/watch_active_call_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/watch_incoming_calls_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/watch_rtc_connection_state_use_case.dart';
import 'package:collab_tasks/features/calls/domain/use_cases/watch_rtc_participant_media_states_use_case.dart';
import 'package:collab_tasks/features/calls/ui/blocs/calls_bloc.dart';
import 'package:collab_tasks/features/calls/ui/blocs/calls_state.dart';
import 'package:collab_tasks/features/calls/ui/screens/direct/audio_call_screen.dart';
import 'package:collab_tasks/features/calls/ui/screens/direct/video_call_screen.dart';
import 'package:collab_tasks/features/calls/ui/screens/group/group_call_screen.dart';
import 'package:collab_tasks/features/calls/ui/widgets/call_picture_in_picture.dart';
import 'package:collab_tasks/features/calls/ui/widgets/rtc_video_view.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestCallsBloc extends CallsBloc {
  TestCallsBloc({
    required super.startCallUseCase,
    required super.acceptCallUseCase,
    required super.rejectCallUseCase,
    required super.endCallUseCase,
    required super.cancelCallUseCase,
    required super.leaveCallUseCase,
    required super.inviteParticipantUseCase,
    required super.requestCallPermissionsUseCase,
    required super.getCallSessionUseCase,
    required super.watchActiveCallUseCase,
    required super.watchIncomingCallsUseCase,
    required super.joinRtcSessionUseCase,
    required super.leaveRtcSessionUseCase,
    required super.toggleMicrophoneUseCase,
    required super.toggleCameraUseCase,
    required super.switchCameraUseCase,
    required super.watchRtcConnectionStateUseCase,
    required super.watchRtcParticipantMediaStatesUseCase,
    required super.toggleSpeakerUseCase,
  });

  void emitState(CallsState state) => emit(state);
}

class _CountingNavigatorObserver extends NavigatorObserver {
  int poppedRoutes = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    poppedRoutes++;
    super.didPop(route, previousRoute);
  }
}

void main() {
  late InMemoryCallRepository callRepository;
  late FakeRtcService fakeRtcService;
  late FakeCallPermissionsService fakePermissionsService;
  late TestCallsBloc callsBloc;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    getIt.reset();

    callRepository = InMemoryCallRepository();
    fakeRtcService = FakeRtcService();
    fakePermissionsService = FakeCallPermissionsService();

    getIt
      ..registerLazySingleton<CallRepository>(() => callRepository)
      ..registerLazySingleton<CallPermissionsService>(() => fakePermissionsService)
      ..registerLazySingleton<RtcService>(() => fakeRtcService)
      ..registerFactory(() => CallPictureInPictureService(rtcService: getIt<RtcService>()))
      ..registerLazySingleton<RtcVideoViewFactory>(() => const FakeVideoViewFactory())
      ..registerLazySingleton(() => StartCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => AcceptCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => RejectCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => EndCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => CancelCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => LeaveCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => InviteParticipantUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => RequestCallPermissionsUseCase(getIt<CallPermissionsService>()))
      ..registerLazySingleton(() => GetCallSessionUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => WatchActiveCallUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => WatchIncomingCallsUseCase(getIt<CallRepository>()))
      ..registerLazySingleton(() => JoinRtcSessionUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => LeaveRtcSessionUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => ToggleMicrophoneUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => ToggleSpeakerUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => ToggleCameraUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => SwitchCameraUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => WatchRtcConnectionStateUseCase(getIt<RtcService>()))
      ..registerLazySingleton(() => WatchRtcParticipantMediaStatesUseCase(getIt<RtcService>()));

    callsBloc = TestCallsBloc(
      startCallUseCase: getIt(),
      acceptCallUseCase: getIt(),
      rejectCallUseCase: getIt(),
      endCallUseCase: getIt(),
      cancelCallUseCase: getIt(),
      leaveCallUseCase: getIt(),
      inviteParticipantUseCase: getIt(),
      requestCallPermissionsUseCase: getIt(),
      getCallSessionUseCase: getIt(),
      watchActiveCallUseCase: getIt(),
      watchIncomingCallsUseCase: getIt(),
      joinRtcSessionUseCase: getIt(),
      leaveRtcSessionUseCase: getIt(),
      toggleMicrophoneUseCase: getIt(),
      toggleCameraUseCase: getIt(),
      switchCameraUseCase: getIt(),
      watchRtcConnectionStateUseCase: getIt(),
      watchRtcParticipantMediaStatesUseCase: getIt(),
      toggleSpeakerUseCase: getIt(),
    );
  });

  tearDown(() async {
    await callsBloc.close();
    callRepository.dispose();
    await fakeRtcService.dispose();
    await getIt.reset();
  });

  testWidgets('compact direct audio PiP renders participant content without action controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SizedBox(
          width: 420,
          height: 260,
          child: CallPictureInPicture(displayName: 'Alex', isVideo: false),
        ),
      ),
    );

    expect(find.text('A'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('compact group audio PiP renders participant content without action controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SizedBox(
          width: 420,
          height: 260,
          child: CallPictureInPicture(displayName: 'Team Standup', isVideo: false),
        ),
      ),
    );

    expect(find.text('T'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('AudioCallScreen forwards microphone changes to the prepared PiP service', (
    tester,
  ) async {
    const methodChannel = MethodChannel('test/call_picture_in_picture_screen');
    const eventChannel = EventChannel('test/call_picture_in_picture_screen/events');
    final nativeCalls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      methodChannel,
      (call) async {
        nativeCalls.add(call);
        return switch (call.method) {
          'configureCallActions' ||
          'startCallBackgroundService' ||
          'prepareAudioPictureInPicture' => true,
          _ => null,
        };
      },
    );
    messenger.setMockStreamHandler(
      eventChannel,
      MockStreamHandler.inline(onListen: (_, _) {}, onCancel: (_) {}),
    );
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(methodChannel, null)
        ..setMockStreamHandler(eventChannel, null);
    });
    await getIt.unregister<CallPictureInPictureService>();
    getIt.registerFactory(
      () => CallPictureInPictureService(
        rtcService: getIt<RtcService>(),
        platform: TargetPlatform.android,
        methodChannel: methodChannel,
        eventChannel: eventChannel,
      ),
    );

    final activeCall = Call(
      id: 'call-audio-mic-sync',
      callerId: 'user-caller',
      callerName: 'Alice',
      calleeIds: const ['user-me'],
      type: CallType.audio,
      status: CallStatus.active,
      createdAt: DateTime.now(),
    );
    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-me',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const AudioCallScreen(callId: 'call-audio-mic-sync', opponentName: 'Alice'),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();

    callsBloc.emitState(callsBloc.state.copyWith(isMicrophoneMuted: true));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));

    expect(
      nativeCalls.any(
        (call) =>
            call.method == 'updateCallMicrophoneState' &&
            (call.arguments as Map)['isMicrophoneMuted'] == true,
      ),
      isTrue,
    );
    expect(nativeCalls.where((call) => call.method == 'startCallBackgroundService'), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('AudioCallScreen pops once when the call reaches a terminal state', (tester) async {
    final activeCall = Call(
      id: 'call-audio-terminal',
      callerId: 'user-caller',
      callerName: 'Alice',
      calleeIds: const ['user-me'],
      type: CallType.audio,
      status: CallStatus.active,
      createdAt: DateTime.now(),
    );
    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-me',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
      ),
    );
    final navigatorKey = GlobalKey<NavigatorState>();
    final observer = _CountingNavigatorObserver();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [observer],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('home')),
      ),
    );
    navigatorKey.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const AudioCallScreen(callId: 'call-audio-terminal', opponentName: 'Alice'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    callsBloc.emitState(
      const CallEndedState(
        callId: 'call-audio-terminal',
        currentUserId: 'user-me',
        terminalEventId: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(find.byType(AudioCallScreen), findsNothing);
    expect(observer.poppedRoutes, 1);
  });

  testWidgets('VideoCallScreen renders local pip and controls', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 380);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final activeCall = Call(
      id: 'call-video-1',
      callerId: 'user-caller',
      callerName: 'Alice',
      calleeIds: const ['user-me'],
      type: CallType.video,
      status: CallStatus.active,
      createdAt: DateTime.now(),
    );

    // Use isCameraEnabled: false so the local PiP renders a placeholder
    // instead of RtcVideoView — avoids getIt lazy-singleton rebuild issues
    // across the FakeAsync/runAsync zone boundary.
    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-me',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
        isCameraEnabled: false,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const VideoCallScreen(
            callId: 'call-video-1',
            opponentName: 'Alice',
            opponentId: 'user-caller',
          ),
        ),
      ),
    );

    // Initial render — camera off so tooltip reads 'Enable Camera'
    expect(find.text('Alice'), findsWidgets);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byTooltip('Mute'), findsOneWidget);
    expect(find.byTooltip('Enable Camera'), findsOneWidget);
    expect(find.byTooltip('Switch Camera'), findsOneWidget);
    for (final action in [
      find.byTooltip('Mute'),
      find.byTooltip('Enable Camera'),
      find.byTooltip('Switch Camera'),
      find.byType(FloatingActionButton),
    ]) {
      final rect = tester.getRect(action);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(380));
    }

    tester.view.physicalSize = const Size(800, 600);
    await tester.pump();
    expect(find.byTooltip('Mute'), findsOneWidget);
    expect(find.byTooltip('Enable Camera'), findsOneWidget);
    expect(find.byTooltip('Switch Camera'), findsOneWidget);

    // Tap mute toggle — runAsync avoids FakeAsync deadlock on bloc.stream.first
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Mute'));
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(callsBloc.state.isMicrophoneMuted, isTrue);
  });

  testWidgets('GroupCallScreen renders participants and controls', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final activeCall = Call(
      id: 'group-1',
      callerId: 'user-host',
      callerName: 'Team Standup',
      calleeIds: const ['user-1', 'user-2'],
      type: CallType.video,
      status: CallStatus.active,
      isGroup: true,
      participants: [
        CallParticipant(
          userId: 'user-host',
          displayName: 'Host User',
          role: CallParticipantRole.host,
          status: CallParticipantStatus.connected,
          joinedAt: DateTime.now(),
        ),
        const CallParticipant(
          userId: 'user-1',
          displayName: 'Bob',
          status: CallParticipantStatus.connected,
        ),
      ],
      createdAt: DateTime.now(),
    );

    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-me',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
        isCameraEnabled: false,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const GroupCallScreen(
            callId: 'group-1',
            groupName: 'Team Standup',
            callType: CallType.video,
          ),
        ),
      ),
    );

    expect(find.text('Team Standup'), findsOneWidget);
    expect(find.byIcon(Icons.person_add_alt_1), findsOneWidget);
    expect(find.text('Leave'), findsOneWidget);
    expect(find.byTooltip('Mute'), findsOneWidget);
    expect(find.byTooltip('Enable Camera'), findsOneWidget);
    expect(find.byTooltip('Switch Camera'), findsOneWidget);
    final leaveRect = tester.getRect(find.text('Leave'));
    expect(leaveRect.left, greaterThanOrEqualTo(0));
    expect(leaveRect.right, lessThanOrEqualTo(360));
    expect(leaveRect.bottom, lessThanOrEqualTo(400));

    tester.view.physicalSize = const Size(800, 600);
    await tester.pump();
    expect(find.byTooltip('Mute'), findsOneWidget);
    expect(find.byTooltip('Enable Camera'), findsOneWidget);
    expect(find.byTooltip('Switch Camera'), findsOneWidget);
    expect(find.text('Leave'), findsOneWidget);
  });

  testWidgets('VideoCallScreen places controls outside a reported hinge', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final activeCall = Call(
      id: 'call-video-hinge',
      callerId: 'user-caller',
      callerName: 'Alice',
      calleeIds: const ['user-me'],
      type: CallType.video,
      status: CallStatus.active,
      createdAt: DateTime.now(),
    );
    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-me',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
        isCameraEnabled: false,
      ),
    );

    const hingeBounds = Rect.fromLTWH(390, 0, 20, 600);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 600),
            displayFeatures: [
              DisplayFeature(
                bounds: hingeBounds,
                type: DisplayFeatureType.hinge,
                state: DisplayFeatureState.postureHalfOpened,
              ),
            ],
          ),
          child: BlocProvider<CallsBloc>.value(
            value: callsBloc,
            child: const VideoCallScreen(
              callId: 'call-video-hinge',
              opponentName: 'Alice',
              opponentId: 'user-caller',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    for (final action in [
      find.byTooltip('Mute'),
      find.byTooltip('Enable Camera'),
      find.byTooltip('Switch Camera'),
      find.byType(FloatingActionButton),
    ]) {
      final rect = tester.getRect(action);
      expect(rect.right <= hingeBounds.left || rect.left >= hingeBounds.right, isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('GroupCallScreen identifies local participant through verified email/UID alias', (
    tester,
  ) async {
    final activeCall = Call(
      id: 'group-local-alias',
      callerId: 'host@example.com',
      callerName: 'Team Standup',
      calleeIds: const ['local@example.com'],
      type: CallType.video,
      status: CallStatus.active,
      isGroup: true,
      participants: const [
        CallParticipant(
          userId: 'host@example.com',
          displayName: 'Host User',
          role: CallParticipantRole.host,
          status: CallParticipantStatus.connected,
        ),
        CallParticipant(
          userId: 'local@example.com',
          displayName: 'Local User',
          status: CallParticipantStatus.connected,
        ),
      ],
      createdAt: DateTime.now(),
    );

    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'LocalFirebaseUid',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
        participantMediaStates: const [
          RtcParticipantMediaState(
            participantId: 'local@example.com',
            isLocal: true,
            isVideoEnabled: false,
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const GroupCallScreen(
            callId: 'group-local-alias',
            groupName: 'Team Standup',
            callType: CallType.video,
          ),
        ),
      ),
    );

    await tester.drag(find.byType(GridView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Local User (You)'), findsOneWidget);
    expect(find.text('Host User (You)'), findsNothing);
  });

  testWidgets('GroupCallScreen hides participants who have left or declined', (tester) async {
    final activeCall = Call(
      id: 'group-2',
      callerId: 'user-host',
      callerName: 'Team Standup',
      calleeIds: const ['user-left', 'user-declined'],
      type: CallType.video,
      status: CallStatus.active,
      isGroup: true,
      participants: [
        CallParticipant(
          userId: 'user-host',
          displayName: 'Host User',
          role: CallParticipantRole.host,
          status: CallParticipantStatus.connected,
          joinedAt: DateTime.now(),
        ),
        const CallParticipant(
          userId: 'user-left',
          displayName: 'Leaver User',
          status: CallParticipantStatus.left,
        ),
        const CallParticipant(
          userId: 'user-declined',
          displayName: 'Declined User',
          status: CallParticipantStatus.declined,
        ),
      ],
      createdAt: DateTime.now(),
    );

    callsBloc.emitState(
      CallsState(
        status: CallsStatus.active,
        currentUserId: 'user-host',
        activeCall: activeCall,
        rtcConnectionState: RtcConnectionState.connected,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<CallsBloc>.value(
          value: callsBloc,
          child: const GroupCallScreen(
            callId: 'group-2',
            groupName: 'Team Standup',
            callType: CallType.video,
          ),
        ),
      ),
    );

    expect(find.text('1 participants'), findsOneWidget);
    expect(find.text('Host User (You)'), findsOneWidget);
    expect(find.text('Leaver User'), findsNothing);
    expect(find.text('Declined User'), findsNothing);
  });

  testWidgets(
    'GroupCallScreen renders >2 participants with long emails in 2-column grid without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final activeCall = Call(
        id: 'group-multi',
        callerId: 'user-host',
        callerName: 'Team Standup',
        calleeIds: const ['user-1', 'user-2', 'user-3'],
        type: CallType.video,
        status: CallStatus.active,
        isGroup: true,
        participants: [
          CallParticipant(
            userId: 'user-host',
            displayName: 'hostverylongemail123@gmail.com',
            role: CallParticipantRole.host,
            status: CallParticipantStatus.connected,
            joinedAt: DateTime.now(),
          ),
          const CallParticipant(
            userId: 'user-1',
            displayName: 'jeksonshar+005@gmail.com',
            status: CallParticipantStatus.ringing,
          ),
          const CallParticipant(
            userId: 'user-2',
            displayName: 'anotherparticipant456@gmail.com',
            status: CallParticipantStatus.connected,
          ),
          const CallParticipant(
            userId: 'user-3',
            displayName: 'thirdparticipant789@gmail.com',
            status: CallParticipantStatus.connected,
          ),
        ],
        createdAt: DateTime.now(),
      );

      callsBloc.emitState(
        CallsState(
          status: CallsStatus.active,
          currentUserId: 'user-host',
          activeCall: activeCall,
          rtcConnectionState: RtcConnectionState.connected,
          isMicrophoneMuted: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BlocProvider<CallsBloc>.value(
            value: callsBloc,
            child: const GroupCallScreen(
              callId: 'group-multi',
              groupName: 'Team Standup',
              callType: CallType.video,
            ),
          ),
        ),
      );

      expect(find.text('4 participants'), findsOneWidget);
      expect(find.text('hostverylongemail123@gmail.com (You)'), findsOneWidget);
      expect(find.text('Calling...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
