# Fluship breakage audit

Commit audited: `f01c7a4` (master). Date: 2026-12-09.

Scope: what can break the app. That means crashes, hangs, lost or corrupted data, wrong results, and broken state. Fluship is a local, single-user app, so security, privacy, compliance, CI and docs were left out on purpose.

## 1. Summary

The desktop app works on the happy path. The analyzer is clean and all 301 existing tests pass. Off the happy path it has real failures:

1. **Data loss.** An import in Settings silently overwrites a saved profile, and edits made after it are never saved (F1).
2. **Frozen releases.** No upload has a timeout, and Cancel can't stop an upload. A stalled network or an unfinished Google sign-in freezes the release for good (F2).
3. **Web is dead.** The Web build crashes before the first frame and shows a blank page (F3).
4. **Stuck states.** A moved project folder hides every profile at startup (F4). A commit message with one `"` hangs the run (F5). A shell that fails to start leaves the run "running" until the app restarts (F6).
5. **Failure shown as success.** Failed git steps (F7) and some App Store errors (F9) are reported as passed.

**Verdict: NOT READY for Web. READY WITH CONDITIONS for desktop:** fix F1, F2 and F4–F8 first. Most of them are small changes.

Totals: **30 findings**: 3 Critical, 8 High, 12 Medium, 7 Low. 42 new tests reproduce them, and 24 more show which paths behave correctly.

## Status: all 30 findings fixed (2026-12-09)

F1–F30 are fixed in the working tree (not committed). `flutter analyze` is clean on the whole project, and the full `flutter test` run is listed under "Test run" below.

### Critical and High

| ID | What changed |
|---|---|
| F1 | `_persist` skips an unsaved import. Import is removed from Settings and stays on Add project, which has Save Profile |
| F2 | New `StallTimeoutClient` wraps the Drive and Play clients: the request fails after 3 min with no bytes moving, while a slow upload still finishes. Drive sign-in ends after 5 min, and a browser that won't open fails the step. Slack has a 20 s limit; iTMSTransporter is stopped after 60 min |
| F3 | New `HostPlatform` (safe on Web) is used where Web reaches a `Platform` check. Web now opens, and every tab renders. Running a pipeline or a Terminal command still needs a desktop OS |
| F4 | A missing project folder keeps the saved profile and the profile list, and shows what to fix |
| F5 | `sh` runs each command as `command eval '<cmd>' </dev/null`. Git arguments are quoted with the new `ShellQuote`. Tested with macOS `sh` and `dash`; `cmd` is unchanged |
| F6 | A shell that can't start ends the run as failed |
| F7 | `|| true` is gone. An empty commit is skipped, and an existing tag is kept |
| F8 | Preflight turns a missing git or a git timeout (20 s) into a check, and reads `key.properties` as ISO-8859-1. Start release shows a toast for any other error |
| F9 | `ERROR ITMS-` / "were not uploaded" lines fail the upload even with exit 0 |
| F10 | A failed tester email after a Drive upload is logged as a warning; the step succeeds |
| F11 | History logs strip `\r` on save and split only on `\n` on read |

### Medium and Low

| ID | What changed |
|---|---|
| F12 | A `_starting` flag is set before the first await, so a second Run again / Resume click while the first is starting does nothing |
| F13 | Shell output is split into lines on `\n`, and only the last open line is merged. An over-long line keeps its end (`… [output truncated] <tail>`). The per-session cap went up to 20,000 lines, because the saved run log is built from the session |
| F14 | The pubspec reader and bump use top-level (unindented) `name:` / `version:` only, first match wins |
| F15 | The build number must match `^[1-9]\d*$` and be at most 2,100,000,000 |
| F16 | Power is an internal step. New `PowerService` runs the OS command (`osascript`/`pmset` on macOS, `shutdown`/`rundll32` on Windows, `systemctl`/`loginctl` on Linux). The delay is a wait you can cancel, with a warning line in the log |
| F17 | If the pubspec name is already another profile's key, the profile keeps its stored key instead of throwing. The second case was already fixed by F4 |
| F18 | Slack's status line comes from the steps that already completed in this run. The distribution context is now built for each step, so it sees the current step results |
| F19 | Drive no longer trashes an earlier folder with the same name; each upload gets a new folder |
| F20 | Each run writes to its own `…/<build>/<YYYYMMDD-HHMMSS>/` folder (the run's start time; a resume keeps the first run's). Collect, Open outputs, the run log and the History record all use it |
| F21 | AABs are collected from every `bundle/*Release` folder |
| F22 | `key.properties` values are written with Java Properties escaping (`\\`, `\n`, a leading space, `\uXXXX` beyond ASCII) and read back the same way |
| F23 | The Processes poll timer is started only by the latest visibility event, is cancelled before it's replaced, and doesn't add events after close |
| F24 | The shell runner watches `exitCode`. If the shell exits mid-command (`exit` in the Terminal), the command ends with that exit code and the next command starts a new shell |
| F25 | File Manager uses `BlocProvider(create: …)`, so leaving the page closes its bloc |
| F26 | The process details sheet scrolls |
| F27 | The live-view status pill and label are in a `Wrap` |
| F28 | The `ps` parser needs the rss column, which Fluship always asks for. A row without a command is skipped |
| F29 | Bump keeps a CRLF line ending and the inline comment on the version line |
| F30 | A pipeline log line added while a shell step runs also goes into the pending lines, so the next output flush doesn't drop it |

