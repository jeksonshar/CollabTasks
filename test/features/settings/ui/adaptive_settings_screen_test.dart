import 'package:bloc_test/bloc_test.dart';
import 'package:collab_tasks/features/auth/domain/entities/auth_user.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_bloc.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_event.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_state.dart';
import 'package:collab_tasks/features/auth/ui/lock_bloc/lock_bloc.dart';
import 'package:collab_tasks/features/auth/ui/lock_bloc/lock_event.dart';
import 'package:collab_tasks/features/auth/ui/lock_bloc/lock_state.dart' as lock;
import 'package:collab_tasks/features/auth/ui/profile_screen/profile_screen.dart';
import 'package:collab_tasks/features/settings/domain/models/theme_preference.dart';
import 'package:collab_tasks/features/settings/ui/blocs/locale_cubit/locale_cubit.dart';
import 'package:collab_tasks/features/settings/ui/blocs/theme_bloc/theme_bloc.dart';
import 'package:collab_tasks/features/settings/ui/blocs/theme_bloc/theme_event.dart';
import 'package:collab_tasks/features/settings/ui/blocs/theme_bloc/theme_state.dart';
import 'package:collab_tasks/features/settings/ui/screens/settings_screen/settings_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _MockLocaleCubit extends MockCubit<Locale?> implements LocaleCubit {}

class _MockThemeBloc extends MockBloc<ThemeEvent, ThemeState> implements ThemeBloc {}

class _MockLockBloc extends MockBloc<LockEvent, lock.LockState> implements LockBloc {}

void main() {
  late _MockAuthBloc authBloc;
  late _MockLocaleCubit localeCubit;
  late _MockThemeBloc themeBloc;
  late _MockLockBloc lockBloc;

  setUp(() {
    authBloc = _MockAuthBloc();
    localeCubit = _MockLocaleCubit();
    themeBloc = _MockThemeBloc();
    lockBloc = _MockLockBloc();

    whenListen(
      authBloc,
      const Stream<AuthState>.empty(),
      initialState: const AuthState(
        status: AuthStatus.authenticated,
        user: AuthUser(id: 'user-1', email: 'user@example.com', isEmailVerified: true),
      ),
    );
    whenListen(localeCubit, const Stream<Locale?>.empty(), initialState: null);
    whenListen(
      themeBloc,
      const Stream<ThemeState>.empty(),
      initialState: const ThemeState(themePreference: ThemePreference(mode: AppThemeMode.system)),
    );
    whenListen(
      lockBloc,
      const Stream<lock.LockState>.empty(),
      initialState: const lock.LockState(status: lock.LockStatus.idle),
    );
  });

  Widget buildTestable(Widget child) => MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>.value(value: authBloc),
      BlocProvider<LocaleCubit>.value(value: localeCubit),
      BlocProvider<ThemeBloc>.value(value: themeBloc),
      BlocProvider<LockBloc>.value(value: lockBloc),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );

  testWidgets('bounds settings controls and allows scrolling on a wide window', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 420);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestable(const SettingsScreen()));
    final listRect = tester.getRect(find.byType(ListView));
    expect(listRect.width, 420);
    expect(listRect.center.dx, 600);
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('bounds the profile column on a wide window', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 420);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestable(const ProfileScreen()));
    final scrollRect = tester.getRect(find.byType(SingleChildScrollView));
    expect(scrollRect.width, 420);
    expect(scrollRect.center.dx, 600);
    expect(find.text('user@example.com'), findsOneWidget);
    final scrollable = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(scrollable.first).position.maxScrollExtent,
      greaterThan(0),
    );
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
