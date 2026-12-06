# Feature: Adaptive UI

## 1. Business Goal & Value

- **Purpose:** Keep critical CollabTasks flows usable when the app window changes width or height, rotates, is resized,
  uses split-screen, or reports a fold/hinge display feature.
- **User Stories Covered:** Retain active presentation and call state through window changes; keep navigation, fields,
  and primary actions reachable in compact windows; bound text-heavy content in wide windows; respect available insets
  and reported display features.
- **Requirements Baseline:** Apply the relevant Android Adaptive App Quality Tier 3 functional criteria to affected
  flows. For iPadOS, respond to the current window size and safe areas. These criteria do not prescribe one visual
  layout, and this documentation does not claim store publication is blocked by a Tier 3 gap.

## 2. Architectural Blueprint (Clean Architecture)

### Domain Layer

- **Models:** N/A. Responsive decisions do not introduce business models.
- **Use Cases:** N/A. Layout selection is presentation behavior.
- **Repository Interface:** N/A. No persistence or backend contract is added.

### Data Layer

- **Local Persistence (Drift):** N/A. Adaptive layout does not change persisted data.
- **Data Mappers:** N/A.
- **Remote Data:** N/A.

### Presentation Layer (UI & Bloc)

- **Shared API:** `ResponsiveBreakpoints` in `lib/core/ui/responsive/responsive_breakpoints.dart` contains shared
  action/navigation cutoffs and content maximum widths. `ResponsiveLayoutBuilder` in
  `lib/core/ui/responsive/responsive_layout_builder.dart` selects a local branch from `LayoutBuilder` constraints.
  `DisplayFeatureLayout` in `lib/core/ui/responsive/display_feature_layout.dart` queries Flutter's reported
  display-feature bounds and places content in the sub-screen nearest an alignment anchor.
- **Layout rules:**
    - Use local constraints for local components and window metrics only for app-window-wide decisions. Do not use
      model,
      form-factor, or orientation detection.
    - Collapse app-bar actions below 320 dp. This retains `ChatScreen`'s tested 280/360 dp behavior and replaces the
      unrelated approximately 152 dp task-app-bar cutoff with one shared rule. Show bottom navigation below 480 dp and a
      navigation rail at or above 480 dp; derive 480 from 72 dp rail + 360 dp minimum content + 24 dp gutters on both
      sides. Keep one destination visible; do not introduce list/detail panes.
    - Center form content within 420 dp and readable/editor content within 700 dp. These are maximum widths, not
      breakpoints. Message bubble width comes from its local chat column.
    - Respect `SafeArea`, reported padding, and keyboard `viewInsets`. Keep dialogs and forms reachable in short
      windows.
    - Use Flutter-reported Android display features when available; use ordinary window layout when none are reported.
- **State and controller ownership:** Keep required Bloc/Cubit providers above responsive branches. Preserve the
  selected destination, active call/task/chat, text, focus, keyboard state, controllers, and meaningful scroll position
  across rotation, fold/unfold, and resize. Do not claim tab-switch retention; it is out of scope.
- **External input:** Affected visible controls and text fields are intended to work with keyboard and basic mouse
  input; standard Flutter controls retain basic stylus interaction. Bluetooth keyboard and mouse checks are
  user-reported
  as passed on Pixel 9a; trackpad and stylus remain unverified/unavailable.
- **Call resources:** The current lifecycle path yields video capture on `inactive` or `paused`, then restores it on
  `resumed` unless the user manually disabled the camera. Microphone mute state is preserved and the lifecycle path
  does not currently toggle microphone capture. On physical Pixel 9a, the user reports live-call continuity through
  focus loss/return and video capture release/restore; microphone capture release itself was not reported.
- **Platform boundary:** No platform-specific adaptive dependency was introduced. A native callback requires evidence
  that existing Flutter lifecycle and RTC signals cannot identify actual resource loss/regain and a separately scoped
  change.

## 3. Testing Matrix

