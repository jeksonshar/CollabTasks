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
  input; standard Flutter controls retain basic stylus interaction. Physical-input verification is still pending.
- **Call resources:** The current lifecycle path yields video capture on `inactive` or `paused`, then restores it on
  `resumed` unless the user manually disabled the camera. Microphone mute state is preserved and the lifecycle path
  does not currently toggle microphone capture. Focus/resource behavior requires real-device verification.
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
- **Manual status:** No Plan 0016 adaptive device/window checks are recorded as completed. Emulator widget tests do not
  establish physical hinge, camera, tablet, Fold, multi-window, or iPadOS behavior.
- `AudioCallScreen` consumes the shared display-feature helper but has no screen-specific adaptive widget test in this
  plan; its helper behavior is covered by `display_feature_layout_test.dart`.

### Manual Verification Record

| Scenario                                   | Proposed profile                                                        | Status                                          |
|:-------------------------------------------|:------------------------------------------------------------------------|:------------------------------------------------|
| Compact/wide breakpoints and orientations  | Custom 360dp; Pixel 10 Pro with actual window width recorded            | Not verified manually                           |
| Split-screen and virtual display resize    | Pixel 10 Pro; Pixel Tablet AVD, recording actual app-window constraints | Not verified manually                           |
| Folded/unfolded layout and state retention | Pixel 10 Pro Fold AVD after confirming the AVD exposes both states      | Not verified; AVD configuration must be checked |
| Physical camera/microphone focus handoff   | Google Pixel 9a with a live call and another app taking focus           | Not verified manually                           |
| Keyboard/mouse and keyboard switching      | Pixel 9a with available Bluetooth keyboard and mouse                    | Not verified manually                           |
| iPadOS changing windows                    | No iPad is listed in the available device inventory                     | Not verified; no iPad available                 |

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
