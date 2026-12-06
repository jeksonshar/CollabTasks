# Plan: Adaptive UI for Android Tier 3 and Resizable Windows

- **ID:** 0016
- **Status:** In Progress — Steps 1–5 complete; Steps 1–4 manual results recorded; display-feature bounds and
  unavailable-device checks pending
- **Created:** 2026-12-01
- **Goal:** Adapt CollabTasks critical user flows to available window constraints, meet the applicable Android Tier 3
  baseline, and remain functional in resizable iPadOS windows while preserving user state.

## Scope

- Centralize presentation-only responsive decisions and apply them to primary navigation, app bars, readable content
  columns, forms, dialogs, group screens, chat screens, call screens, and call resource lifecycle.
- Preserve Bloc/Cubit state, presentation state, text, focus, keyboard state, and scroll position across rotation,
  fold/unfold, and window resize.
- Cover Android Tier 3 configuration/continuity, multi-window, multi-resume/resource, camera preview, and external input
  criteria applicable to CollabTasks. Media projection is not used by the reviewed flows and is N/A.
- Account for iPadOS compact/regular window sizes, safe areas, and resizing by measuring the available window rather
  than the device type or orientation.
- Do not preserve local state across switching Home/Groups/Settings tabs; tab-switch state behavior is explicitly
  outside this plan. Do not add an `IndexedStack` for this purpose.
- Do not add multipane layouts, device/model-specific branches, new dependencies, or platform configuration changes
  without evidence and a separately approved scope update.
- Plan 0015 is complete. User-reported PiP scenarios remain a regression baseline and are not treated as verification of
  tablet, Fold, resize, or multi-window layouts.
- Flutter tests have stalled in the agent runner. The user runs planned Flutter tests in PowerShell; the agent must not
  launch Flutter tests, builds, or code generation.

## Approved architecture decisions

### Window measurement and layout selection

- Select layout from the constraints available to the widget. Use local `LayoutBuilder` constraints for component-level
  decisions, such as app bar actions or a content column. Use `MediaQuery.sizeOf` only when a decision applies to the
  app window as a whole.
- Do not infer layout from device model, device category, or orientation. Height-sensitive layouts use the actual
  available height and insets; this plan introduces no global fixed-height breakpoint.
- Keep a single content column at all widths. Wide windows may use a `NavigationRail`, but do not introduce simultaneous
  list/detail panes.

### Breakpoints and width limits

- **320 dp compact-action cutoff:** use an overflow menu below 320 dp and direct actions at or above 320 dp. This is
  grounded in `ChatScreen`'s existing threshold and `chat_screen_test.dart` coverage at 280 dp and 360 dp. Replace the
  unrelated approximately 152 dp `TasksAppBar` threshold with the shared decision. Apply the same behavior to group
  chat.
- **480 dp navigation cutoff:** use `NavigationBar` below 480 dp and `NavigationRail` at or above 480 dp. The proposed
  value is derived from a 72 dp rail, a 360 dp minimum content width evidenced by existing tests and the Custom 360dp
  profile, and 24 dp gutters on each side: 72 + 360 + 48 = 480 dp. Verify behavior at the threshold; this is a
  CollabTasks design choice, not an Android or Apple requirement. It also keeps the reported 443 dp Fold profile in
  compact navigation and the reported 851 dp unfolded profile in rail navigation, subject to confirming the active AVD
  configuration and measuring the actual app window.
- Do not introduce 600 dp or 840 dp breakpoints without evidence from measured content constraints and tests.
- Centralize the existing **420 dp form maximum** from `AuthScreen` and **700 dp readable/editor maximum** from
  `TaskDialog`. These are max-width tokens, not breakpoints. Center bounded content in wider windows. Compute message
  bubble width from the local chat column rather than the full `MediaQuery` window.

### Responsive UI infrastructure

- Place shared presentation infrastructure in `lib/core/ui/responsive/`, alongside existing shared UI code.
- Keep the API limited to shared breakpoints, a constraints-aware layout builder/window information, and Android
  display-feature information where needed. It must contain no business rules, Bloc ownership, persistence, device-model
  detection, or platform plugin dependency.

