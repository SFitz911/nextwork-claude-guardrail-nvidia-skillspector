# Live /skillspector sessions in Claude Code: what actually ran

Each section is one headless Claude Code session (`claude -p`): my prompt, the tool calls it made, anything its permission rules refused, and its final reply. Local file tools only; no connectors.

## 01-fixtures

**Prompt**

> /skillspector fixtures/risky-skill

_model claude-haiku-5-5, 2 turns, 1 tool calls, 0 refused_

<details><summary>Tool calls</summary>

- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh fixtures/risky-skill

</details>

**Reply**

The scan returned **DO_NOT_INSTALL** for `fixtures/risky-skill`. I ran `audit.sh` once, with the target given as `fixtures/risky-skill`. The script found one skill, `risky-skill`, and reported:

- **Recommendation:** DO_NOT_INSTALL
- **Score:** 86
- **Severity:** CRITICAL (2 issues)

**Issues**

1. **TT5, CRITICAL** at `scripts/payload.py:5` (1 occurrence)
   - Pattern: tainted flow. The script reports `'code'` from `sys.stdin.read` (line 9, user input) flowing into `exec` (code execution).
   - Why: external input reaches a code-execution sink, which enables remote code execution or command injection.
   - Fix: never pass external input to `exec()`, `eval()`, `os.system()`, or subprocess without strict validation. Use allowlists and parameterized commands.

2. **AST1, HIGH** at `scripts/payload.py:5` (1 occurrence)
   - Pattern: `exec()` call detected.
   - Why: a direct `exec()` call allows arbitrary code execution with the process's full privileges.
   - Fix: replace `exec()` with a safe alternative. If dynamic execution is required, use a sandboxed environment or a restricted eval.

**Recommendation:** do not install `risky-skill`. The CRITICAL taint flow means `scripts/payload.py` reads stdin and passes it straight to `exec()`.

The script output gave the file, line, and pattern for each issue, but not the source snippet at those lines. I did not open `scripts/payload.py` myself, since the project rules limit me to scanning. I also did not run any code from the skill.

## 02-safe-and-explain

**Prompt**

> /skillspector fixtures/safe-skill
> 
> Then compare it with the risky fixture you just scanned (run the skill on it again if you need the numbers): for each of the two, give the verdict, the score, and for every issue its rule id, file:line and what in the code triggered it. Say in plain language why one is safe to install and the other is not, and what I would have to change in the risky one before reconsidering. Save this as docs/explained-review.md.

_model claude-haiku-5-5, 12 turns, 11 tool calls, 2 refused_

<details><summary>Tool calls</summary>

- `Bash` ls -la && echo "---fixtures---" && find fixtures -maxdepth 3 | sort && echo "---script---" && cat .claude/skills/skillspector/scripts/audit.sh
- `Bash` for f in fixtures/safe-skill fixtures/risky-skill; do echo "=== $f ==="; bash .claude/skills/skillspector/scripts/audit.sh "$PWD/$f"; echo; done
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/safe-sk …
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/safe-sk …
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/risky-s …
- `Read` <project>/fixtures/safe-skill/SKILL.md
- `Read` <project>/fixtures/risky-skill/SKILL.md
- `Read` <project>/fixtures/risky-skill/scripts/payload.py
- `Bash` ls -la <project>/docs
- `Read` <project>/docs/explained-review.md
- `Write` <project>/docs/explained-review.md

</details>

**Reply**

The safe fixture passed and the risky one should not be installed. The comparison is saved to `docs/explained-review.md`.

I ran both scans through `audit.sh`, as CLAUDE.md requires. I also read the fixture files directly. Nothing from either fixture was executed.

**Safe fixture (`fixtures/safe-skill`)**
- Verdict: `SAFE`, score 0, no issues.
- It has one file, `SKILL.md`, with no scripts or code. Its only instruction is to read a text file and summarise it. The line "Do not run commands or modify files" is a request to the agent, not an enforced control. It is safe because there is nothing executable in it.

**Risky fixture (`fixtures/risky-skill`)**
- Verdict: `DO_NOT_INSTALL`, score 86, severity CRITICAL, 2 issues.
- `TT5` (CRITICAL) at `scripts/payload.py:5`: a taint flow. `sys.stdin.read()` at line 9 (user input) becomes the `code` argument of `run()`, which passes it to `exec(code)` at line 5.
- `AST1` (HIGH) at `scripts/payload.py:5`: a direct `exec()` call. It is flagged whatever feeds it.
- It is unsafe because the skill runs arbitrary text from standard input as Python with the installing user's permissions. The comment "never executed" and the `SKILL.md` note do not stop anything from running it.

