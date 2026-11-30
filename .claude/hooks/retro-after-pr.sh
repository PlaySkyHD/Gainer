#!/usr/bin/env bash
# PostToolUse reminder; the owning caller schedules retros at domain boundaries.
input=$(cat)
command=$(jq -r '.tool_input.command // ""' <<<"$input")
[[ "$command" =~ gh[[:space:]]+pr[[:space:]]+create ]] || exit 0
jq -e '.tool_response | tostring | test("github\\.com/[^/]+/[^/]+/pull/[0-9]+")' <<<"$input" >/dev/null || exit 0
jq -n '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: "A pull request was just created. Record deviations for the owning domain step. After each completed domain skill, including idea creation and refinement, the authorized higher-layer caller runs retro once for that completion ID. PR creation is a technical event and does not add a separate retro. This hook never invokes a skill or creates an upward call. Follow .agents/skills/domain-completion.md."}}'