### Navigation, state, and controllers

- Preserve the current Home, Groups, and Settings destinations. Use a bottom navigation bar in compact windows and a
  rail in wider windows; actions remain available, moving into an overflow menu when space is limited.
- Keep Bloc/Cubit providers above responsive branches when their state must survive a layout change. A responsive
  rebuild must not recreate the active screen's Bloc/Cubit.
- Keep short-lived presentation state and controllers owned by their existing `StatefulWidget`; do not recreate
  controllers during ordinary rebuilds. Preserve typed text, focus, and keyboard state through configuration changes.
- Preserve scroll position through rotation, fold/unfold, and resize. Use stable list keys/scroll ownership; if item
  geometry changes, preserve a meaningful item anchor and offset.
- Do not extend these requirements to tab-switch retention; tab switching remains out of scope.

### Insets, keyboard, and fold features

- Respect system insets with `SafeArea` and the window's reported padding. Avoid applying the same inset twice.
- Handle the keyboard from `MediaQuery.viewInsets` and the remaining height. Forms and dialogs must keep fields and
  actions reachable in short windows by scrolling or fitting to available constraints; do not invent a global height
  breakpoint.
- On Android, use Flutter's `MediaQuery.displayFeatures` when present. Keep critical controls and content out of
  obstructing hinge/cutout bounds; account for fold feature type/state without model-specific code. If no feature is
  reported, use the ordinary window layout. Do not add an iOS dependency for hinge information.

### Camera and microphone in multi-window

- Keep resource coordination in the existing call/RTC lifecycle layer, separate from responsive widgets.
- Preserve the distinction between user intent (for example, camera manually disabled) and temporary resource
  availability. Release camera/microphone when the resource is actually unavailable or must be yielded, represent
  temporary unavailability in UI, and restore the prior user choice when access returns.
- Do not end an active call because the window resized, rotated, folded/unfolded, or lost top focus. Retain active call
  and microphone state.
- First use the existing Flutter lifecycle and RTC signals. Add a native/platform callback only if device verification
  demonstrates that those signals cannot correctly identify resource loss/regain; obtain a scope update before adding
  platform files.

## Device and profile matrix

| Device/profile    | OS and API                         | Architecture | Type            | Known parameters                                                                                         |
|:------------------|:-----------------------------------|:-------------|:----------------|:---------------------------------------------------------------------------------------------------------|
| Custom 360dp      | Android 14, API 34                 | x86_64       | Emulator        | 360 dp profile                                                                                           |
| Google Pixel 9a   | Android 17, API shown as 37.2-ext… | arm64        | Physical device | Do not infer exact API or window width from the shortened string                                         |
| Medium Phone      | Android 9, API 28                  | x86_64       | Emulator        | —                                                                                                        |
| Pixel 10 Pro      | Android 16, API 36.1               | x86_64       | Emulator        | —                                                                                                        |
| Pixel 10 Pro Fold | Android 17, API 37.0               | x86_64       | Emulator        | User confirmed active AVD provides folded/unfolded states; reported app `Size` values are recorded below |
| Pixel Tablet      | Android 16, API 36.0               | x86_64       | Emulator        | 2560 × 1600 px, 320 dpi, profile size 1280 × 800 dp                                                      |

The user previously confirmed that Pixel 10 Pro supports split-screen and changing the virtual display's dp size. On
2026-12-06, the user confirmed that the active Pixel 10 Pro Fold AVD provides folded/unfolded states and reported
`Size(443.1, 969.8)` folded and `Size(851.7, 882.9)` unfolded. These are reported app `Size` values; they do not
confirm physical Fold, hinge, or camera behavior. In every profile, measure and record the actual app area because
system bars and window mode can reduce it.

Bluetooth keyboard and Bluetooth mouse are available. Trackpad and stylus are unavailable. No physical Fold, physical
tablet, Tri-fold, or iPad was reported available. Pixel Tablet is an emulator and does not count as a physical tablet.
An emulator does not verify a physical hinge or physical camera.