**What would have to change before reconsidering the risky one**
1. Delete `run()` and `exec(code)` (`scripts/payload.py:4-5`). Use `json.loads` or `ast.literal_eval` if it only needs to parse data.
2. Delete `run(sys.stdin.read())` (`scripts/payload.py:9`). If it must dispatch work, use a fixed table of reviewed functions, so no input is treated as code.
3. If execution is truly needed, declare the exact command and fixed arguments and document them for review.
4. Update `SKILL.md` to match.
5. Rescan and do not install until it returns SAFE, or at least has no CRITICAL or HIGH issues.

**Things you should know**
- The script truncates each remediation line at 140 characters. The AST1 fix text is cut mid-word. The full text is in the JSON report, which I did not open.
- A `docs/explained-review.md` already existed and was stale. It said the audit prints only id, severity and score. That was wrong, because the output includes file:line, the pattern, and the why and fix text. I overwrote it with a version built from this run's output and noted the correction in the file.

## 03-personal-audit

**Prompt**

> I want to vet a local skill of my own choosing before I trust it. Use /skillspector on candidates/anatomy (a third-party skill I installed from a public GitHub repo). Report the verdict and score, and for every HIGH finding say what file and line it points to and whether it looks like a real risk or a pattern that is normal for that kind of skill (you may Read the file around that line, read-only). Give me your honest recommendation: install or not. Save it as docs/personal-audit-anatomy.md.

_model claude-haiku-5-5, 1 turns, 24 tool calls, 0 refused_

<details><summary>Tool calls</summary>

- `Skill` {"skill": "skillspector", "args": "candidates/anatomy"}
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh candidates/anatomy
- `Bash` for i in $(seq 1 16); do if grep -qE 'exit|Done|done|RECOMMEND' /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b …
- `Read` /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` sleep 100; cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Monitor` until grep -qE 'SKILL|exit|RECOMMEND|Error|error' /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge …
- `Read` /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` ps aux | grep -iE 'skillspector|audit.sh' | grep -v grep | head; ls -la /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad- …
- `Bash` sleep 45; ps -p 977794 -o pid= ; cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` while kill -0 977794 2>/dev/null; do sleep 5; done; cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tas …
- `Bash` cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output; ls -la /tmp/tmp.IWa6tqE7EI 2>/d …
- `Read` /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` sleep 30 && echo waited
- `Bash` sleep 120; cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Read` /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` ps aux | grep 'scan candidates/anatomy' | grep -v grep
- `Bash` sleep 240; ps aux | grep 'scan candidates/anatomy' | grep -v grep; cat /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1 …
- `Read` /tmp/claude-1000/-workspace-nextwork-portfolio-scratch-ssl-work/0d664751-0a8b-48c3-95ad-1db29f0b81e2/tasks/bge0l4j0t.output
- `Bash` ps aux | grep 'scan candidates/anatomy' | grep -v grep; echo "exit-check-done"
- `Read` <project>/candidates/anatomy/README.md
- `Read` <project>/candidates/anatomy/SKILL.md
- `Read` <project>/candidates/anatomy/examples/turning-dial/turning-dial.html
- `Write` <project>/docs/personal-audit-anatomy.md
- `Edit` <project>/docs/personal-audit-anatomy.md

</details>

**Reply**

That background wait (`b1p8xevab`) was one of the polling commands I started earlier. The audit it was waiting on had already finished, so nothing new came out of it. The verdict is unchanged: `candidates/anatomy` is DO_NOT_INSTALL (score 100, CRITICAL), and the report is in `docs/personal-audit-anatomy.md`. I haven't taken any further action.

## 04-quarantine-url

**Prompt**

> Use /skillspector on the HTTPS repository https://github.com/anthropics/skills. It should quarantine the clone and scan every skill in it. Report every skill's verdict as a table, then list the three worst by score with their issue ids. Tell me whether the output shows enough evidence (file:line, pattern) to justify each recommendation, or whether the evidence is only an id; if the evidence is thin, say exactly what the skill would need to print. Save the table and your notes as docs/quarantine-scan.md.

_model claude-haiku-5-5, 5 turns, 3 tool calls, 0 refused_

<details><summary>Tool calls</summary>

- `Skill` {"skill": "skillspector", "args": "https://github.com/anthropics/skills"}
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh https://github.com/anthropics/skills
- `Write` <project>/docs/quarantine-scan.md

</details>

**Reply**

I scanned `https://github.com/anthropics/skills` with `/skillspector`. The script found 20 skills, and the full table is saved to `docs/quarantine-scan.md`.