| Component                             | Layer       | Test file(s)                                                                                                                                                                               | Behaviors and cases covered                                                                                                                                                           |
|:--------------------------------------|:------------|:-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|:--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Shared breakpoints and layout builder | Widget      | `test/core/ui/responsive/responsive_layout_builder_test.dart`                                                                                                                              | 319/320 dp action cutoff and 479/480 dp navigation cutoff.                                                                                                                            |
| Main navigation                       | Widget      | `test/ui/screens/main_screen_adaptive_test.dart`                                                                                                                                           | Compact/rail branch, selected destination and screen-local state through widening; does not test tab-switch retention.                                                                |
| Home and chat actions                 | Widget      | `test/ui/screens/home_tasks_screen_test.dart`; `test/features/chats/ui/chat_screen_test.dart`; `test/features/chats/ui/group_chat_screen_test.dart`                                        | Compact/expanded actions, message-column sizing, draft/focus behavior, and resize coverage.                                                                                           |
| Readable content and group flows      | Widget      | `test/features/working_groups/ui/adaptive_group_screens_test.dart`; `test/features/settings/ui/adaptive_settings_screen_test.dart`; `test/features/calls/ui/call_history_screen_test.dart` | Bounded content, reachable group actions, settings/profile columns, and call-history rows.                                                                                            |
| Forms and dialogs                     | Widget      | `test/features/auth/ui/auth_screen_adaptive_test.dart`; `test/features/tasks/ui/task_dialog_adaptive_test.dart`; `test/features/working_groups/ui/group_dialogs_adaptive_test.dart`        | Short height, keyboard insets, field/action reachability, and retained text/focus.                                                                                                    |
| Display features and calls            | Widget/Bloc | `test/core/ui/responsive/display_feature_layout_test.dart`; `test/features/calls/ui/video_and_group_call_screens_test.dart`; `test/features/calls/ui/calls_bloc_test.dart`                 | No-feature/fold/hinge/cutout data, compact/wide/short call windows, controls outside a reported hinge, camera yield/restore, microphone-choice retention, and detached-call behavior. |

- **User-reported status:** Focused tests for Steps 1–4 listed above passed in PowerShell. The agent did not run tests,
  builds, or code generation.
- **Manual status:** User-reported Step 1 navigation/action, Step 2 content/readability, and Step 3 form/input checks
  are recorded below.
  Step 4 Fold AVD and physical call-focus results are also recorded; display-feature bounds remain unverified because
  DevTools expression evaluation failed. Emulator widget tests do not establish physical hinge, tablet, Fold, or iPadOS
  behavior.
- `AudioCallScreen` consumes the shared display-feature helper but has no screen-specific adaptive widget test in this
  plan; its helper behavior is covered by `display_feature_layout_test.dart`.

### Manual Verification Record

| Scenario                                   | Proposed profile                                                        | Status                                                                                                                                                                           |
|:-------------------------------------------|:------------------------------------------------------------------------|:---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Compact/wide breakpoints and orientations  | Custom 360dp; Pixel 10 Pro with actual window width recorded            | Step 1 thresholds and screens reported verified; Step 2 listed screens reported verified in both orientations on Custom 360dp, Pixel 10 Pro, Pixel Tablet, and physical Pixel 9a |
| Split-screen and virtual display resize    | Pixel 10 Pro; Pixel Tablet AVD, recording actual app-window constraints | Pixel 10 Pro split-screen behavior and virtual-display boundary cases reported verified; full and split-screen `Size` values recorded below                                      |
| Folded/unfolded layout and state retention | Pixel 10 Pro Fold AVD                                                   | Fold and Unfold in portrait/landscape reported passed; screen/text/scroll continuity checked. `MediaQuery.displayFeatures` failed, so hinge bounds remain unverified             |
| Physical camera/microphone focus handoff   | Google Pixel 9a with active audio and video calls                       | User reports call continuity on focus loss/return, video camera release/restore, and retained camera/microphone choices                                                          |
| Keyboard/mouse and keyboard switching      | Pixel 9a with available Bluetooth keyboard and mouse                    | Bluetooth keyboard switching and mouse click/selection/scroll reported verified; trackpad/stylus unavailable and not verified                                                    |
| iPadOS changing windows                    | No iPad is listed in the available device inventory                     | Not verified; no iPad available                                                                                                                                                  |