## Implementation steps and exact files

### Step 1 — Add responsive UI API and adapt navigation/app bars

**Implementation status:** Source changes and focused widget tests are written. The user reports all five Step 1 widget
test files passed in PowerShell. The agent did not run Flutter tests. These widget-test results do not constitute manual
device or window-configuration verification.

**Source files**

- `lib/core/ui/responsive/responsive_breakpoints.dart` — new shared 320/480 dp and max-width tokens.
- `lib/core/ui/responsive/responsive_layout_builder.dart` — new constraints-aware presentation builder.
- `lib/features/tasks/ui/screens/main_screen/main_screen.dart` — switch between bottom navigation and rail while keeping
  the selected screen and its state stable across layout changes; do not change tab-switch state behavior.
- `lib/features/tasks/ui/screens/home_screen/components/task_app_bar_component.dart` — use the shared compact-action
  cutoff.
- `lib/features/chats/ui/screens/chat_screen.dart` — consume the shared compact-action cutoff.
- `lib/features/chats/ui/screens/group_chat_screen.dart` — add equivalent compact actions for the group chat.

**Tests to add or update**

- Add `test/core/ui/responsive/responsive_layout_builder_test.dart` for constraints and 320/480 boundary selection.
- Add `test/ui/screens/main_screen_adaptive_test.dart` for navigation branch, selected destination, and state retention
  across width changes (not tab-switch retention).
- Update `test/ui/screens/home_tasks_screen_test.dart` for the shared toolbar threshold and threshold edges.
- Update `test/features/chats/ui/chat_screen_test.dart` for the shared threshold and retained input/focus during resize.
- Add `test/features/chats/ui/group_chat_screen_test.dart` for compact menu actions, wide actions, long title, and
  resize continuity.

### Step 2 — Bound readable content and adapt screen-level columns

**Implementation status:** Source changes and focused tests are written. The user reports all five Step 2 test files
pass
in PowerShell. The agent did not run Flutter tests. This does not confirm manual device/window configurations.

**Source files**

- `lib/features/tasks/ui/screens/home_screen/home_tasks_screen.dart`
- `lib/features/chats/ui/screens/components/message_bubble.dart`
- `lib/features/working_groups/ui/screens/working_groups_screen.dart`
- `lib/features/working_groups/ui/screens/working_group_details_screen.dart`
- `lib/features/working_groups/ui/screens/working_group_task_details_screen.dart`
- `lib/features/settings/ui/screens/settings_screen/settings_screen.dart`
- `lib/features/auth/ui/profile_screen/profile_screen.dart`
- `lib/features/calls/ui/screens/call_history_screen.dart`

Use the approved max-width tokens where appropriate; keep video/call media surfaces full-window and keep list/task/chat
content readable.

**Tests to add or update**

- Update `test/ui/screens/home_tasks_screen_test.dart` for compact and wide content bounds.
- Update `test/features/chats/ui/chat_screen_test.dart` for message bubbles sized from the local chat column.
- Update `test/features/calls/ui/call_history_screen_test.dart` for bounded rows and resize behavior.
- Add `test/features/working_groups/ui/adaptive_group_screens_test.dart` for group list, details, task details, and
  tab/action reachability at compact/wide widths.
- Add `test/features/settings/ui/adaptive_settings_screen_test.dart` for settings/profile column bounds and scrolling.

### Step 3 — Adapt forms/dialogs to keyboard and short windows

**Implementation status:** Complete. The user reports that all five focused Flutter test files listed below passed in
PowerShell. Flutter tests were not run by the agent. These widget tests do not imply manual device/window
verification.

**Source files**

- `lib/features/auth/ui/auth_screen/auth_screen.dart`
- `lib/features/tasks/ui/dialogs/task_dialog/task_dialog.dart`
- `lib/features/tasks/ui/dialogs/task_dialog/ui_components/task_formatter_editor_section.dart`
- `lib/features/chats/ui/screens/components/message_input_field.dart`
- `lib/features/working_groups/ui/dialogs/create_group_dialog.dart`
- `lib/features/working_groups/ui/dialogs/edit_group_dialog.dart`
- `lib/features/working_groups/ui/dialogs/invite_participant_dialog.dart`