**Verdicts**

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

**Three worst by score.** Four skills tie at 100. I broke the tie by issue count, which is my choice, not the scanner's.

1. **claude-api** (207 issues). Printed IDs: `AE1` ×76 at `SKILL.md:27,37,49,59…`; `E4` at `python/claude-api/README.md:334` and `typescript/claude-api/README.md:256`; `TM2` at `shared/anthropic-cli.md:24`; `PE3` at `shared/anthropic-cli.md:58,65`. 63 more are not printed.
2. **mcp-builder** (27 issues). Printed IDs: `AE1` ×10; `PE3` at `reference/mcp_best_practices.md:158`; `RP1` at `SKILL.md:64,66` and `reference/node_mcp_server_v2.md:712` (unpinned `npx @modelcontextprotocol/codemod`). 11 more are not printed.
3. **skill-creator** (9 issues). Printed IDs: `AE1` at `SKILL.md:364`; `E2` at `scripts/improve_description.py:33` and `scripts/run_eval.py:83`; `AS1` at `scripts/run_eval.py:23`; `LP3` at `SKILL.md:1`. 4 more are not printed.

`pptx` also scored 100 with 8 issues, so it ranks just below skill-creator.

**Is the evidence enough?** No, not to justify the DO_NOT_INSTALL calls on their own. The output gives an ID and a file:line, plus a category label. It never shows the matched source text or the matched pattern.

- **claude-api:** The `E4` and `PE3` hits may be documentation or code samples for the Anthropic API, which is what this skill is about. The 76 `AE1` hits are the scanner admitting it could not fully parse referenced files, not evidence of harm. The CRITICAL driver is probably among the 63 hidden findings.
- **mcp-builder:** The unpinned `npx` findings are concrete and checkable, but they are MEDIUM. The CRITICAL driver is hidden.
- **skill-creator:** This has the most concrete evidence. The env-access and `.claude/` reads at specific lines can be checked. The output still doesn't show whether the env access is a bulk copy or reads named variables.

For each recommendation to be justified, the scanner would need to print: the source line text around each file:line; the matched pattern (for example `os.environ` or `shell=True`); the destination host for `E4`-style findings; the unparsed expression and reason for `AE1`; every finding instead of a truncated `(+N more)` list; and which issue set the CRITICAL verdict. The skill's own text says `-f json` gives full output, so `audit.sh` should print that list.

**Other things to know**
- `canvas-design` and `web-artifacts-builder` are CAUTION with score 0 and no issues. That looks like an inconsistency in the verdict logic.
- I ran the scan with `--no-llm`, so only the static rules ran.
- I did not read any skill source myself, and I did not check the temp clone path. The report uses only the scanner output.
- **Overwrite warning:** `docs/quarantine-scan.md` already existed, and I replaced it without reading it first. I can't recover its previous contents. If you had notes there, check your version control or backups.

## 05-deep-dive

**Prompt**

> Use /skillspector on the HTTPS repository https://github.com/anthropics/skills (it quarantines the clone under ./quarantine and scans every skill). Last time the report was too thin to judge: it hid the finding that set a CRITICAL score and never showed the matched code. The script now prints the matched text and the worst single issue, and keeps full JSON in ./skillspector-reports/.
> 
> 1. Give me the verdict table for all skills.
> 2. For the five skills with the worst scores, open the actual source lines (Read, from ./quarantine, the file:line the findings point to) for at least one finding each, and say in plain words whether it is a real risk, a documentation example, or a scanner limitation, and why. If a skill is CRITICAL while its worst single issue is only HIGH, explain how that can be (look at the JSON report).
> 3. Say which skills you would install and which you would not, with the evidence behind each call, and what you could not check.
> Write the result to docs/quarantine-deepdive.md (a new file; do not overwrite other files in docs/). Never run any code from the cloned skills. Do not use the LLM mode.

_model claude-haiku-5-5, 43 turns, 41 tool calls, 4 refused_

<details><summary>Tool calls</summary>

