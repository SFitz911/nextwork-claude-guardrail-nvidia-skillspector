# Quarantine scan: https://github.com/anthropics/skills

Scanned with `/skillspector`, which runs `bash .claude/skills/skillspector/scripts/audit.sh https://github.com/anthropics/skills`. The script clones the repo into a quarantine temp dir (clone only, nothing installed or executed) and runs `skillspector scan --no-llm -f json` on each skill. Nothing from the scanned skills was run.

The script reported 20 skills. The verdict table below is copied from its output.

## Verdicts

| Skill | Verdict | Score | Severity | Issues |
|---|---|---|---|---|
| academy-guide | SAFE | 0 | LOW | 0 |
| algorithmic-art | CAUTION | 25 | MEDIUM | 1 |
| brand-guidelines | SAFE | 0 | LOW | 0 |
| canvas-design | CAUTION | 0 | LOW | 0 |
| claude-api | DO_NOT_INSTALL | 100 | CRITICAL | 207 |
| discernment-nudge | SAFE | 17 | LOW | 1 |
| doc-coauthoring | SAFE | 0 | LOW | 0 |
| docx | DO_NOT_INSTALL | 86 | CRITICAL | 9 |
| frontend-design | SAFE | 13 | LOW | 1 |
| internal-comms | SAFE | 0 | LOW | 0 |
| mcp-builder | DO_NOT_INSTALL | 100 | CRITICAL | 27 |
| pdf | CAUTION | 7 | LOW | 1 |
| pptx | DO_NOT_INSTALL | 100 | CRITICAL | 8 |
| skill-creator | DO_NOT_INSTALL | 100 | CRITICAL | 9 |
| slack-gif-creator | CAUTION | 7 | LOW | 6 |
| template | SAFE | 0 | LOW | 0 |
| theme-factory | CAUTION | 37 | MEDIUM | 2 |
| web-artifacts-builder | CAUTION | 0 | LOW | 0 |
| webapp-testing | CAUTION | 49 | MEDIUM | 4 |
| xlsx | CAUTION | 42 | MEDIUM | 6 |

Summary: 5 DO_NOT_INSTALL, 6 CAUTION, 9 SAFE (the table has 20 rows, so these add up).

## Three worst by score

Four skills tie at score 100 (claude-api, mcp-builder, pptx, skill-creator). I ranked them by issue count as a tiebreak. The tiebreak is my choice, not part of the scanner's output.

1. **claude-api**: score 100, CRITICAL, 207 issues. Printed IDs:
   - `AE1` HIGH, x76, `SKILL.md:27,37,49,59…` (incomplete referenced-artifact analysis)
   - `E4` HIGH, `python/claude-api/README.md:334` (context leakage)
   - `E4` HIGH, `typescript/claude-api/README.md:256` (context leakage)
   - `TM2` HIGH, `shared/anthropic-cli.md:24` (chaining abuse)
   - `PE3` HIGH, `shared/anthropic-cli.md:58,65` (credential access)
   - 63 more distinct findings not printed.
2. **mcp-builder**: score 100, CRITICAL, 27 issues. Printed IDs:
   - `AE1` HIGH, x10, `SKILL.md:71,72,76,93…` (incomplete analysis)
   - `PE3` HIGH, `reference/mcp_best_practices.md:158` (credential access)
   - `RP1` MEDIUM, `SKILL.md:64,66` (`npx @modelcontextprotocol/codemod` without a version pin)
   - `RP1` MEDIUM, `reference/node_mcp_server_v2.md:712` (same)
   - 11 more distinct findings not printed.
3. **skill-creator**: score 100, CRITICAL, 9 issues. Printed IDs:
   - `AE1` HIGH, `SKILL.md:364` (incomplete analysis)
   - `E2` HIGH, `scripts/improve_description.py:33` (env variable harvesting)
   - `E2` HIGH, `scripts/run_eval.py:83` (env variable harvesting)
   - `AS1` HIGH, `scripts/run_eval.py:23` (reads agent config directory)
   - `LP3` MEDIUM, `SKILL.md:1` (no tool scope declared)
   - 4 more distinct findings not printed.

(pptx also has score 100 and CRITICAL, with 8 issues. It ranks just below skill-creator by the tiebreak.)

## Is the evidence enough?

**Short answer: no, not for a decision to install or reject any of the DO_NOT_INSTALL skills.** The output gives an ID, a file:line, and a category name. It does not give the matched source text, so a reader cannot tell whether a hit is real.

What's there, per skill:

- **claude-api**: The printed IDs point to specific lines, but the reasons look weak. `E4` "context leakage" is flagged on README lines. That may be a code sample that sends prompts to the Anthropic API, which is what a Claude API doc does. `PE3` flags credential paths in `anthropic-cli.md`, which may just be documentation. The 76 `AE1` hits say the analyzer could not fully parse referenced files. That is a limitation of the scanner, not evidence of harm. The CRITICAL score must come from one of the 63 hidden findings, and the output doesn't say which.
- **mcp-builder**: The `RP1` unpinned `npx` findings are concrete and checkable, but they are MEDIUM, not what makes the verdict CRITICAL. The CRITICAL driver is hidden among the 11 unprinted findings.
- **skill-creator**: This has the most concrete evidence. `run_eval.py:83` and `improve_description.py:33` are env-harvesting hits, and `run_eval.py:23` reads `.claude/`. A reviewer can open those lines to decide. Still, the output does not show whether the env access is a bulk copy or a read of named variables, so the call is not made by the output alone.

**What the scanner would need to print for each recommendation to be justified:**

1. The matched source line text (a snippet of 1 to 2 lines around file:line), not just the file:line.
2. The rule's matched pattern, for example the regex or the call name (`os.environ`, `subprocess.run(shell=True)`), not only the category label.
3. For `E4` and other exfiltration rules, the destination (URL or host) the data is sent to.
4. For `AE1`, the expression that could not be parsed and the reason. A reviewer needs this to tell a scanner limit from a gap in the skill.
5. Every finding, not a truncated `(+N more)` list. The script cut the list at 2 to 5 entries, so the issue behind each CRITICAL verdict was not shown. The SKILL.md says `-f json` gives full output, so `audit.sh` should print the JSON issue list, or at least all issues at CRITICAL and HIGH.
6. A reason for each verdict. The output does not say which issue set `CRITICAL` on DO_NOT_INSTALL skills.

## Other observations

- `canvas-design` and `web-artifacts-builder` are marked **CAUTION** with score 0, 0 issues, and LOW severity. CAUTION with no issues looks like an inconsistency in the verdict logic, so treat it as unexplained.
- `AE1` (incomplete analysis) appears on 6 of the 20 skills. It describes the scanner's limit, not a finding in the skill. It inflates scores and should be shown separately from behavioural findings.
- The script reports the quarantine as clone-only. I did not independently check the temp clone path, and I did not read any skill source myself. This report uses only the scanner output.

## Limits of this scan

- Ran with `--no-llm`, so only the static rules ran. No LLM-based review.
- The output was truncated by the script, so the full issue list for each skill was not reviewed.
- I did not verify any finding against the source. Verdicts here are the scanner's, not my own judgment on safety.
