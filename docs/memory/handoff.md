# Workflow Handoff

- **Status:** Plan 0016 Steps 1–3 are complete per user-reported PowerShell widget-test results. All five Step 3 test
  files passed after correcting the auth submit-action finder and TaskDialog test localization, width-measurement, and
  resize-sensitive finder issues.
  Plan 0015 is complete. The user reports
  focused home/chat widget tests pass and direct/group PiP call termination works without rendering exceptions on
  physical Android 11, 14, and 17 devices and an Android 9 emulator. The user also verified audio PiP entry on Android
  9–10. These are PiP regression results, not adaptive-window, tablet, Fold, or multi-window verification. Plan 0014 is
  complete; direct/group heartbeat and leave/remote cleanup passed on physical Android 14 and 17.
- **Active plan:** [Plan 0016 — Adaptive UI for Android Tier 3 and Resizable Windows](../plans/0016-adaptive-ui.md)
- **Last completed step:** Step 3 forms/dialogs, short-window and IME adaptation; all five test files passed per user
  report.
- **User-reported test results:** Step 1 and Step 2 suites passed. Step 3 passed:
  `auth_screen_adaptive_test.dart`, `task_dialog_adaptive_test.dart`, `group_dialogs_adaptive_test.dart`,
  `chat_screen_test.dart`, and `group_chat_screen_test.dart`. No manual device/window checks are implied.
- **Next action:** Wait for the user's separate approval before beginning Step 4. Manual device/window verification
  remains outstanding and must be reported separately from widget tests.
- **Step 3 user-run Flutter tests:** `flutter test test/features/auth/ui/auth_screen_adaptive_test.dart`,
  `flutter test test/features/tasks/ui/task_dialog_adaptive_test.dart`,
  `flutter test test/features/working_groups/ui/group_dialogs_adaptive_test.dart`,
  `flutter test test/features/chats/ui/chat_screen_test.dart`, and
  `flutter test test/features/chats/ui/group_chat_screen_test.dart`.
- **Changed or uncommitted files for Plan 0016:** source and test paths for Steps 1 and 2 listed in the plan; Step 3
  files listed in the plan's Step 3 scope; `docs/plans/0016-adaptive-ui.md`; and this handoff.
- **Known limitations:** Flutter tests repeatedly stalled without output in the agent runner. Do not launch Flutter
  tests there; provide exact test paths/commands and have the user run them in PowerShell. The active Pixel 10 Pro Fold
  AVD's required folded/unfolded configuration must be verified. Pixel Tablet is an emulator, not physical tablet
  verification. No physical Fold, Tri-fold, iPad, trackpad, or stylus is available in the recorded inventory. Preserve
  Plan 0015 PiP behavior and the user's `10:16` aspect ratio and `800x1080` content size.
- **Previous
  checkpoints:** [Plan 0015 — Android PiP Actions and Call Dismissal](../plans/0015-android-pip-actions-and-dismissal.md);
  [Plan 0014 — Call Background Retention](../plans/0014-call-background-retention.md);
  [Plan 0013 — Call Picture in Picture](../plans/0013-call-picture-in-picture.md).
