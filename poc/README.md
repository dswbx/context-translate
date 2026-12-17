# Context Translate POC

This directory contains the runnable native macOS proof of concept.

## Goal

Learn what the real app must account for before we plan and build the production MVP.

## POC Scope

The POC currently includes:

- menu-bar app shell
- global shortcut or practical trigger alternative
- selected text capture with clipboard fallback
- normal and floating bubble windows
- translation-first selected text view
- clickable original words with detail explanations
- composer with tone variants
- writing review mode
- local Ollama provider
- optional OpenRouter, OpenAI and Claude providers with API keys stored in macOS Keychain

## Run

Requirements:

- macOS
- full Xcode (Command Line Tools alone cannot build the SwiftUI macros)
- optional: Ollama running locally at `localhost:11434`
- optional: OpenRouter, OpenAI or Anthropic (Claude) API key

From this directory:

```bash
swift run
```

If `xcode-select` points to the Command Line Tools, set Xcode for the command:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

Expected behavior:

- On first launch, the app opens Settings.
- After that, the app does not open a window at launch. Use the menu bar item or the shortcut. Opening the app again (for example from Finder) shows Settings.
- If the menu bar item is hidden and the shortcut cannot be registered, the app opens Settings at launch so you can fix it.
- The app appears in the macOS menu bar as `T`, unless disabled in Settings.
- Choosing `Open Assistant` opens a floating assistant panel.
- Pressing `Command+Option+E` opens a floating bubble near the current selection when possible.
- The app tries Accessibility selection first, then temporary copy-restore, then clipboard fallback.
- Settings are available from the app menu, the status menu, and `Command+,`.
- Settings can record a different popover shortcut for this POC. The shortcut needs Command, Control or Option. If another app uses the shortcut, the old shortcut stays active.

### Open at login

Turn on `Open at login` in Settings > App. This works only in the packaged `.app`, not with `swift run`. If macOS asks for approval, use the `Open Login Items` button to allow it in System Settings.

## Build Interim App Bundle

To create a local `.app` bundle that is easier to share or drag into Applications:

```bash
bash scripts/package-app.sh
open "dist/Context Translate POC.app"
```

The script builds the release executable, wraps it in `dist/Context Translate POC.app`, and ad-hoc signs the bundle when `codesign` is available. This is only an interim local bundle; it is not notarized and is not a production distribution flow.

The app bundle version comes from `VERSION`. During the POC, versions use a simple incrementing format like `poc-1`, `poc-2`, and so on.

## GitHub Release

The manual `Release POC App` GitHub Action increments `VERSION`, commits the bump, builds the `.app`, zips it, and attaches the zip to a GitHub Release tagged with the same version.

## AI Providers

The POC supports:

- **Ollama:** default, local provider. Install/run a model in Ollama, then refresh models in Settings.
- **OpenRouter:** optional cloud provider. Add an API key in Settings, enter a model ID, then test.
- **OpenAI:** optional cloud provider. Uses the OpenAI API directly with your API key.
- **Claude:** optional cloud provider. Uses the Anthropic API directly with your API key. The default model is Claude Haiku 5.5 (`claude-haiku-5-5`), which is fast.
- **Apple Intelligence:** optional on-device provider. Select it in Settings, run **Test Apple Intelligence**, and use it only after the readiness test passes.

OpenRouter sends selected text and prompts to OpenRouter and the selected upstream model provider. OpenAI sends selected text and prompts to OpenAI. Claude sends selected text and prompts to Anthropic. Ollama keeps model calls local. Apple Intelligence uses Apple on-device generation when this Mac is eligible, Apple Intelligence is enabled, local models are ready, and the selected translation language pair is installed.

All API keys are stored in one macOS Keychain item. The app reads it once per run, when a key is first needed. Keys stay saved for the next run. After an update of the ad-hoc signed app, macOS can ask one time for Keychain access.

To use OpenAI:

1. Open Settings and select **OpenAI**.
2. Paste your OpenAI API key and click **Save Key**.
3. Click **Refresh Models**.
4. Pick a model. The app has no default OpenAI model.
5. Click **Test Connection**.

To use Claude:

1. Open Settings and select **Claude**.
2. Paste your Anthropic API key and click **Save Key**.
3. Click **Refresh Models** if you want a model other than Claude Haiku 5.5.
4. Pick a model.
5. Click **Test Connection**.

If a request fails, the status line shows the reason, for example a rejected key, no credits, or a rate limit.

Apple Intelligence readiness checks both Foundation Models generation and Apple Translation with the current Mine/Theirs languages. If Apple Intelligence later becomes unavailable while selected, the POC shows the Apple-specific failure reason and does not silently fall back to Ollama or OpenRouter.

If the readiness test says a language pair is supported but not installed, install both languages in macOS:

1. Open **System Settings**.
2. Go to **General > Language & Region**.
3. Click **Translation Languages**.
4. Click **Download** for both the source language and target language, for example English and German.
5. Turn on **On-Device Mode** if you want macOS to process translations locally.
6. Return to the POC and run **Test Apple Intelligence** again.

## Development Watch

For a lightweight restart-on-change loop, run:

```bash
bash scripts/dev-watch.sh
```

The watcher polls `Package.swift` and `Sources/**/*.swift`, stops the running prototype, and starts `swift run` again when files change.

## Reset Settings

To simulate a first launch, quit the POC and run:

```bash
bash scripts/reset-settings.sh
```

This clears the POC's known `UserDefaults` keys and removes all stored API keys from macOS Keychain.
It also resets first-launch onboarding, menu-bar visibility, and the recorded shortcut back to the default.

### Product Review Questions

- Does clipboard fallback feel acceptable for discovery?
- Does the floating panel feel like the right surface?
- Is translation-first helpful before phrase details?
- Are phrase chips a good way to ask for deeper explanation?
- Should composer live beside explanation, or as a separate mode?

## Non-Goals

- production architecture
- final visual design
- durable database migrations
- App Store packaging
- iOS sharing

## Required Handoff

After prototype work, update:

- `docs/DISCOVERY.md`
- `tasks/PROGRESS.md`
- `tasks/CURRENT.md`

Record what worked, what failed, what surprised you, and what the real MVP should do differently.