### Tests changed with intent

- `git_step_builder_test` and `config_pipeline_resolver_test` were updated for the new git commands.
- `google_drive_handler_test` now expects F10's warning.
- `console_line_buffer_test` uses the new line cap, expects the tail of an over-long line, and has a new test for splitting output into lines.
- `process_enumerator_test` uses `ps` rows with the rss column, as Fluship requests them.
- In `test/audit/`:
  - The timeout tests pass short limits, A9 uses `sleep 30` (`cat` no longer hangs), and the import test checks Save Profile.
  - A6 checks that Power is an internal step with its delay and checks `PowerService.commandFor`. It never runs the command.
  - The `+5` build-number test matches the new message.
  - The rerun test gives the two runs different start times, as real runs have.
  - The File Manager test waits for the last page's pop transition before it counts open blocs.

### Known gaps

- Windows `cmd` quoting, the Windows Power commands and F24 on `cmd` were not run; only macOS `sh` and `dash` were.
- After a Drive sign-in timeout the local loopback listener stays open until the app quits.
- Internal steps (Drive, Play, App Store, Power after its delay) still can't be cancelled once they start. The upload timeouts from F2 bound how long they can hang.

### Test run

`flutter test`: **368 passed, 0 failed**. That is the original 301, plus the 66 audit tests in `test/audit/`, plus 1 new console test. All 42 audit tests that reproduced a finding now pass.

One earlier full run had `release_screen_test` time out twice in `pumpAndSettle`. It passed on both reruns and in the final run, so it looks like a timing flake under load, not a regression.

## 2. Scorecard (breakage only)

| Area | Score | Why |
|---|---|---|
| Config and profiles | 4/10 | Import data loss, startup lock-out from a moved folder, pubspec misreads |
| Pipeline and shell | 5/10 | Cancel and resume are solid. Quoting, stdin and failed session start can hang or stick |
| Uploads | 3/10 | No timeouts anywhere except SMTP and WhatsApp; a wrong success and a repeated upload on resume |
| History and artifacts | 6/10 | Pruning, indexing and damaged records are fine; CRLF logs and overwritten outputs are wrong |
| UI | 8/10 | Nothing crashes a screen in normal use; small leaks and overflows |
| Platforms | 2/10 | Web crashes on start; the Windows git wrapper is likely broken (F7) |

## 3. System map (short)

`main` → `AppDependencies` → GetIt singletons (`ConfigBloc`, `ConsoleBloc`, `PipelineBloc`, `HistoryBloc`).

A release goes through these steps:

1. `ConfigPipelineResolver` turns the profile into an ordered list of `CommandStep`s.
2. `PipelineBloc` runs each step. A step is either an internal callback (version bump, collect, upload, email) or a command string fed to a long-lived `sh` or `cmd` shell through `BaseShellRunner`. That runner sends an end marker after each command so it can tell where the command stopped.
3. Results go to `RunHistoryStore`, as JSON and log files under `<workspace>/history/`.

Profiles are kept in SharedPreferences.

Critical paths by risk:
1. The release run: bump → git → build → upload.
2. Store and Drive uploads, plus resume and reshare.
3. Loading, importing and switching profiles.
4. History logs and reshare.
5. The Terminal and Processes tabs.

## 4. Findings

Line numbers are at `f01c7a4`. A test listed under "Test" asserts the correct behaviour, so it fails until the bug is fixed.

### Critical