Keep existing controller ownership; ensure keyboard insets, scroll-to-field, and dialog actions work within available
height.

**Tests to add or update**

- Add `test/features/auth/ui/auth_screen_adaptive_test.dart` for short viewport, IME, and text/focus retention.
- Add `test/features/tasks/ui/task_dialog_adaptive_test.dart` for max width, short height, IME, and editor/field scroll.
- Add `test/features/working_groups/ui/group_dialogs_adaptive_test.dart` for create/edit/invite dialogs under keyboard
  and constrained height.
- Update `test/features/chats/ui/chat_screen_test.dart` and `test/features/chats/ui/group_chat_screen_test.dart` for
  draft text, focus, and send controls with IME/resize.

### Step 4 — Handle display features and call resource lifecycle

**Implementation status:** Complete. Call layouts consume framework-reported display-feature bounds, and focus-loss
events yield and restore video capture while retaining the microphone choice. The user reports all three focused
Flutter test commands below passed in PowerShell. The agent did not run Flutter tests or builds. No device/window
verification is implied.

**Source files**

- `lib/core/ui/responsive/display_feature_layout.dart` — new helper for framework-reported display-feature bounds; no
  plugin or model detection.
- `lib/features/calls/ui/screens/direct/audio_call_screen.dart`
- `lib/features/calls/ui/screens/direct/video_call_screen.dart`
- `lib/features/calls/ui/screens/group/group_call_screen.dart`
- `lib/features/calls/ui/blocs/calls_bloc.dart`

Base call composition on available width/height, keep controls reachable, and coordinate temporary camera/microphone
unavailability with existing call state and RTC service.

**Tests to add or update**

- Add `test/core/ui/responsive/display_feature_layout_test.dart` for no-feature, fold, hinge, and obstructing cutout
  data.
- Update `test/features/calls/ui/video_and_group_call_screens_test.dart` for compact/wide/short call windows,
  fold-feature bounds, and accessible controls.
- Update `test/features/calls/ui/calls_bloc_test.dart` for temporary resource loss/regain and preservation of manual
  camera/microphone choices.

### Step 5 — Synchronize documentation and close verification records

**Implementation status:** Documentation is synchronized with the approved architecture and implementation. Focused
Steps 1–4 tests passed in PowerShell per user report. User-reported manual results for Steps 1–3 are recorded below.
Remaining manual device/window, trackpad/stylus, hinge-bounds, and iPadOS checks remain unverified; widget tests are
not device verification. Physical Pixel 9a audio/video call focus behavior has user-reported results below.

**Documentation files**

- `docs/architecture.md` — shared responsive API, constraints, breakpoints, state and inset rules.
- `docs/features/adaptive_ui.md` — new cross-cutting presentation feature document using `docs/features/template.md`,
  including behavior-to-test mapping and device verification table.
- `docs/features/working_groups.md` — responsive group screens and dialog behavior.
- `docs/features/calls.md` — adaptive call layout and verified/not-verified lifecycle/resource cases.

**Verification record**

- Update this plan's step status, checks, device results, and known limitations.
- Update `docs/memory/handoff.md` after each completed approved implementation step and before user-run long checks.
  Record the completed step, next action, changed paths, test commands for the user, and any unverified device
  scenarios.

## Manual verification matrix and acceptance checks

