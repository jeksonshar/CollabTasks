import 'package:bloc_test/bloc_test.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_bloc.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_event.dart';
import 'package:collab_tasks/features/auth/ui/auth_bloc/auth_state.dart';
import 'package:collab_tasks/features/auth/ui/auth_screen/auth_screen.dart';
import 'package:collab_tasks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late _MockAuthBloc authBloc;

  setUpAll(() => registerFallbackValue(const AuthSubscriptionStarted()));

  setUp(() {
    authBloc = _MockAuthBloc();
    when(() => authBloc.add(any())).thenReturn(null);
    when(() => authBloc.close()).thenAnswer((_) async {});
    whenListen(authBloc, const Stream<AuthState>.empty(), initialState: const AuthState());
  });

  testWidgets('keeps auth input and actions usable in a short viewport with IME', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 480);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<AuthBloc>.value(value: authBloc, child: const AuthScreen()),
      ),
    );

    final email = find.byType(TextFormField).first;
    await tester.enterText(email, 'person@example.com');
    await tester.tap(email);
    tester.view.viewInsets = const FakeViewPadding(bottom: 230);
    await tester.pumpAndSettle();

    expect(tester.widget<TextFormField>(email).controller!.text, 'person@example.com');
    expect(tester.binding.focusManager.primaryFocus?.hasFocus, isTrue);

    final submitLabel = find.text(
      AppLocalizations.of(tester.element(find.byType(AuthScreen)))!.authSignIn,
    );
    await tester.scrollUntilVisible(submitLabel, 120, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.getRect(submitLabel).bottom, lessThanOrEqualTo(250));
    expect(tester.takeException(), isNull);
  });
}