**F1 · An import in Settings overwrites a saved profile, and later edits are never saved**
- Confidence: Confirmed. Category: data loss.
- Location:
  - `lib/features/config/bloc/config_bloc.dart:260`: the import keeps `activeProject`.
  - `config_bloc.dart:140, 191`: `_persist(state)` runs on New and Switch.
  - `_persist` (end of `config_bloc.dart`) never checks `pendingImport`.
  - `config_bloc.dart:94, 108`: edits return early while `pendingImport` is set.
  - `lib/features/settings/views/settings_screen.dart:56` shows Import on a screen with no Save button.
- Reproduce:
  1. Go to Settings › Project › Import and pick a config for another project.
  2. Click Add project, switch project, or start a release.
  3. The active profile is now overwritten with the imported paths. On the next start this also triggers F4.
  - If you stay on Settings instead, nothing you edit is saved, because `pendingImport` never clears.
- Test: `config_audit_test.dart`, "import in Settings (no Save) then Add project does not overwrite the active profile" and "edits after an import in Settings are persisted".
- Fix:
  - In `_persist`, return early when `config.pendingImport` is true.
  - Drop the pending import on New or Switch.
  - Either remove `ConfigBackup` from `SettingsScreen` or add a Save button there.
- Effort: S.

**F2 · Uploads with no timeout freeze the release, and Cancel can't end them**
- Confidence: Confirmed. Category: hang.
- Cancel cannot interrupt internal steps (`lib/features/pipeline/bloc/pipeline_bloc.dart:619`). So a step that never returns freezes the run until the app is killed.
- Where it happens:
  - **Drive consent:** `lib/services/distribution/drive/drive_auth_browser.dart:31` waits for the localhost callback forever. It is reached when the token JSON has no `refresh_token`; preflight only checks that the file exists.
  - **Browser launch:** `drive_auth_browser.dart:38` throws inside a callback that googleapis_auth types as `void`. The error escapes as an unhandled zone error, and the flow keeps waiting.
  - **HTTP calls:** `drive_uploader.dart`, `play_store/play_edit.dart:34`, `play_store/play_store_uploader.dart:64` and `slack/slack_notifier.dart:53` have no timeout. A half-open socket (sleep/wake, Wi-Fi handover) never returns.
  - **Slack after Drive:** `handlers/google_drive_handler.dart:75` awaits Slack after the Drive upload has already finished, so a silent webhook holds a done step.
  - **App Store:** `app_store/app_store_uploader.dart:90` starts iTMSTransporter with no time limit.
  - Mail (60 s) and WhatsApp (90 s / 3 min) do have timeouts.
- Tests: `distribution_audit_test.dart`, group "timeouts" (6 tests, each hits a `TimeoutException`).
- Fix:
  - Wrap each upload call in a timeout. Use a long one for the upload itself and a short one for metadata calls and Slack.
  - Kill iTMSTransporter when it times out.
  - Race the browser-launch error against the consent flow with a `Completer`, and time the consent out after about 3 minutes.
  - Make preflight fail when the token JSON has no `refresh_token`.
- Effort: M.

**F3 · The Web build crashes on startup**
- Confidence: Confirmed. I built and ran it.
- Location: `lib/shared/models/ios_config.dart:11` calls `Platform.isMacOS`. It is reached from `ConfigState.empty()` inside `AppLocator.initialize` (`lib/di/locator.dart`).
- Evidence: I ran `flutter build web --profile`, served it on localhost and loaded it in a browser. The page stays blank, and the console shows `Uncaught Error at _Platform_operatingSystem ← $get$Platform_isMacOS ← ConfigState_ConfigState$empty ← AppLocator_initialize`.
- Impact: on Web the app never opens. Even after this one fix, the pipeline, Terminal, Processes, signing and history all need `dart:io` (34 files, no `kIsWeb` guard), so on Web they can't work at all.
- Fix (pick one):
  - Drop Web from the supported platforms in README and AGENTS.md (simplest).
  - Or guard `Platform` behind `kIsWeb` and disable the shell features on Web.
- Effort: S for the first option, M for the second.

### High

**F4 · A moved or deleted project folder locks you out of every profile at startup**
- Confidence: Confirmed.
- Location: `config_bloc.dart:113, 131` → `_loadProjectProfile` → `_refreshProjectInfo` throws `FlutterProjectException`. `BaseBloc` then puts the error on `ConfigState.empty()`, so `projectNames` is `[]`.
- Impact: Release shows "Could not load the project", and Retry fails forever. The Settings project list is empty, so you can't switch to or delete another profile.
- Test: "startup with the active project folder moved keeps other profiles listed and no error".
- Fix: catch `FlutterProjectException` in `_loadConfig`. Emit the stored profile without the refresh, keep `projectNames`, and show a warning.
- Effort: S.

