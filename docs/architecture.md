# Architecture

Fluship is a local release cockpit. One saved config drives an ordered shell pipeline: git, Flutter builds, store uploads, and an HTML email. It is a desktop and web app, not a CI system.

Fluship itself runs on macOS, Windows, Linux, and Web. It does not ship an Android or iOS app. The pipeline still builds and uploads the target Flutter project's Android and iOS artifacts.

## Layers

New code follows these boundaries.

| Layer | Path | Owns | Does not own |
| --- | --- | --- | --- |
| Core | `lib/core/` | Theme, responsive layout, `BaseBloc`, JSON helpers, `SharedPrefs`, logger | Feature screens |
| DI | `lib/di/` | `GetIt` registration and `AppBlocProviders` | Business rules |
| Features | `lib/features/` | Screens, blocs, feature widgets | Another feature's internals |
| Services | `lib/services/` | Pipeline, shell, distribution, project profiles, file picker | Widgets |
| Shared | `lib/shared/` | Models, app shell, reusable widgets, extensions | Feature-specific flow |

A feature may depend on another feature only through a contract. Today those contracts are `PipelineConfigSource` and `PipelineConsolePort`.

## Boot

1. `main` calls `AppDependencies.initialize`.
2. That ensures `WidgetsFlutterBinding`, loads `SharedPrefs`, then calls `AppLocator.initialize`.
3. `App` builds `MultiBlocProvider` and `MaterialApp`.

`ThemeCubit` and `NavigatorCubit` are created in the widget tree. `ConfigBloc`, `ConsoleBloc`, and `PipelineBloc` come from `GetIt`. `FileManagerBloc` and `ProcessManagerBloc` are factories created by their screens.

`ConfigBloc` loads the active profile on creation (`LoadConfig`).

## Shell

`LayoutScreen` watches `NavigatorCubit` (`LayoutTabs`) and shows `AppSidebar` beside or above the page for the selected tab. Each page owns its scrolling, so the navigation stays pinned.

| Tab | Screen | Notes |
| --- | --- | --- |
| Release | `ReleaseScreen` | `ReleaseSetupView` before a run, `ReleaseLiveView` while `PipelineState.isPanelVisible`. |
| History | `HistoryScreen` | Saved runs, with files, links, step logs and reshare. The file manager opens from here as its own page. |
| Terminal | `ConsoleScreen` | Fills the body. |
| Processes | `ProcessManagerScreen` | Fills the body. |
| Settings | `SettingsScreen` | Scrolls. Tabs from `SettingsTabCubit`: Project, Integrations, Testers, Signing, Appearance. |

`ShellMode.forWidth` picks the navigation: a full sidebar from 1180 px, an icon rail from 900 px, and a top bar below that. The narrow shell is for small desktop windows and web. It is not an Android or iOS target.

### Release

`ReleasePlan.of(state)` works out what a release will do from `ConfigPipelineResolver.preview`, which resolves the steps with handlers that never run. The plan lists the builds (`ReleaseBuild`), the active channels (`ReleaseChannel`), and the issues to fix first. Blocking issues disable Start release. Sections edit the config through `context.updateConfig` (`ConfigContext`), which persists at once.

The live view groups `PipelineStepView`s by `PipelinePhase` using each view's `PipelineStepId`, and shows the pipeline console session through the shared `ConsoleOutput`.

Viewports under `LayoutConstraints.material3.minWidth` (360) show a short message instead of the shell.

Start release first runs `PreflightService`, which checks what the config alone cannot show: the pubspec, the git branch and uncommitted files, Android signing (`AndroidSigningService`), credential files on disk, and a build number already shipped (from History). Warnings can be accepted in `PreflightDialog`. Failures cannot.

A failed or cancelled run keeps a `_ResumePoint` in `PipelineBloc`: the steps it finished, its built files and links, and its start time. `RunPipeline(resume: true)` resolves the steps again and marks the finished ones done, so uploads that went through are not repeated. Steps that always run, such as the report, run again. Collect steps accept files built since the first run started.

### Settings

`context.openSettings(tab)` (`SettingsNavigation`) opens Settings at a tab. Every field saves through `UpdateConfig` at once. `AddProjectScreen` only picks the project folder or imports a config; it saves through `SaveConfig`.

- Integrations lists each `ReleaseChannel` with its status and opens its form in a dialog.
- Testers edits `ReportRecipientConfig.emails`. Each `DistributionEmail` has `groups`; `RecipientChips` can switch on one whole group (`TesterGroups.onlyGroup`).
- Signing reads and writes `android/key.properties`, creates an upload keystore with `keytool`, shows fingerprints, copies the Gradle block, and adds the signing files to `android/.gitignore`. It never edits Gradle files.

