# Flows

## Setup

1. Settings › Project › New project picks the Flutter project and the Fluship workspace, or loads a saved config.
2. Settings › Integrations connects the stores and notifiers: Google Play service account, App Store Connect API key, Google Drive OAuth client, Slack webhook, Gmail app password and report recipient, and a WhatsApp agent API key.
3. Settings › Testers adds the people who get shared builds, in groups.
4. Settings › Signing sets up the Android upload keystore.
5. The Release tab sets the version, the builds, the channels and the git steps. A channel stays off until it is connected.

### WhatsApp agent

1. In WhatsApp, open Settings, then Agents, and create an agent. Open the agent chat, then Chat info, and copy the API key.
2. Paste the key in Settings under WhatsApp.
3. Send any message to the agent from the phone.
4. Press Connect. Fluship reads that message to learn the chat id, then "Send test message" confirms the link.

Changing the key clears the chat id, so Connect has to be pressed again.

Profiles are saved in `SharedPrefs` through `ProjectProfilesStore`. `ConfigBloc` loads the active profile at startup.

## Run pipeline

Start release on the Release tab is disabled while `ReleasePlan` has a blocking issue. Pressed, it runs the pre-flight checks. When all pass it dispatches `RunPipeline`. Otherwise `PreflightDialog` lists them: warnings can be accepted with Start anyway, failures must be fixed first.

1. `PipelineBloc` ignores the event if a run is already active.
2. It persists the active profile.
3. It refuses an empty project root or an empty Fluship workspace and emits a failure. No shell session starts.
4. It opens a console session through `PipelineConsolePort`.
5. `ConfigPipelineResolver.resolve` builds the step list from the current `ConfigState`.

Disabled stages resolve to an empty list and do not run.

## Step order

Owned by `ConfigPipelineResolver`. Add a stage there and in the Release sections. Do not insert steps inside the bloc loop.

1. App info: bump `pubspec.yaml` version and build number when both fields are set.
2. Pre-git: optional commit, then optional pull.
3. Common commands: optional `flutter clean`, then either `flutter pub get` or `flutter pub upgrade`.
4. Android build and artifact copy (AAB, APK, or split APK) when the Android stage is enabled.
5. iOS build and artifact copy when the iOS stage is enabled, after an optional download of the Swift packages. The target build runs on macOS.
6. Post-git: optional commit, then optional push.
7. Distribution: Play Store, App Store, Google Drive, for the channels that are enabled, have credentials, and upload a file this run builds.
8. Post-build commands.
9. Build report email.
10. WhatsApp summary: a text summary of every step, the Drive link when Drive uploaded in this run, and the pipeline log as `logs.txt`.

The Swift packages step runs `flutter build ios --config-only`, so Flutter picks the package manager. A project that still has a Podfile gets its `pod install` in the same step.

Play Store depends on a collected AAB. App Store depends on a collected IPA. Drive depends on a collected APK. With that build switched off, the upload is not in the run at all. The channel keeps its setting and comes back with the build. The report and the WhatsApp summary have no artifact dependency and are still sent after a failed run.

Critical steps stop the run. `FilePipelineLogWriter` writes the log into the Fluship workspace.

## Cancel

Cancel ends the running command: the pipeline shell and every process it started are stopped. The steps that had not run are marked skipped, and the report and WhatsApp steps do not run.

An upload or email step cannot be interrupted. The panel shows "Cancelling…" until that step returns, and Run is ignored until then.

The next Run always starts from the first step in a new shell. It does not continue the cancelled run.

## Resume a failed release

After a failed or cancelled run, the live view shows Resume next to Run again.

1. Fix the cause, in Settings or on the Release tab.
2. Resume dispatches `RunPipeline(resume: true)`. The steps that finished stay done, including uploads that went through. The rest run, and the report is sent again.
3. Run again starts from the first step.

## Promote on Google Play

History → pick a run that reached Google Play → Promote.

1. The dialog shows which tracks already hold the build's version code.
2. Pick Internal, Closed, Open or Production, and a rollout share for any track but Internal. Under 100% is a staged rollout.
3. Release to … sends it in one Play Console edit. Run Promote again to raise the share.

## Tag a release

Release › Git and cleanup › Tag the release adds `git tag -a v<version>+<build>` after the push. When Push is on, the tag is pushed too.

## What this app does not do

Fluship does not install or run itself on Android or iOS. Android and iOS in the pipeline are the target project. Do not delete those stages when changing Fluship's own platforms.

## Reshare a past release

History → pick a run → Reshare.

1. The dialog lists Google Play, TestFlight, Google Drive, the email report and WhatsApp. A channel is disabled when it is not connected or when the file it uploads (AAB, IPA or APK) is no longer on disk.
2. Play takes a track and release notes. Drive takes the testers to email and whether to post the link to Slack.
3. `ReshareRun` sends to each picked channel in order through `ReshareService`. Nothing is built, and the saved config is not changed.
4. Progress and the result of each channel show at the top of the run detail.
