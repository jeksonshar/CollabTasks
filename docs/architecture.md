# System Architecture & Tech Stack

## 1. Core Tech Stack & Specifications

| Component                | Technology       | Responsibility                                                                           |
|:-------------------------|:-----------------|:-----------------------------------------------------------------------------------------|
| **State Management**     | `flutter_bloc`   | Handles UI events, encapsulates business states, manages screen side-effects.            |
| **Dependency Injection** | `GetIt`          | Service locator used for explicit dependency registration during app initialization.     |
| **Local Persistence**    | `Drift` (SQLite) | Reactive local storage, handles offline-first data caching and atomic upsert operations. |
| **Rich Text Engine**     | `flutter_quill`  | Manages document/task state via JSON Delta format.                                       |

## 2. Directory Structure & Layer Boundaries

- **`lib/features/<feature>/domain/`**: Feature business logic, including pure Dart models, use cases, and repository
  interfaces. This layer has no dependencies on Flutter, Drift, or network libraries.
- **`lib/features/<feature>/data/`**: Feature infrastructure, including repository implementations, data sources,
  Drift persistence, migrations, and network serialization (`toMap`/`fromMap`).
- **`lib/features/<feature>/ui/`**: Feature presentation, including Blocs, screens, widgets, and dialogs.
- **`lib/core/`**: Shared application utilities and UI infrastructure used by multiple features.
- **`lib/di/`**: Centralized dependency injection via `GetIt` (`service_locator.dart`).

## 3. High-Level Data Flow

The application strictly enforces a Unidirectional Data Flow (UDF) pattern across three isolated layers.

```mermaid
graph LR
    subgraph UI_Layer [Presentation Layer]
        UI[Flutter Widgets] <-->|Bind State / Dispatch| Bloc[flutter_bloc]
    end

    subgraph Domain_Layer [Domain Layer - Pure Dart]
        Bloc -->|Execute| UC[UseCases]
        UC -->|Define Contract| IR[Repository Interfaces]
    end

    subgraph Data_Layer [Data Layer]
        IR <-- Implements ---> Repo[Repository Implementations]
        Repo -->|Query| DB[(Drift ORM + SQLite)]
        Repo -->|Network Call| API(Remote API / Network)
    end
```

## 4. Backend Services & Cloud Infrastructure

For detailed specifications of external backend servers (`chat-server/` on Render and `functions/` on Firebase Cloud
Functions), refer to [`docs/backend_services.md`](backend_services.md).

## 5. Adaptive UI Architecture

- **Layout input:** Select presentation from the constraints available to the widget. Use local `LayoutBuilder`
  constraints for component decisions and `MediaQuery.sizeOf` only for decisions about the app window as a whole.
  Do not infer layouts from model names, device categories, or orientation.
- **Shared presentation API:** `lib/core/ui/responsive/responsive_breakpoints.dart` owns the shared width tokens;
  `ResponsiveLayoutBuilder` in `responsive_layout_builder.dart` exposes constraints and a wide/compact choice;
  `DisplayFeatureLayout` in `display_feature_layout.dart` uses Flutter-reported display features. The API contains no
  business rules, Bloc ownership, persistence, or device-model detection.
- **Breakpoints and maximum widths:** Collapse app-bar actions below 320 dp; use compact bottom navigation below
  480 dp and a navigation rail at or above 480 dp. The 480 dp value is a CollabTasks choice derived from a 72 dp rail,
  360 dp minimum content width, and 24 dp gutters on either side. Keep form content at or below 420 dp and readable or
  editor content at or below 700 dp. These maximum widths are not layout breakpoints. Do not introduce 600/840 dp
  cutoffs without measured evidence.
- **Navigation and state:** Keep one content destination visible at a time. Do not add list/detail panes. Keep required
  Bloc/Cubit providers above responsive branches; preserve the selected destination and relevant screen state when
  constraints change. Tab-switch retention is outside the current adaptive scope.
- **Insets and input:** Respect `SafeArea`, `MediaQuery.padding`, and `MediaQuery.viewInsets` without applying insets
  twice. Forms and dialogs must keep fields and actions reachable in short windows with the software keyboard open.
  Resizing and hardware keyboard connection changes must not discard text, focus, controllers, or scroll position.
- **Fold features:** On Android, consume `MediaQuery.displayFeatures` when Flutter reports them and avoid critical
  content in obstructing hinge/cutout bounds. Use ordinary window layout when no feature is reported. Do not add
  model-specific behavior or an iOS hinge dependency.
- **Call resources:** Keep camera/microphone coordination in the existing call lifecycle and RTC layers. The current
  lifecycle implementation yields video capture on `inactive`/`paused` and restores it on `resumed` unless the user
  manually disabled the camera. It preserves the microphone mute choice and does not currently toggle microphone
  capture on focus change. Real-device multi-window behavior remains a manual verification item.
- **Verification record:** The focused Step 1–4 widget and Bloc tests passed in PowerShell per user report. This does
  not verify a physical tablet/Fold, a resizable or split-screen window, iPadOS, or camera/microphone focus handoff.
  See [`docs/features/adaptive_ui.md`](features/adaptive_ui.md) and
  [`docs/plans/0016-adaptive-ui.md`](plans/0016-adaptive-ui.md) for the test map and pending manual matrix.
