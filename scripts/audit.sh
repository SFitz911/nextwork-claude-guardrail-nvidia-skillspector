#!/usr/bin/env bash
# Thin wrapper kept for tests/run.sh: the real script ships inside the skill folder.
exec bash "$(dirname "$0")/../.claude/skills/skillspector/scripts/audit.sh" "$@"
