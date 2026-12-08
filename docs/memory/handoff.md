# Workflow Handoff

- **Status:** Plan 0016 Steps 1–5 implementation and documentation are complete. Focused Step 1–4 tests passed in
  PowerShell per user report. The user also reported manual Step 1 navigation/action, Step 2 content/readability, and
  Step 3 forms/input checks; Step 4 Fold and physical call-focus results are now recorded. Display-feature bounds and
  some unavailable-device checks remain outstanding. The agent did not run Flutter tests or builds.
  Plan 0015 is complete. The user reports
  focused home/chat widget tests pass and direct/group PiP call termination works without rendering exceptions on
  physical Android 11, 14, and 17 devices and an Android 9 emulator. The user also verified audio PiP entry on Android
  9–10. These are PiP regression results, not adaptive-window, tablet, Fold, or multi-window verification. Plan 0014 is
  complete; direct/group heartbeat and leave/remote cleanup passed on physical Android 14 and 17.
- **Active plan:** [Plan 0016 — Adaptive UI for Android Tier 3 and Resizable Windows](../plans/0016-adaptive-ui.md)
- **Last completed step:** Step 5 documentation sync and verification record. Step 4 display-feature and call resource
  lifecycle tests passed per user report.
- **User-reported test results:** Step 1 and Step 2 suites passed. Step 3 passed:
  `auth_screen_adaptive_test.dart`, `task_dialog_adaptive_test.dart`, `group_dialogs_adaptive_test.dart`,
  `chat_screen_test.dart`, and `group_chat_screen_test.dart`. Step 4 passed `display_feature_layout_test.dart`,
  `video_and_group_call_screens_test.dart`, and `calls_bloc_test.dart`. These widget-test results are separate from
  manual device/window evidence.
- **User-reported manual results (2026-12-06):** Step 1 navigation/actions passed as reported on Custom 360dp,
  Pixel 10 Pro, Pixel 10 Pro Fold, Pixel Tablet, Medium Phone, and physical Pixel 9a. Pixel 10 Pro action behavior was
  checked at 319/320/321 dp and navigation at 479/480/481 dp; the selected screen, selected group, and chat draft
  persisted across the reported width changes. The active Fold AVD exposes folded/unfolded states, with reported
  `Size(443.1, 969.8)` folded and `Size(851.7, 882.9)` unfolded. The user additionally reported Pixel 10 Pro
  split-screen and portrait/landscape checks: compact actions and bottom navigation appeared at narrower widths;
  direct actions and then NavigationRail appeared as width increased; navigation layout switched with orientation.
  Tasks, Groups, and Settings stayed fully visible with actions available. The user supplied Pixel 10 Pro display
  resolution and full-window plus split-screen `Size` readings; per-state local layout constraints remain unreported.
  See Plan 0016 for the complete measurements and limitations.
- **User-reported manual Step 2 results (2026-12-06):** The listed screens passed in portrait and landscape on Custom
  360dp, Pixel 10 Pro, Pixel Tablet AVD, and physical Pixel 9a. Custom 360dp was too narrow for wide-content checks.
  Approximate form/editor limits of 420/700 dp were reported on Pixel Tablet AVD, Pixel 10 Pro wide landscape, and
  Pixel 9a landscape; task, group,
  and call-history rows remained readable. Chat bubbles stayed within the chat column, and lists remained meaningfully
  scrollable after reported size changes. See Plan 0016 for scope and missing measurements.
- **User-reported manual Step 3 results (2026-12-06):** Login, task, and group dialogs passed software-keyboard,
  short-window/split-screen, and rotation checks on Pixel 10 Pro, Custom 360dp, and physical Pixel 9a in portrait and
  landscape. Fields/actions stayed reachable, dialogs stayed within the window, and test text/scroll state survived
  rotation. On Pixel 9a, Bluetooth keyboard switching preserved focus/text without restart; Bluetooth mouse click,
  selection, and scroll worked. Trackpad/stylus were unavailable and are not verified. See Plan 0016 for details.