**Step 1 user-reported details (2026-12-06):** Tasks, Groups, and Settings were accessible on Custom 360dp
(`Size(360.0, 776.0)`), Pixel 10 Pro (`Size(426.7, 952.0)`), Pixel 10 Pro Fold (`Size(443.1, 969.8)` folded and
`Size(851.7, 882.9)` unfolded), Pixel Tablet (`Size(1280.0, 800.0)`), Medium Phone (`Size(411.4, 866.3)`), and
physical Pixel 9a (no `Size` value reported). On Pixel 10 Pro, the user reported compact actions at 319 dp and direct
actions at 320/321 dp; bottom navigation at 479 dp and NavigationRail at 480/481 dp. The selected screen remained
selected across the navigation width change, the selected group remained across 480 dp in both directions, and a
chat draft remained after resizing. On Pixel 10 Pro, the user also reports that split-screen narrowing exposed compact
actions and bottom navigation, while wider windows exposed direct actions and then NavigationRail; orientation changes
also switched between bottom navigation and rail. Tasks, Groups, and Settings remained accessible in both orientations.
Full-window and split-screen `MediaQuery.sizeOf(context)` values were subsequently supplied for Pixel 10 Pro and are
recorded in Plan 0016. In this implementation the `MainScreen` `ResponsiveLayoutBuilder` wraps the screen-level
`Scaffold`, so those values represent the relevant available bounds for its navigation breakpoint. Nested component
builders, such as AppBar action layout, can receive narrower local constraints; their numeric values were not
separately logged, though action behavior was reported checked. Fold display-feature bounds were not included. Pixel
Tablet and Fold results are emulator-only.

**Step 2 user-reported details (2026-12-06):** The narrow Custom 360dp profile was reported to pass the listed screen
checks in portrait and landscape; the wide-content width check was not applicable there. On the Pixel Tablet AVD and
Pixel 10 Pro emulator, the user reports approximately 420 dp maximum form width and 700 dp maximum readable/editor
width, with task, group, and call-history rows remaining readable. The same approximate width limits were reported on
physical Pixel 9a in landscape. Pixel 10 Pro screen checks passed in both orientations. Chat bubbles stayed within the
local chat column on all reported Step 2 profiles. Lists remained in a meaningful, scrollable position after the
reported window-size changes. Exact per-screen sizes and resize-mode values were not included. The Medium Phone and
Fold AVD were not reported as Step 2 test profiles.

**Step 3 user-reported details (2026-12-06):** The login form, Add/Edit Task dialog, and create/edit/invite group
dialogs were checked on Pixel 10 Pro, Custom 360dp, and physical Pixel 9a in portrait and landscape, using ordinary
and short-window or split-screen modes. With the software keyboard open, fields stayed visible or reachable by
scrolling, actions remained clear of keyboard/system panels, and dialogs stayed within the window. Test text and
scroll position were reported preserved after scrolling and rotation. On Pixel 9a, Bluetooth keyboard connect/disconnect
switched between hardware and software input without restart while preserving text/focus; Bluetooth mouse clicks,
selection, and scrolling worked. Exact per-case sizes were not supplied. Trackpad and stylus were unavailable and remain
not verified.

**Step 4 user-reported details (2026-12-07):** On the Pixel 10 Pro Fold AVD, Fold → Unfold → Fold was checked.
Tasks, Chat, Groups, forms, and task details were reported accessible in both states; entered text, selected screen,
and scroll position reportedly survived the transition. Fold and Unfold in both portrait and landscape orientations
were also reported checked and passed. Calls were checked in Unfold at `Size(851.7, 882.9)` with
`constraints.maxWidth=851.6923076923077` and `constraints.maxHeight=882.8717948717949`, and in Fold at
`Size(443.1, 969.8)` with `constraints.maxWidth=443.0769230769231` and
`constraints.maxHeight=969.8461538461538`; controls were reported accessible in both. DevTools evaluation of
`MediaQuery.displayFeatures` failed with “Expression compilation error” in both postures; no type, state, or bounds
were obtained. This does not establish that the list was empty, so hinge avoidance by reported bounds remains
unverified. On physical
Google Pixel 9a, real audio and video calls reportedly continued when switching to another app and returning; the UI
stayed current, video capture was released/restored, and camera/microphone choices were retained. Microphone resource
release itself was not reported. No physical Fold or hinge verification is implied.

Previously user-confirmed PiP scenarios on Android 9–10, 11, 14, and 17 remain regression evidence only; they do not
verify adaptive windows, tablets, Fold postures, or multi-window.

## 4. Data Flow & State Machine (Mermaid)

```mermaid
flowchart LR
    Constraints[Local LayoutBuilder constraints] --> Responsive[Responsive UI API]
    Window[Window size, insets, keyboard] --> Responsive
    Features[Flutter-reported display features] --> DisplayLayout[DisplayFeatureLayout]
    Responsive --> Widgets[Existing presentation widgets]
    DisplayLayout --> Widgets
    Bloc[Existing Bloc or Cubit state] --> Widgets
    Widgets -->|Dispatch existing events| Bloc
    Widgets -. preserves owning state/controllers .-> Widgets
```