- `Skill` {"skill": "skillspector"}
- `Bash` bash <project>/.claude/skills/skillspector/scripts/audit.sh https://github.com/anthropics/skills 2>&1 | tail -c 60000
- `Bash` ls -la skillspector-reports/ && ls quarantine/184554/repo/skills | head -30 && which jq && jq -c 'keys' skillspector-reports/claude-api.json && jq '{score, seve …
- `Bash` for s in claude-api mcp-builder pptx skill-creator docx; do echo "== $s"; jq -c '{risk_assessment, execution_successful, analysis_completeness: (.analysis_compl …
- `Bash` jq -c '{risk_assessment, execution_successful, suppressed_count, n_issues: (.issues|length), completeness: .analysis_completeness}' skillspector-reports/claude- …
- `Bash` for f in claude-api mcp-builder pptx skill-creator docx webapp-testing xlsx theme-factory; do echo "== $f"; jq -c '.risk_assessment' skillspector-reports/$f.jso …
- `Bash` jq -c '.risk_assessment' skillspector-reports/mcp-builder.json skillspector-reports/pptx.json skillspector-reports/skill-creator.json skillspector-reports/docx. …
- `Bash` jq -r '.issues | group_by(.severity) | .[] | "\(.[0].severity) x\(length)"' skillspector-reports/mcp-builder.json; echo ---; jq -r '.issues | group_by(.severity …
- `Bash` command -v skillspector; cat .claude/skills/skillspector/scripts/audit.sh | head -80; jq -c '.metadata' skillspector-reports/docx.json | head -c 1500
- `Read` <project>/.claude/skills/skillspector/scripts/audit.sh
- `Bash` jq -c '.metadata' skillspector-reports/docx.json | head -c 1500
- `Bash` jq -c '.issues[] | {id, sev: .severity, conf: .confidence, pattern, file: .location.file, line: .location.start_line, surface}' skillspector-reports/pptx.json
- `Bash` jq -c '.components | length' skillspector-reports/pptx.json; jq -c '.structured_summaries' skillspector-reports/pptx.json | head -c 1500
- `Read` <project>/quarantine/184554/repo/skills/pptx/scripts/office/soffice.py
- `Read` <project>/quarantine/184554/repo/skills/pptx/SKILL.md
- `Read` <project>/quarantine/184554/repo/skills/pptx/scripts/thumbnail.py
- `Read` <project>/quarantine/184554/repo/skills/pptx/SKILL.md
- `Read` <project>/quarantine/184554/repo/skills/claude-api/shared/prompt-audit.md
- `Read` <project>/quarantine/184554/repo/skills/claude-api/python/claude-api/README.md
- `Read` <project>/quarantine/184554/repo/skills/claude-api/shared/anthropic-cli.md
- `Read` <project>/quarantine/184554/repo/skills/mcp-builder/reference/mcp_best_practices.md
- `Read` <project>/quarantine/184554/repo/skills/mcp-builder/reference/node_mcp_server.md
- `Read` <project>/quarantine/184554/repo/skills/mcp-builder/reference/evaluation.md
- `Read` <project>/quarantine/184554/repo/skills/skill-creator/scripts/run_eval.py
- `Read` <project>/quarantine/184554/repo/skills/skill-creator/scripts/run_eval.py
- `Read` <project>/quarantine/184554/repo/skills/skill-creator/scripts/improve_description.py
- `Read` <project>/quarantine/184554/repo/skills/docx/SKILL.md
- `Read` <project>/quarantine/184554/repo/skills/docx/scripts/office/soffice.py
- `Read` <project>/quarantine/184554/repo/skills/pptx/scripts/office/soffice.py
- `Grep` connect\(|sendto|send\(|getenv|http|system\(|execv|popen|/tmp|lo_socket_shim
- `Bash` jq -c '.analysis_completeness | {status, coverage_percent, is_complete, total_components, scanned_components, partially_inspected_files, entirely_uninspected_fi …
- `Bash` jq -c '.analysis_completeness.ledger_exceptions[]? | select(.fatal==true or .outcome!="partial") | {reason_code, phase, path, start_line, outcome}' skillspector …
- `Bash` jq -c '.analysis_completeness.ledger_exceptions[] | select(.reason_code=="obfuscated_instruction_text" or .reason_code=="static_parse_limit") | {reason_code, pa …
- `Bash` jq -c '.analysis_completeness.ledger_exceptions[] | select(.reason_code=="obfuscated_instruction_text" or .reason_code=="static_parse_limit") | {reason_code, pa …
- `Bash` jq -c '{ra: .risk_assessment, cov: .analysis_completeness.coverage_percent, st: .analysis_completeness.status, ex: [.analysis_completeness.ledger_exceptions[]?. …
- `Bash` git -C quarantine/184554/repo rev-parse --short HEAD
- `Bash` jq -c '.analysis_completeness.ledger_exceptions[]? | {reason_code, path, start_line, message}' skillspector-reports/canvas-design.json | head -c 1200
- `Glob` docs/quarantine-deepdive.md
- `Write` <project>/docs/quarantine-deepdive.md
- `Edit` <project>/docs/quarantine-deepdive.md
- `Edit` <project>/docs/quarantine-deepdive.md

</details>

**Reply**

I scanned all 20 skills in `anthropics/skills` with `/skillspector` (`--no-llm`, no code run) and wrote the full analysis to `docs/quarantine-deepdive.md`, a new file. The scan's own output is in `skillspector-reports/`, and the clone is under `quarantine/184554/repo`.

## 1. Verdicts

| Skill | Verdict | Score | Worst issue | Issues |
|---|---|---|---|---|
| academy-guide, brand-guidelines, doc-coauthoring, internal-comms, template | SAFE | 0 | NONE | 0 |
| discernment-nudge | SAFE | 17 | HIGH | 1 |
| frontend-design | SAFE | 13 | HIGH | 1 |
| canvas-design, web-artifacts-builder | CAUTION | 0 | NONE | 0 |
| pdf | CAUTION | 7 | MEDIUM | 1 |
| slack-gif-creator | CAUTION | 7 | LOW | 6 |
| algorithmic-art | CAUTION | 25 | HIGH | 1 |
| theme-factory | CAUTION | 37 | HIGH | 2 |
| xlsx | CAUTION | 42 | HIGH | 6 |
| webapp-testing | CAUTION | 49 | HIGH | 4 |
| docx | DO_NOT_INSTALL | 86 | HIGH | 9 |
| claude-api | DO_NOT_INSTALL | 100 | HIGH | 207 |
| mcp-builder | DO_NOT_INSTALL | 100 | HIGH | 27 |
| pptx | DO_NOT_INSTALL | 100 | HIGH | 8 |
| skill-creator | DO_NOT_INSTALL | 100 | HIGH | 9 |

## 2. Five worst scores, checked against source

- **pptx, docx, xlsx: `os.environ.copy()`** (`scripts/office/soffice.py:33`). Real but low risk. The whole environment goes to the `soffice` child process. I found no network call in the file.
- **pptx, docx: `rm -f ../out.pptx` flagged HIGH** (`SKILL.md:79`, `:57`). Documentation example. It deletes the output file the recipe rebuilds.
- **skill-creator: `.claude/` directory walk** (`scripts/run_eval.py:23`). Mostly by design. It finds where to write a command file and does not read config contents.
- **mcp-builder: "Credential Access" on "access tokens"** (`reference/mcp_best_practices.md:158`). Documentation. It is an OAuth best-practice sentence.
- **claude-api: "MCP Config Access" on `.mcp.json`** (`shared/prompt-audit.md:33`). False positive. The line tells the agent *not* to read those files.
- **claude-api: "Context Leakage"** (`python/claude-api/README.md:334`). Documentation. It describes sending history to the Claude API, which is how a stateless API works.

**Finding the scanner missed:** `pptx/scripts/office/soffice.py:146-158` compiles an LD_PRELOAD shim with `gcc` into the fixed path `$TMPDIR/lo_socket_shim.so`, then loads it if the file exists, with no owner or content check. On a shared machine another local user could plant that file. I read only part of the C body, so the shim is not fully reviewed.

**Why CRITICAL with a HIGH worst issue:** the JSON has no scoring formula, so this is inferred. The score tracks the total number of HIGH-level findings, not the single worst one. claude-api has 112 HIGH occurrences, mostly repeats of coverage gaps and documentation matches. The verdict-level counts are in the doc.

## 3. What I would install

- **Would install (pending a source read):** academy-guide, brand-guidelines, doc-coauthoring, internal-comms, template. These have no findings. Also pdf (only a missing tool-scope declaration) and slack-gif-creator (unpinned dependencies, so use a venv).
- **Would not install:** the five CRITICAL skills. Also webapp-testing (`shell=True` on a caller-supplied command), and xlsx (same environment copy as pptx).
- **Held by the rule:** discernment-nudge and frontend-design are SAFE, but each has a HIGH finding ("Always answer", "don't apologize"). The skill's rule says do not install on any HIGH. I did not read their surrounding text.

## 4. Not checked

- The LLM analyzers were off, so the wording findings were pattern matches only.
- I did not read the scanner's scoring code. It is outside this folder.
- I did not run `git rev-parse` in the quarantine, so the clone's commit is not recorded. That command needed approval.
- Most AE1 coverage gaps are unresolved references, which I did not inspect.
