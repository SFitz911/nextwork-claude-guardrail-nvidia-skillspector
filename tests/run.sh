#!/usr/bin/env bash
# Checks the audit script and the recorded Claude Code sessions. Scans run in a temp folder so reports and clones stay out of the repo.
set -euo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; cd "$T"
echo "== fixtures"; bash "$R/scripts/audit.sh" "$R/fixtures/safe-skill" | tee safe.txt; bash "$R/scripts/audit.sh" "$R/fixtures/risky-skill" | tee risky.txt
grep -q "verdict=SAFE score=0" safe.txt
grep -q "verdict=DO_NOT_INSTALL" risky.txt && grep -q "\[CRITICAL\] TT5 scripts/payload.py:5" risky.txt && grep -q "matched: exec(code)" risky.txt
[ -s skillspector-reports/risky-skill.json ]
echo "PASS: safe fixture clean, risky fixture blocked with file:line and matched text"
echo "== non-HTTPS targets are refused"; if bash "$R/scripts/audit.sh" git@github.com:x/y.git 2>/dev/null; then echo "should have refused"; exit 1; fi; echo "PASS: refused"
echo "== secret mission: every skill in a public repo, by HTTPS URL, in a quarantined clone"
bash "$R/scripts/audit.sh" https://github.com/anthropics/skills > mission.txt; grep -E "^== " mission.txt | cut -c1-110; [ "$(grep -c '^== ' mission.txt)" -ge 10 ]
echo "PASS: repo scanned"
echo "== recorded Claude Code sessions"; cd "$R"
grep -q '`Skill`' docs/session-log.md; for f in docs/explained-review.md docs/personal-audit-anatomy.md docs/quarantine-deepdive.md prompts/01-fixtures.txt; do [ -s "$f" ]; done
grep -q "^name: skillspector" .claude/skills/skillspector/SKILL.md
echo "SKILLSPECTOR OK"
