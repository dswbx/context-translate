#!/usr/bin/env bash
set -euo pipefail

KEYS=(
  "ContextDiscovery.SelectedOllamaModel"
  "ContextDiscovery.SelectedProvider"
  "ContextDiscovery.SelectedOpenRouterModel"
  "ContextDiscovery.SelectedOpenAIModel"
  "ContextDiscovery.SelectedAnthropicModel"
  "ContextDiscovery.MyLanguage"
  "ContextDiscovery.TheirLanguage"
  "ContextDiscovery.ShowsMenuBarItem"
  "ContextDiscovery.Shortcut.KeyCode"
  "ContextDiscovery.Shortcut.Modifiers"
  "ContextDiscovery.FirstLaunchCompleted"
  "ContextDiscovery.OpenRouter.HasAPIKey"
  "ContextDiscovery.OpenAI.HasAPIKey"
  "ContextDiscovery.Anthropic.HasAPIKey"
  "ContextDiscovery.BubblePanel.size"
  "ContextDiscovery.ExplainTextPaneWidth"
  "NSWindow Frame ContextDiscovery.AssistantPanel"
)

DOMAINS=(
  "ContextTranslatePOC"
  "context-translate-poc"
  "ContextTranslateDiscovery"
  "context-translate-discovery"
)

for domain in "${DOMAINS[@]}"; do
  for key in "${KEYS[@]}"; do
    defaults delete "$domain" "$key" >/dev/null 2>&1 || true
  done
done

# All provider API keys live in one item. The second item is the old OpenRouter-only item.
security delete-generic-password \
  -s "ContextTranslateDiscovery.APIKeys" \
  -a "keys" \
  >/dev/null 2>&1 || true

security delete-generic-password \
  -s "ContextTranslateDiscovery.OpenRouter" \
  -a "apiKey" \
  >/dev/null 2>&1 || true

echo "POC settings reset. Quit and relaunch the POC to see the first-launch state."