**F5 · Shell input can swallow the end marker and hang the step: an unbalanced quote, or a command that reads stdin**
- Confidence: Confirmed.
- Location:
  - `lib/services/pipeline/resolver/git_step_builder.dart:13`: `git commit -m "$message"`.
  - `lib/services/console/runners/sh_shell_runner.dart:17-24` and `base_shell_runner.dart:133`: the command, its end marker and `_fluship_ec=$?` all go down the same stdin.
- Reproduce:
  - Set the commit message to `Fix "login screen`. `sh` keeps reading the marker lines as part of the open string, so the step never ends.
  - In the Terminal, run `cat` or anything that prompts. It eats the marker: the command hangs, or `read x; true` reports exit 1 instead of 0.
  - Cancel does recover in both cases.
- Tests: `pipeline_shell_audit_test.dart` A1, A2, A3.
- Fix:
  - Single-quote shell arguments (`'${s.replaceAll("'", "'\\''")}'`), and quote the branch name too.
  - Run each command as `{ <cmd>\n} </dev/null`, or from a temp script, so a syntax error ends the step with exit 2 instead of hanging.
- Effort: M.

**F6 · A shell that fails to start leaves the run "running" until the app restarts**
- Confidence: Confirmed.
- Location: `pipeline_bloc.dart:231-241` emits `.running` and then awaits `createSession`. `BaseBloc.handler` only sets `error`.
- Reproduce: move the project folder, then press Run again or Resume. These skip preflight. `BaseShellRunner.start` throws "Working directory does not exist".
- Impact: Start is blocked, Cancel does nothing, and Dismiss is hidden.
- Test: B1.
- Fix: wrap the run body in try/finally so it always ends in `.failed`, or create the session before emitting `.running`.
- Effort: S.

**F7 · Git failures are reported as success**
- Confidence: Confirmed on sh. Windows is Likely.
- Location: `git_step_builder.dart:13, 24, 38-40, 51` all end in `|| true`.
- Impact:
  - A failed pull (merge conflict, no network) still lets the build go ahead.
  - A failed push or tag still shows green.
  - On Windows `true` is not a cmd command. A failed git command then fails with 9009, so a commit on a clean tree ("nothing to commit") fails the whole run.
- Test: A5.
- Fix: remove `|| true`. Skip an empty commit explicitly with `git diff --cached --quiet || git commit …`.
- Effort: S.

**F8 · Start release silently does nothing when preflight throws**
- Confidence: Confirmed.
- Location:
  - `lib/features/release/widgets/release_summary.dart:160-167`: `try`/`finally` with no `catch`.
  - `lib/services/release/preflight_service.dart:42, 78`: `Process.run('git')` throws `ProcessException` when git isn't installed.
  - `lib/services/signing/android_signing_service.dart:71`: a Latin-1 `key.properties` throws `FileSystemException`.
- Impact: the spinner stops, and no dialog or toast appears.
- Tests: "git not installed gives a failed check, not an exception" and "a key.properties saved in Latin-1 does not crash inspect".
- Fix:
  - Catch `ProcessException` in `_gitChecks` and return a failed check.
  - Read `key.properties` as latin1, which is what Java does.
  - Add a `catch` in `_start` that shows a toast.
  - Put timeouts on the git calls.
- Effort: S.

**F9 · App Store errors that exit with 0 are reported as uploaded**
- Confidence: Likely. The test shows the code path; I didn't reproduce the real transporter output.
- Location: `app_store_uploader.dart:120` only checks the exit code. iTMSTransporter can log `ERROR ITMS-…` or "package(s) were not uploaded" and still exit 0. Fastlane parses the output for this reason.
- Test: "App Store: exit code 0 with an ITMS error is not reported as uploaded".
- Fix: also fail when the output has `ERROR ITMS-` or "were not uploaded".
- Effort: S.

**F10 · A Drive upload that worked is marked failed when the tester email fails, so resume uploads it again**
- Confidence: Confirmed.
- Location: `handlers/google_drive_handler.dart:147`.
- Impact: resume runs the step again. That trashes and recreates the folder, and the link changes.
- Test: "Drive: a finished upload with a failed tester email is not a failed step".
- Fix: return success with a warning, or move the email into its own step.
- Effort: S.