| Scenario                                        | Proposed profile                                                                            | Acceptance / evidence to record                                                                                                                                                                       |
|:------------------------------------------------|:--------------------------------------------------------------------------------------------|:------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Compact and wide navigation/actions             | Custom 360dp; Pixel 10 Pro resized at 319/320/321 and 479/480/481 dp where supported        | No overflow or inaccessible actions; record actual app-window constraints.                                                                                                                            |
| Phone orientations and full-window behavior     | Pixel 9a physical; Custom 360dp and Medium Phone emulators                                  | Portrait and landscape, no imposed letterboxing, content fits; preserve scope state. Record actual window area.                                                                                       |
| Split-screen and resize                         | Pixel 10 Pro, whose split-screen and virtual dp resize the user confirmed; Pixel Tablet AVD | Verify each critical flow at multiple actual app-window sizes and orientations. Do not infer window size from profile dimensions.                                                                     |
| Fold/unfold                                     | Pixel 10 Pro Fold AVD                                                                       | Fold and Unfold in portrait and landscape reported passed; screen/action access and text/selection/scroll continuity checked. `MediaQuery.displayFeatures` failed, so hinge bounds remain unverified. |
| Tablet profile                                  | Pixel Tablet Android 16 AVD                                                                 | Use the stated 1280 × 800 dp profile, but measure actual app area with system UI/windowing. This is emulator verification only.                                                                       |
| Text and scroll continuity                      | Tasks, dialogs, chats, groups, call history; compact/wide and configuration combinations    | Text, focus/keyboard, scroll position, selected screen, active call, and user media choices survive rotation/fold/resize. Tab-switch preservation is out of scope.                                    |
| Keyboard and mouse                              | Pixel 9a physical with available Bluetooth keyboard and mouse                               | Bluetooth keyboard switching, text/focus retention, mouse click, selection, and scroll reported verified. Trackpad and stylus unavailable/not verified.                                               |
| Camera/microphone multi-window resource handoff | Pixel 9a physical                                                                           | User reports live-call continuity through focus loss/return, video camera release/restore, and retained camera/microphone choices; microphone resource release itself was not reported.               |
| iPadOS window behavior                          | No iPad/iOS device listed                                                                   | Not verified unless a suitable iPad becomes available; Android Pixel Tablet does not substitute.                                                                                                      |

### User-reported manual results — Step 1 (2026-12-06)

- **Navigation and visible actions:** Tasks, Groups, and Settings screens were reported fully displayed with navigation
  and visible actions available on Custom 360dp (`Size(360.0, 776.0)`), Pixel 10 Pro (`Size(426.7, 952.0)`), Pixel
  10 Pro Fold (`Size(443.1, 969.8)` folded; `Size(851.7, 882.9)` unfolded), Pixel Tablet (`Size(1280.0, 800.0)`),
  and Medium Phone (`Size(411.4, 866.3)`). The same screen/action accessibility was reported on physical Google Pixel
  9a; no `Size` value was supplied for that device.
- **Action cutoff on Pixel 10 Pro:** The user reports testing 319/320/321 dp configurations corresponding to
  957/960/963 px. Compact actions were available from the menu at 319 dp; direct actions were available at 320 and
  321 dp. The menu opened and its items remained visible and tappable without clipping.
- **Navigation cutoff on Pixel 10 Pro:** The user reports testing 479/480/481 dp configurations corresponding to
  1437/1440/1443 px. Bottom navigation appeared at 479 dp; NavigationRail appeared at 480 and 481 dp. The selected
  screen remained selected across the layout change.
- **Selection and chat draft continuity:** A selected group and its current screen remained after crossing 480 dp in
  both directions. A typed chat message remained after a width change. Compact chat menus exposed their actions and
  wide chat layouts showed direct actions.
- **Split-screen and orientation behavior (Pixel 10 Pro):** The user subsequently reported testing split-screen and
  portrait/landscape. As the app window narrowed, crowded actions moved to the compact menu and navigation used the
  bottom NavigationBar; at wider sizes, actions appeared directly and NavigationRail appeared at a still wider size.
  The bottom NavigationBar/NavigationRail transition also followed orientation changes. Tasks, Groups, and Settings
  remained fully displayed with navigation and visible actions accessible. The user reports Pixel 10 Pro physical
  display size `1280×2856 px`; portrait `Size(426.7, 952.0) dp`; landscape `Size(952.0, 426.7) dp`. Reported
  split-screen sizes, in the order supplied, were landscape `Size(800.0, 426.7)`, `Size(344.0, 426.7)`,
  `Size(497.0, 426.7)`, `Size(650.0, 426.7)`, `Size(800.0, 426.7) dp`; portrait `Size(426.7, 800.0)`,
  `Size(426.7, 326.7)`, `Size(426.7, 471.0)`, `Size(426.7, 615.3)`, `Size(426.7, 800.0) dp`. Local
  `constraints.maxWidth`/`maxHeight` values per state were not supplied. For the root `MainScreen` responsive builder,
  which wraps the screen's `Scaffold`, these `MediaQuery` dimensions are the relevant app-window constraints. Inner
  component builders such as the AppBar can receive narrower local constraints; their numeric values were not logged,
  while the reported compact/direct action behavior was checked visually.