### History

When a run ends, `PipelineBloc` saves a `RunRecord` through `RunHistoryStore`. `FileRunHistoryStore` writes `<id>.json` and `<id>.log` to `<workspace>/history/<project>/` and keeps the newest 50 runs. Built files stay in `outputs/`. Each `RunStepRecord` holds the range of the run log it wrote, found by `RunLogIndex` from the line logged when the step ended.

`HistoryBloc` is an app-wide singleton, so a reshare keeps going when you leave the tab. `ReshareService` runs the same `DistributionHandler`s as the pipeline against the record's files that are still on disk, with the current distribution config plus the choices made in the reshare dialog. Slack has no handler of its own: the Drive upload posts to it.

Promote (`PlayPromoteDialog`) shows a run that reached Google Play. `PlayTrackService` reads which tracks hold the build's version code, then puts it on another track, as a staged rollout under 100%. It uses the same `PlayEdit` helper as the upload, which commits the edit (or discards it for reads).

## State

`ConfigBloc` holds the active project profile: paths, version, git, Android build, iOS build, distribution, and the report. It persists through `ProjectProfilesStore` and `SharedPrefs`. Import still accepts older snake_case JSON. That is saved user data.

`ConsoleBloc` owns shell sessions through `IConsoleSessionPool`.

`PipelineBloc` reads config and writes console output only through `PipelineConfigSource` and `PipelineConsolePort`. It does not import those feature blocs directly. Step order lives in `ConfigPipelineResolver`, not in the bloc loop.

`BaseBloc` wraps handlers with logging and a `CustomState` error on the current state.

## Themes

Presets that are actually registered, each with a light and dark `AppTheme`:

- Nord (default)
- One Dark
- Catppuccin Mocha
- GitHub
- Crimson
- Instagram

`ThemePresetRegistry.registerAll` fills `AppThemeRegistry`. The Settings palette lists `AppThemeRegistry.availableThemes` only. `AppThemes` has extra keys that are not registered. Do not treat those as selectable themes.

`AppThemeDataMapper` turns an `AppTheme` into `ThemeData` plus `FlushipThemeExtension`. Product UI reads `context.flushipTheme` for palette, spacing, and radius.

`ThemeCubit` persists the preset key and light or dark mode. `setThemeMode` ignores `ThemeMode.system`.

## Distribution handlers

`DistributionModule.createHandlerMap` registers:

| Kind | Handler | Uploader |
| --- | --- | --- |
| Play Store | `PlayStoreHandler` | `GooglePlayPublisherUploader` |
| App Store | `AppStoreHandler` | `ITmsTransporterUploader` |
| Drive | `GoogleDriveHandler` | `GoogleDriveUploader` |
| Report | `ReportEmailHandler` | `GmailSmtpClient` |
| WhatsApp | `WhatsAppHandler` | `WhatsAppAgentClient` |

These upload the target project's artifacts. They are not Fluship app targets.

`iTMSTransporter` takes a key ID but no path to the key. It looks for `private_keys/AuthKey_<id>.p8` in the folder it is started in, then in fixed folders under the home directory. `ITmsTransporterUploader` starts it in a temporary folder that links to the key picked in Settings, and removes that folder when the upload ends.

An upload step can call `DistributionContext.publishLink`. The link is kept in `PipelineRunArtifacts` and reaches later steps as `PipelineRunSnapshot.links`. Drive publishes its folder link this way, and the WhatsApp summary includes it.

`WhatsAppAgentClient` talks to the WhatsApp Agent Platform (`https://api.whatsapp.com/agent/v1`). The platform limits what the handler can do:

- An agent can only message the account that created it. There is no way to send to another phone number.
- The recipient is an opaque `user:<id>`, read from a message that account sent to the agent (`GET /updates`). Settings stores it when the user presses Connect.
- A file is capped at 16 MB and must be PDF, TXT, or an Office document. The handler sends the text summary and `logs.txt`. Build files are listed by name and reached through the published links.

## Console shells

`BaseShellRunner` keeps one long-lived shell per console session and feeds it commands on stdin. The shell reads from a pipe, so it cannot be interrupted with Ctrl-C. `cancel()` ends the shell and every process below it through `ProcessTreeKiller`, and the next command starts a new shell in the last working directory.

`ConsoleBloc` disposes and recreates the pipeline shell at the start of every run. A run never inherits a shell, a working directory, or queued input from an earlier run.