**F11 · History shows the wrong log lines for each step after CRLF output (Windows)**
- Confidence: Confirmed.
- Location: `lib/services/history/run_history_store.dart:45` replaces only `\n` on save, but `readAsLines` at `:82` also splits on `\r`. Every step range after the first CRLF line shifts, and no error is shown.
- Test: "a step log reads back the same lines after a CRLF build".
- Fix: strip `\r` on save, or split only on `\n` when reading.
- Effort: S.

### Medium

| ID | Finding | Location | Evidence | Fix (effort) |
|---|---|---|---|---|
| F12 | Two quick Run again or Resume clicks start two runs that share step state; the second kills the first one's shell | `pipeline_bloc.dart:68-72`: the `isRunning` check comes before `await persistActiveProfile()` | B2; UI "a second Run again / Resume…" (2 runs) | `droppable()` transformer, or a `_starting` flag set before the first await (S) |
| F13 | A long step loses the end of its output, which is usually where the error is. Raw chunks join one never-finished line, and the 256 KB cap keeps the start | `console_line_buffer.dart:34-41, 78-81`; `console_bloc.dart:502` | C1: 300 KB then `FAILURE…` gives one 262 KB line without the failure | Split chunks on `\n`; trim from the front (M) |
| F14 | The pubspec reader matches nested `name:`/`version:` (hosted deps), so the profile key or version is wrong. Bump can rewrite a dependency's version | `pubspec_parser.dart:8-14, 52-57` | 3 tests: "parse ignores nested…" ×2, "bump without a top-level version…" | Match only lines with no indent; take the first match (S) |
| F15 | Build number `+5` or `0x10` passes validation; bump writes `version: 1.0.0++5`, which breaks every later `flutter` command | `release_plan.dart:65, 80` (`int.tryParse`) | "build number "+5" is blocked…" | Validate with `^[1-9]\d*$`, max 2100000000 (S) |
| F16 | The Power step always fails: the shell runs `power shutdown` (exit 127), so every run with Power on ends "failed" | `step_resolvers.dart:340-346` has no `onExecute` | A6 | Add an internal step that runs the platform command (S) |
| F17 | A profile key that collides with the pubspec name throws on load or switch. Deleting the active profile fails when the fallback profile's folder is gone | `config_bloc.dart:177-178, 308-310`; `project_profiles_store.dart:50` | 2 tests in group "profiles" | Keep the stored key on collision; delete first, then try fallbacks in turn (S) |
| F18 | Slack says "PlayStore submitted" before Play has run (Drive runs first) | `google_drive_handler.dart:174` reads config flags | "Drive Slack post does not announce a Play upload that has not run" | Send Slack after all uploads, built from step results (S) |
| F19 | Reshare to Drive trashes the folder an earlier run shared, so old links in History and emails stop working | `drive_uploader.dart:62` | "Drive reshare does not trash the folder an earlier run shared" | Don't trash on reshare (S) |
| F20 | A rerun with the same version and build overwrites the earlier run's files, so reshare of the old run sends the new binary | `artifact_collector.dart:103` | "a rerun with the same version keeps the earlier run's files" | Add the run id to the output path (S) |
| F21 | App bundles from flavored projects (`default-flavor`) are not found | `artifact_collector.dart:16` only checks `bundle/release` | "collects an app bundle built with a default flavor" | Search `bundle/*Release` (S) |
| F22 | `key.properties` is written without Java Properties escaping. A `\` in a password changes what Gradle reads, so the release build fails while Signing shows ready. `C:\keys\x.jks` has the same issue (Likely) | `android_signing_service.dart` `link()` and `_read` | "a password with a backslash is written so Gradle reads it back" | Escape and unescape like `java.util.Properties` (S) |
| F23 | The Processes poll timer leaks: leaving during the first refresh, or a quick re-visit, keeps `ps`/PowerShell running every 2 s for good, and it can throw after close | `process_manager_bloc.dart:59-73` | 2 tests in "ProcessManagerBloc refresh timer" | Cancel before reassigning; `restartable()` for visibility events; check `isClosed` (S) |

### Low

| ID | Finding | Location | Evidence |
|---|---|---|---|
| F24 | Typing `exit` in the Terminal leaves the session "running" until Cancel | `base_shell_runner.dart:64-86` never listens to `exitCode` | A4 |
| F25 | Each File Manager visit leaks a `FileManagerBloc` and adds an event from `build` | `file_manager_screen.dart:23` uses `BlocProvider.value` with a factory | "File manager bloc is closed when the page is popped" |
| F26 | The process details sheet overflows with a long command and can't scroll | `process_row.dart:107-118`, `app_sheet.dart:91` | "Process details sheet…" (overflow 17519 px) |
| F27 | The live-view banner status row overflows under about 500 px (Likely) | `release_live_view.dart:115-129` | "Release live view (failed)…" |
| F28 | A `ps` line with an empty command is read as a process whose command is its RSS | `process_enumerator.dart:41-58` | "unix: pid ppid rss with an empty command…" |
| F29 | Bump drops CRLF and any inline comment on the version line | `pubspec_parser.dart:52, 81` | "bump keeps CRLF line endings" |
| F30 | A log line added while a shell step runs (for example "step removed") is overwritten | `console_bloc.dart:466-483` | Likely, no test |

## 5. Quick wins (under an hour each)

| Fix | For |
|---|---|
| `if (config.pendingImport) return;` in `_persist`, and remove Import from Settings | F1 |
| Catch `FlutterProjectException` in `_loadConfig` and keep `projectNames` | F4 |
| try/finally around the run body | F6 |
| Drop `|| true`, and handle "nothing to commit" | F7 |
| `catch` in `_start`; catch `ProcessException` in preflight | F8 |
| `droppable()` on `RunPipeline` | F12 |
| `^[1-9]\d*$` for the build number | F15 |
| Internal Power step | F16 |
| `.timeout` on the Slack post | part of F2 |

## 6. Roadmap

**Before the next release:**
- F1, F2, F4–F8.
- F3: decide whether Web stays a supported target.

**Next:** F9–F11, F13–F15, F17, F19–F22.

**Later:** F12, F16, F18, F23–F30.

## 7. What was run

| Command | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test --coverage` (existing suite) | 301 passed, 0 failed. Line coverage 62.7% (overstated: files no test imports are not counted) |
| `flutter pub outdated` | All direct dependencies up to date |
| `flutter build web --release` / `--profile`, served on 127.0.0.1 and loaded | Builds; crashes on start (F3) |
| `flutter test test/audit/config_audit_test.dart` | 6 pass, 11 fail |
| `flutter test test/audit/pipeline_shell_audit_test.dart` | 3 pass, 9 fail |
| `flutter test test/audit/distribution_audit_test.dart` | 6 pass, 15 fail |
| `flutter test test/audit/ui_audit_test.dart` | 9 pass, 7 fail |
| `flutter analyze test/audit` | 9 info-level lints, no errors |

