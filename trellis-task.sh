#!/usr/bin/env bash
# Trellis task.py wrapper for DeepSeek Harness (DSH) sessions.
#
# Why this exists:
#   Trellis 0.6.14 resolves session identity from Claude / Codex / Cursor / Snow
#   etc. env vars, but does not know DSH's DSH_SESSION_ID. Without a context key
#   `task.py start` runs in degraded mode: it flips task.json status to
#   in_progress but never writes the per-session active-task pointer, so
#   `task.py current` returns "none" on the next shell call and the task context
#   dies with the conversation.
#
#   This wrapper maps DSH_SESSION_ID -> TRELLIS_CONTEXT_ID so `start` / `current`
#   / `finish` persist across turns. It also makes the call work from any
#   subdirectory, since ROOT is resolved from the script location.
#
# Usage:
#   ./trellis-task.sh current --source
#   ./trellis-task.sh create "标题" --slug my-task
#   ./trellis-task.sh start .trellis/tasks/MM-DD-my-task
#   ./trellis-task.sh finish
#   ./trellis-task.sh list --mine
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# An explicit TRELLIS_CONTEXT_ID always wins; only fill in from DSH.
if [[ -z "${TRELLIS_CONTEXT_ID:-}" && -n "${DSH_SESSION_ID:-}" ]]; then
  export TRELLIS_CONTEXT_ID="dsh:${DSH_SESSION_ID}"
fi

exec python3 "${ROOT}/.trellis/scripts/task.py" "$@"
