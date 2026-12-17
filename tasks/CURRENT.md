# Current Task

## Active Task

**Task ID:** TASK-003
**Status:** active
**Title:** Swift POC

## Current Checkpoint

Test the runnable Swift/SwiftUI discovery prototype and record what feels right or wrong, including the OpenAI and Claude API providers and Open at login.

## Immediate Next Step

Package and run the POC. Verify OpenAI with a real key, Open at login after a logout, and the bubble position on a second screen. Then work through the open items in `docs/REVIEW-2026-12-17.md`.

## Blockers

None.

## Discovery Notes

The POC builds and runs via `swift run` in `poc/`, but permission-dependent capture should be tested from the packaged app bundle. It should stay disposable by default. Codex CLI was removed because it was too slow. Providers are Ollama, OpenRouter, OpenAI, Claude and Apple Intelligence.

## Handoff Notes

Verify the first-launch Settings flow, compact `T` menu-bar label and visibility toggle, Accessibility/model warnings, recorded shortcut behavior, `Command+W` close behavior, selected-term context translations, OpenAI and Claude key/model/generation behavior, Open at login, and Apple Intelligence readiness/generation behavior in the running POC.