The four `test/audit/` files are **not committed**. While they are present, `flutter test` on the whole project fails with 42 failures. That is on purpose: each failure is one of the findings above. Delete them, or keep them and make them pass as you fix things.

Real shells (`sh`) and real files were used. Uploads used `MockClient`, fake processes and a localhost OAuth port. Nothing was sent to Google, Apple, Slack, Gmail or WhatsApp. No code under `lib/` was changed.

## 8. Checked and found fine

- **Cancel:** it kills the whole process tree, and the next command gets a fresh shell.
- **Exit codes:** they parse correctly on sh, including output with no trailing newline.
- **Resume:** it keeps only completed steps that don't always run, and collect steps accept files built since the first start.
- **Imports:** malformed, legacy snake_case and non-object JSON are all reported as errors, not thrown.
- **Theme:** a stale saved theme key falls back to the default.
- **History:** pruning, `RunLogIndex` ranges, and a damaged record among good ones all behave.
- **Artifact collection:** stale APKs are skipped and all split APKs are kept.
- **Screens:** Release, History, Settings, Processes (350+ rows) and the console (2000 lines plus a 256 KB line) render without exceptions at 400×700 and 1400×900.
- **Async UI:** every `await` before `context`/`setState` has a `mounted` check, and every controller is disposed.

## 9. Not covered

- **Windows and Linux were not run.** The `cmd` runner, the Windows git wrapper in F7, and the Windows-path case in F22 are based on reading the code.
- **No real store or Drive calls.** F9 depends on how the real transporter behaves.
- **Quitting the app mid-run** was not tested. There is no exit hook, so the current shell command probably keeps running.
- **Play commit lost in transit:** if the commit succeeds on Google's side but the response is lost, resume probably fails with "version code already used". Suspected, not tested.