- **User-reported manual Step 4 results (2026-12-07):** Pixel 10 Pro Fold AVD Fold → Unfold → Fold was checked;
  Tasks, Chat, Groups, forms, and task details reportedly remained usable, with entered text, selected screen, and
  scroll position retained. Fold and Unfold in portrait and landscape were also checked and passed. Calls were checked
  in Unfold `Size(851.7,882.9)` (`constraints.maxWidth=851.6923076923077`,
  `constraints.maxHeight=882.8717948717949`) and Fold `Size(443.1,969.8)` (`constraints.maxWidth=443.0769230769231`,
  `constraints.maxHeight=969.8461538461538`); controls were accessible in both. DevTools evaluation of
  `MediaQuery.displayFeatures` failed in both postures, so feature type/state/bounds and hinge avoidance remain
  unverified.
  On physical Pixel 9a, real audio/video calls reportedly continued through app focus loss/return; video capture was
  released/restored and camera/microphone choices remained selected. Microphone resource release itself was not
  reported. See Plan 0016 for limits and details.
- **Next action:** Retry `MediaQuery.displayFeatures` inspection, or document the DevTools limitation and leave hinge
  avoidance unverified. Then close the available-device matrix. Keep physical Fold/tablet,
  tri-fold, trackpad/stylus, and iPadOS checks marked not verified.
- **New user-reported issue and code change:** Audio PiP could auto-enter after an in-app audio call had ended. In
  `MainActivity.kt`, call teardown now clears the native prepared PiP configuration and disables system auto-enter on
  Android 12+. `docs/features/calls.md` records the regression scenario. Manual validation remains pending: enter PiP
  during an active audio call, return and end it in-app, then minimize again and verify PiP does not reappear. Tests
  and builds were not run by the agent.
- **Video PiP regression and change:** The user reports the PiP window was blank and the remote caller saw the local
  camera stop with a “Camera off” status. `inactive` was forwarded immediately to `CallsBloc`, which disables Agora's
  video module while the platform is entering PiP. Deferring `inactive` and checking native PiP state did not resolve
  the report. Direct and group video-call screens now ignore the transient `inactive` state and use `hidden`/`paused`
  plus the Android Activity's actual PiP mode to distinguish PiP from backgrounding. Manual validation is pending for
  PiP video in both directions and ordinary app backgrounding; inactive-only split-screen focus behavior also needs
  review.
- **Step 3 user-run Flutter tests:** `flutter test test/features/auth/ui/auth_screen_adaptive_test.dart`,
  `flutter test test/features/tasks/ui/task_dialog_adaptive_test.dart`,
  `flutter test test/features/working_groups/ui/group_dialogs_adaptive_test.dart`,
  `flutter test test/features/chats/ui/chat_screen_test.dart`, and
  `flutter test test/features/chats/ui/group_chat_screen_test.dart`.
- **Step 4 user-run Flutter tests (passed):** `flutter test test/core/ui/responsive/display_feature_layout_test.dart`,
  `flutter test test/features/calls/ui/video_and_group_call_screens_test.dart`, and
  `flutter test test/features/calls/ui/calls_bloc_test.dart`.
- **Changed or uncommitted files for Plan 0016:** source and test paths for Steps 1 and 2 listed in the plan; Step 3
  files listed in the plan's Step 3 scope; Step 4 paths listed in the plan's Step 4 scope;
  `docs/architecture.md`, `docs/features/adaptive_ui.md`, `docs/features/working_groups.md`,
  `docs/features/calls.md`, `docs/plans/0016-adaptive-ui.md`, and this handoff.
- **Known limitations:** Flutter tests repeatedly stalled without output in the agent runner. Do not launch Flutter
  tests there; provide exact test paths/commands and have the user run them in PowerShell. Folded/unfolded support is
  confirmed for the active Pixel 10 Pro Fold AVD, but DevTools failed to evaluate `displayFeatures`; reported hinge
  bounds and physical Fold behavior remain
  unverified. Pixel Tablet is an emulator, not physical tablet
  verification. No physical Fold, Tri-fold, iPad, trackpad, or stylus is available in the recorded inventory. Preserve
  Plan 0015 PiP behavior and the user's `10:16` aspect ratio and `800x1080` content size.
- **Previous
  checkpoints:** [Plan 0015 — Android PiP Actions and Call Dismissal](../plans/0015-android-pip-actions-and-dismissal.md);
  [Plan 0014 — Call Background Retention](../plans/0014-call-background-retention.md);
  [Plan 0013 — Call Picture in Picture](../plans/0013-call-picture-in-picture.md).
