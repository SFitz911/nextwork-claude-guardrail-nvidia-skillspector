# Claude Guardrail: NVIDIA SkillSpector

> 📚 **NextWork learning project.** This is a practice project I built while working through NextWork's [Claude Guardrail: NVIDIA SkillSpector](https://nextwork.ai/projects/8f4a304d-7fdb-433a-83ca-da2e349c1478) guide. It is part of my **Learning** portfolio and is fully separate from my production projects.

**Category:** Learning › AI Security  
**Status:** ✅ Completed

**Proof:** Official NextWork write-up: [web](https://nextwork.ai/build_a_rag_api_with_fastapi_sfitz9111/docs/8f4a304d-7fdb-433a-83ca-da2e349c1478) · [PDF](proof/claude-guardrail-nvidia-skillspector.pdf)

## Overview

Agent skills are code plus instructions, so installing one blind is a supply-chain risk. This project wraps NVIDIA's SkillSpector scanner in a Claude Code skill whose script quarantines a remote repo (clone only), scans each skill and prints a verdict with the evidence behind it. Claude Code runs it and explains what it found; the scanner decides nothing on its own.

## Summary

I loaded the `/skillspector` skill into live Claude Code sessions and used it for everything in the guide. Claude ran my bundled audit script on a safe and a risky fixture and explained each verdict (rule, score, file:line, fix); audited a third-party skill I had installed (verdict DO_NOT_INSTALL; it judged the three findings it could check weak, but still said not to install while the CRITICAL score was unexplained); quarantined and scanned a public GitHub skills repo by HTTPS URL; and, for the secret mission, scanned all 20 skills in `anthropics/skills`, then read the source behind the worst five. Along the way it told me my script's report was too thin, so I rebuilt it to show the matched code and the worst single issue, and while reading the source it flagged one possible weakness the scanner had not reported.

The checks behind this are in [`docs/verification.txt`](docs/verification.txt).

## Skills & tools

NVIDIA SkillSpector, Supply-chain security, Claude Code skills, Headless permissions, Bash, Local LLM analysis (Ollama)

## What I built

- `.claude/skills/skillspector/`: `SKILL.md` and the bundled `scripts/audit.sh` (local path or HTTPS URL → quarantined clone with hooks off → one scan per skill → verdict, worst single issue, then rule id, file:line, matched text, why and fix). `AUDIT_LLM=1` adds SkillSpector's LLM analyzers through a local Ollama model.
- `fixtures/safe-skill`, `fixtures/risky-skill`: the controlled inputs (the risky one has a deliberate `exec()` sink and is never run). `CLAUDE.md`: the rules every session read (scan only through the skill, never run scanned code).
- `prompts/` and `docs/session-log.md`: my five prompts and the readable log of each live session (the skill being loaded, the script calls, refusals, replies). `docs/earlier-attempts.md` keeps the failed first tries.
- `docs/explained-review.md`, `docs/personal-audit-anatomy.md`, `docs/quarantine-scan.md`, `docs/quarantine-deepdive.md`: what Claude wrote in those sessions. `docs/skillspector-session.png` is real output rendered as an image (not a window screenshot).
- `docs/llm-scan-risky-skill.txt`: the risky fixture scanned with SkillSpector's LLM layer on, through a local Ollama model (`qwen2.5-coder:7b`): 7 issues and a score of 100, against 2 issues and 86 for the static-only scan.
- `tests/run.sh`: fixture assertions, refusal of non-HTTPS targets, a scan of the public `anthropics/skills` repo, and checks that the session evidence is present.

## How to run

```bash
uv tool install skillspector
bash tests/run.sh                                            # fixtures + secret mission (about 8 minutes)
bash scripts/audit.sh https://github.com/<owner>/<repo>      # vet any skills repo before installing
cp -r .claude/skills/skillspector ~/.claude/skills/          # then /skillspector <target> in Claude Code
```

## Verification

I ran the verification command on 2026-12-03. The full output is in [`docs/verification.txt`](docs/verification.txt).

```bash
bash tests/run.sh
```

## Notes

Headless Claude Code (`claude -p`) can't ask permission, and a skill's `allowed-tools` line and a project `settings.json` rule did not pre-approve the script in my runs. What worked was bundling the script inside the skill and passing a `--allowedTools` pattern for it; the failed tries are in `docs/earlier-attempts.md`. The scan of the public skills repo is a snapshot from the day I ran it; most flagged lines are documentation examples or scanner limits, as the deep-dive shows. The scanner's `CRITICAL` for a skill whose worst single issue is `HIGH` comes from the sheer number of HIGH findings. The LLM layer is slow on this CPU-only machine (about 7 minutes for one small skill with a 7B model), so I ran it once, on the risky fixture, and the other scans are static-only.

---

Original project: <https://nextwork.ai/projects/8f4a304d-7fdb-433a-83ca-da2e349c1478> · Part of my NextWork Learning portfolio ([hub](https://github.com/SFitz911/nextwork-portfolio)).