- **Limits of this report:** The report does not state that Fold display-feature bounds were inspected. It does not
  verify keyboard behavior, physical input, camera/microphone focus handoff, or iPadOS. Pixel Tablet and Fold results
  are emulator results only.

### User-reported manual results — Step 2 (2026-12-06)

- **Custom 360dp, Android 14/API 34 emulator:** Tasks, Chat, Working Groups, group details, task details,
  Settings/Profile,
  and Call History were reported to pass in portrait and landscape. The profile was not wide enough for the wide-content
  width check, so that check was not performed there. Chat bubbles stayed tied to the chat column and did not stretch
  across the whole window. Lists and actions remained accessible without horizontal overflow. Scrolling and subsequent
  reported window-size changes left the list in a meaningful, scrollable position.
- **Pixel Tablet, Android 16/API 36.0 emulator:** The same listed screens were reported to pass in portrait and
  landscape. On the wide window, form content was measured at approximately 420 dp maximum and readable/editor content
  at approximately 700 dp maximum; task, group, and call-history rows remained readable. Chat bubbles stayed within the
  local chat column. The user reports list scroll position remained meaningful and scrollable after window-size changes.
- **Pixel 10 Pro, Android 16/API 36.1 emulator:** The same listed screens were reported to pass in portrait and
  landscape. In the wide landscape check, form content was measured at approximately 420 dp maximum and readable/editor
  content at approximately 700 dp maximum; task, group, and call-history rows remained readable. Chat bubbles stayed
  within the local chat column. The user reports list scroll position remained meaningful and scrollable after
  window-size changes.
- **Google Pixel 9a, Android 17 physical device:** The same listed screens were reported to pass in portrait and
  landscape. In landscape, form content was measured at approximately 420 dp maximum and readable/editor content at
  approximately 700 dp maximum; task, group, and call-history rows remained readable. Chat bubbles stayed within the
  local chat column. The user reports list scroll position remained meaningful and scrollable after window-size changes.
- **Limits of this report:** No per-screen/per-state `Size` values or exact measured content widths beyond the
  approximate
  420/700 dp checks were supplied. The report does not cover the Medium Phone or Fold AVD for Step 2, keyboard-open
  states, physical input, Fold display-feature bounds, camera/microphone focus handoff, or iPadOS. Pixel Tablet and Fold
  remain emulator evidence, not physical-device verification.

### User-reported manual results — Step 3 (2026-12-06)

- **Forms and dialogs:** On Pixel 10 Pro, Custom 360dp, and physical Pixel 9a, the user reports checking the login form,
  Add/Edit Task dialog, and create/edit/invite group dialogs in ordinary and short-window or split-screen modes, in
  portrait and landscape. With the software keyboard open, the focused field remained visible, lower fields remained
  reachable by scrolling, confirm/cancel actions stayed clear of the keyboard and system panels, and dialogs stayed
  within the window.
- **Text, focus, and scroll:** Entered test text and scroll position were reported preserved after scrolling and
  rotating the device. The report does not provide per-form window dimensions or explicitly describe preserving state
  across every split-screen resize.
- **Bluetooth keyboard:** On physical Pixel 9a, text entry, focus, and entered text were reported preserved while
  connecting/disconnecting the Bluetooth keyboard and switching between hardware and software keyboard without
  restarting the app; both switch directions were checked.
- **Bluetooth mouse:** On physical Pixel 9a, clicks on visible actions, text selection, and scrolling were reported
  working.
