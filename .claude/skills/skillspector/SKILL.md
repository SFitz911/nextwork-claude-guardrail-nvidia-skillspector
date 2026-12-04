---
name: skillspector
description: Security-scan an untrusted Claude Code skill (local folder or HTTPS git repo) with NVIDIA SkillSpector before installing it. Use when the user asks to vet, audit, or check a skill.
allowed-tools: Bash(bash *skillspector/scripts/audit.sh:*), Bash(*skillspector/scripts/audit.sh:*), Read
---
# /skillspector: scan before you install

1. Take the argument as a local path or an `https://` git URL. Refuse other schemes.
2. Run the bundled script exactly as `bash ${CLAUDE_SKILL_DIR}/scripts/audit.sh <target>`. It lives inside this skill folder, so the skill still works after it is copied to `~/.claude/skills/`. It quarantines remote repos in a temp dir (clone only, never install or execute), then runs `skillspector scan --no-llm -f json` on every skill it finds.
3. For each skill, report: the verdict (`recommendation`), score, severity and the worst single issue, then each issue's id, file:line, matched text, pattern and remediation, quoting what the script prints. A remote repo is cloned under `./quarantine/` and each skill's full JSON report is in `./skillspector-reports/`: Read those (never run anything) when the printed list says there are more findings or a verdict needs checking against the source line.
4. Recommend **do not install** for any CRITICAL/HIGH finding. Never run code from the scanned skill.