- **Limits of this report:** Exact app-window `Size` values were not supplied. Trackpad and stylus were unavailable and
  are not verified. This does not verify iPadOS, physical Fold/hinge, camera/microphone focus handoff, or configurations
  beyond those listed.

### User-reported manual results — Step 4 (2026-12-07)

- **Fold AVD states and continuity:** On the Pixel 10 Pro Fold AVD, the user reports switching Fold → Unfold → Fold.
  Tasks, Chat, Groups, forms, and task details were checked in both postures. Text entered before the posture change,
  selected screen, and scroll position reportedly remained after the change. Fold and Unfold were also checked in both
  portrait and landscape orientations, and the checks passed. Calls were checked in Unfold at
  `Size(851.7, 882.9)` (`constraints.maxWidth=851.6923076923077`, `constraints.maxHeight=882.8717948717949`) and Fold
  at `Size(443.1, 969.8)` (`constraints.maxWidth=443.0769230769231`, `constraints.maxHeight=969.8461538461538`).
  Call controls were reported accessible in both states.
- **Display features:** Evaluating `MediaQuery.displayFeatures` in DevTools produced “Expression compilation error”
  in both postures. No feature type, state, or bounds were obtained. Therefore the AVD's report/absence of a feature
  and hinge avoidance by bounds remain unverified; do not interpret the expression error as an empty feature list.
- **Physical call focus:** On the physical Google Pixel 9a, the user reports testing real audio and video calls while
  switching to another app and returning. The call continued and UI stayed current; video capture was released and
  restored, and the user's camera and microphone choices were retained. Microphone capture release itself was not
  reported.
- **Limits of this report:** Fold posture, fold/unfold continuity, and call layout results are emulator evidence. The
  physical Pixel 9a report covers call focus behavior, not Fold/hinge geometry. No physical Fold, tablet, tri-fold,
  trackpad, stylus, or iPad verification is implied.

- [ ] Critical flows fill the available window and remain functional at compact, wide, short, rotated, resizable, and
  applicable folded/unfolded constraints.
- [ ] No critical action is clipped or lost; content width is bounded where full-width text harms readability.
- [ ] Rotation/fold/unfold/resize preserve Bloc/Cubit state, presentation state, controllers, scroll position, text,
  focus, keyboard state, and active call state. No tab-switch continuity claim is made.
- [ ] Insets and keyboard leave form fields and actions reachable. Report actual device/window configuration for every
  manual check.
- [ ] Android display-feature bounds are read and checked against call content when reported; the Pixel Fold AVD
  `displayFeatures` evaluation currently fails, so hinge avoidance remains unverified.
- [x] On physical Pixel 9a, live audio/video call continuity across focus loss/return, video camera release/restore, and
  retained camera/microphone choices are user-reported. Microphone resource release itself was not reported.
- [x] Tier 3 mouse/keyboard/stylus criteria are reported separately. Trackpad and stylus are unavailable in the current
  inventory and remain not verified.
- [ ] Pixel Tablet emulator results are not described as physical tablet results. Fold AVD results are not described as
  physical Fold, hinge, or camera verification.
- [ ] Existing PiP regression tests remain intact. User-reported PiP confirmation: Android 9–10 audio PiP entry; Android
  9 direct/group PiP termination; Android 11, 14, and 17 direct/group PiP scenarios. These results do not satisfy
  adaptive window, tablet, Fold, or multi-window checks.
- [ ] The user runs Flutter tests in PowerShell; no Flutter tests/builds/code generation are launched by the agent
  runner.
- [ ] Platform config remains outside scope unless a concrete blocker is demonstrated; any needed config change requires
  a new approved file scope before dependent UI work.

## Risks and open questions

- Pixel 10 Pro 320/480 dp boundary behavior is reported verified for Step 1. Full-window and split-screen `Size`
  readings are recorded above and are the relevant window bounds for the root `MainScreen` responsive builder. Numeric
  local constraints inside the AppBar were not supplied; the action behavior itself was reported verified.
- Available window dimensions can be smaller than profile dimensions because of system panels, keyboard, or windowing
  mode; record actual constraints.
- Pixel 10 Pro Fold AVD folded/unfolded support and UI/state checks are user-reported. `MediaQuery.displayFeatures`
  failed to compile in DevTools in both postures, so it is unknown whether Flutter receives bounds; physical hinge
  behavior remains unverified.
- Split-screen and portrait/landscape behavior are now reported verified qualitatively on Pixel 10 Pro. Their actual
  app `Size` values are recorded above. The root navigation builder uses the available screen constraints; nested
  component constraints can differ from the full-window `Size`.
- Physical Pixel 9a call focus behavior is user-reported in Step 4. Video capture release/restore and choice retention
  were observed; microphone capture release itself was not reported.
- No physical tablet, physical Fold, Tri-fold, trackpad, stylus, or iPad is available in the stated inventory; mark
  those checks not verified.
- If Flutter/RTC lifecycle signals do not identify actual exclusive-resource loss/regain, pause and propose a scoped
  platform change rather than adding one implicitly.

## Recovery checkpoint

- **Last completed step:** Step 5 documentation sync and verification record; Steps 1–4 focused test suites passed per
  user report.
- **Current step:** Implementation and documentation steps are complete. User-reported manual results for Steps 1–4 are
  recorded above; remaining manual verification is separate from widget tests.
- **Next action:** Retry `MediaQuery.displayFeatures` inspection (or record the specific DevTools limitation and leave
  hinge avoidance unverified). Then close the available-device matrix, retaining
  physical Fold/tablet, tri-fold, trackpad/stylus, and iPadOS scenarios as not verified.
- **Changed or uncommitted files:** source and test paths for Steps 1–4 listed above; Step 5 documentation paths listed
  above; this plan; and `docs/memory/handoff.md`.
- **PowerShell test commands:**
- Step 1 (passed per user report):
    - `flutter test test/core/ui/responsive/responsive_layout_builder_test.dart`
    - `flutter test test/ui/screens/main_screen_adaptive_test.dart`
    - `flutter test test/ui/screens/home_tasks_screen_test.dart`
    - `flutter test test/features/chats/ui/chat_screen_test.dart`
    - `flutter test test/features/chats/ui/group_chat_screen_test.dart`
- Step 2 (passed per user report):
    - `flutter test test/ui/screens/home_tasks_screen_test.dart`
    - `flutter test test/features/chats/ui/chat_screen_test.dart`
    - `flutter test test/features/calls/ui/call_history_screen_test.dart`
    - `flutter test test/features/working_groups/ui/adaptive_group_screens_test.dart`
    - `flutter test test/features/settings/ui/adaptive_settings_screen_test.dart`
- Step 3 (passed per user report):
    - `flutter test test/features/auth/ui/auth_screen_adaptive_test.dart`
    - `flutter test test/features/tasks/ui/task_dialog_adaptive_test.dart`
    - `flutter test test/features/working_groups/ui/group_dialogs_adaptive_test.dart`
    - `flutter test test/features/chats/ui/chat_screen_test.dart`
    - `flutter test test/features/chats/ui/group_chat_screen_test.dart`
- Step 4 (passed per user report):
    - `flutter test test/core/ui/responsive/display_feature_layout_test.dart`
    - `flutter test test/features/calls/ui/video_and_group_call_screens_test.dart`
    - `flutter test test/features/calls/ui/calls_bloc_test.dart`
- **User-reported test results:** all five Step 1 widget test files passed: `responsive_layout_builder_test.dart`,
  `home_tasks_screen_test.dart`, `group_chat_screen_test.dart`, `chat_screen_test.dart`, and
  `main_screen_adaptive_test.dart`. The fixes for the first-run failures were thereby confirmed by the user's rerun.
- **Known failures or blockers:** Flutter tests have stalled in the agent runner; the user runs them in PowerShell.
  Steps 1–4 manual results are user-reported. Fold display-feature bounds, physical tablet/Fold, Tri-fold,
  trackpad/stylus, microphone resource release, and iPadOS scenarios remain unverified as applicable.
