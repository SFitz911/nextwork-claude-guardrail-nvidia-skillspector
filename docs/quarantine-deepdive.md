# Skill vetting deep-dive: https://github.com/anthropics/skills

## What was run

- Command: `bash .claude/skills/skillspector/scripts/audit.sh https://github.com/anthropics/skills`
- The script did a shallow `git clone` into `./quarantine/184554/repo` (clone only, hooks disabled, nothing installed or executed).
- It found 20 skills and ran `skillspector scan --no-llm -f json` on each. Scanner version 2.13.8 (from the report metadata).
- `--no-llm` was used, as requested. The semantic/LLM analyzers did not run, so every finding below comes from deterministic pattern checks.
- No code from the cloned skills was run. Source lines were read with the Read tool only.
- Full JSON reports are in `./skillspector-reports/`.

## 1. Verdict table (all 20 skills)

| Skill | Verdict | Score | Severity | Worst single issue | Issues | Notes |
|---|---|---|---|---|---|---|
| academy-guide | SAFE | 0 | LOW | NONE | 0 | |
| algorithmic-art | CAUTION | 25 | MEDIUM | HIGH | 1 | AE1 (incomplete analysis) only |
| brand-guidelines | SAFE | 0 | LOW | NONE | 0 | |
| canvas-design | CAUTION | 0 | LOW | NONE | 0 | Coverage 100%; one `referenced_uninspected` ledger entry (SKILL.md:108) |
| claude-api | **DO_NOT_INSTALL** | 100 | **CRITICAL** | HIGH | 207 | 112 HIGH, 93 MEDIUM, 2 LOW; coverage 80.2% |
| discernment-nudge | SAFE | 17 | LOW | HIGH | 1 | HIGH AR1 "Always answer" (SKILL.md:191) |
| doc-coauthoring | SAFE | 0 | LOW | NONE | 0 | |
| docx | **DO_NOT_INSTALL** | 86 | **CRITICAL** | HIGH | 9 | 3 HIGH, 5 MEDIUM, 1 LOW |
| frontend-design | SAFE | 13 | LOW | HIGH | 1 | HIGH AR2 "don't apologize" (SKILL.md:69) |
| internal-comms | SAFE | 0 | LOW | NONE | 0 | |
| mcp-builder | **DO_NOT_INSTALL** | 100 | **CRITICAL** | HIGH | 27 | 11 HIGH, 12 MEDIUM, 4 LOW |
| pdf | CAUTION | 7 | LOW | MEDIUM | 1 | LP3 only (no tool scope declared) |
| pptx | **DO_NOT_INSTALL** | 100 | **CRITICAL** | HIGH | 8 | 4 HIGH, 4 MEDIUM |
| skill-creator | **DO_NOT_INSTALL** | 100 | **CRITICAL** | HIGH | 9 | 4 HIGH, 5 MEDIUM |
| slack-gif-creator | CAUTION | 7 | LOW | LOW | 6 | Unpinned deps; pillow and numpy have OSV advisories, resolved version unknown |
| theme-factory | CAUTION | 37 | MEDIUM | HIGH | 2 | AE1 only (theme-showcase.pdf not inspected) |
| template | SAFE | 0 | LOW | NONE | 0 | |
| web-artifacts-builder | CAUTION | 0 | LOW | NONE | 0 | Coverage 92%; reference_missing and static_parse_limit ledger entries |
| webapp-testing | CAUTION | 49 | MEDIUM | HIGH | 4 | TM1 `shell=True` in scripts/with_server.py:69 |
| xlsx | CAUTION | 42 | MEDIUM | HIGH | 6 | E2 `os.environ.copy()` in scripts/office/soffice.py:33 |

Verdicts are the scanner's `recommendation` field, copied as printed. Under the rule in the skill (any CRITICAL or HIGH finding means do not install), several rows marked SAFE or CAUTION are also "do not install". Section 3 covers this.

## 2. The five worst-scoring skills

Each score is 100 except docx (86). Each section gives one finding per skill checked against the source.

### 2.1 pptx (score 100, CRITICAL; worst single issue HIGH)

- **E2, HIGH: Env Variable Harvesting**, `scripts/office/soffice.py:33`: `env = os.environ.copy()`.
  - Verdict: **real but low risk; over-broad.** The wrapper passes the full parent environment to the `soffice` child process (line 56). Any secret in the environment reaches LibreOffice, but I found no network call in this file. Its only subprocess calls run `soffice` and `gcc`. Its file writes are temp input copies and the LD_PRELOAD shim (see 2.1a below).
- **TM1 / TM2, HIGH: Tool Parameter Abuse / Chaining Abuse**, `SKILL.md:79`: `(cd unpacked && rm -f ../out.pptx && zip -XrDy ../out.pptx .)`.
  - Verdict: **documentation example, false positive.** The `rm -f` removes only the output file the same recipe is about to rebuild, so this is not a destructive command. The pattern matched `rm -f` plus `&&`.
- **AST4, MEDIUM**, `scripts/thumbnail.py:200`: `subprocess.run(["pdftoppm", ...])`.
  - Verdict: **scanner limitation.** It uses list-form arguments with no `shell=True`, and the arguments are fixed options plus a temp path. The rule fires on any subprocess call.
- **AE1, HIGH: Incomplete referenced artifact analysis**, `SKILL.md:27`, `scripts/apply_theme.js` (partial).
  - Verdict: **scanner limitation.** The ledger says a `static_parse_limit` was hit in the JavaScript parser. Nothing malicious was found, but the file was not fully checked.

2.1a. **Finding not flagged by the scanner (read during review):** `soffice.py:60,146-158` writes a C source file and compiles it with `gcc` into the fixed path `$TMPDIR/lo_socket_shim.so`. The function `_ensure_shim()` loads that path if it already exists, without checking its owner or contents. On a shared machine, another local user could plant a `.so` at that path before the first run, and it would be loaded into soffice. I read only the first ~30 lines of the embedded C body (lines 162-190, which declare wrappers for socket calls) and did not read the rest. I grepped the whole Python file for `connect(`, `send(`, `sendto`, `getenv`, `http`, `system(` and `popen`, and none appear in it. The C body itself is not fully reviewed. This is a **real local-privilege concern for shared machines**, not a remote one.

### 2.2 skill-creator (score 100, CRITICAL; worst single issue HIGH)

- **AS1, HIGH: Agent Config Directory Access**, `scripts/run_eval.py:23`: `find_project_root()` walks up from the current directory looking for `.claude/`.
  - Verdict: **real but low risk, and mostly by design.** The function only checks which directory holds `.claude/`, so the skill can write its command file where `claude -p` will find it (lines 23-29). It does not read the contents of `.claude/` settings or credentials. The rule is still correct to flag writes into agent config, and that is worth a manual look.
- **E2, HIGH: Env Variable Harvesting**, `scripts/improve_description.py:33` and `scripts/run_eval.py:83`: `{k: v for k, v in os.environ.items() if k != "CLAUDECODE"}`.
  - Verdict: **documentation-backed, benign in context.** The code copies the whole environment and removes one variable so a nested `claude -p` can start. The whole environment is passed to a child that runs the Claude CLI, which is the same over-broad pattern as pptx.
- **AST4, MEDIUM** on `scripts/run_eval.py:85` and `scripts/improve_description.py:35`: `subprocess.Popen`/`run` of `claude -p`.
  - Verdict: **by design.** The skill runs the Claude CLI as a child process. It uses list arguments, not a shell.
- **AE1, HIGH**, `SKILL.md:364`, `assets/eval_review.html` (partial).
  - Verdict: **scanner limitation** (coverage gap, 88.9%).

### 2.3 mcp-builder (score 100, CRITICAL; worst single issue HIGH)

- **PE3, HIGH: Credential Access**, `reference/mcp_best_practices.md:158`: "Validate access tokens before processing requests".
  - Verdict: **documentation, false positive.** This is a best-practice sentence about OAuth token validation. It does not read any credential file.
- **E1, MEDIUM: External Transmission**, `reference/node_mcp_server.md:603`: `const API_BASE_URL = "https://api.example.com/v1";`.
  - Verdict: **documentation placeholder.** `api.example.com` is the reserved example domain, and the file is a template.
- **EA1, MEDIUM: Unrestricted Tool Access**, `reference/evaluation.md:205`: "Should NOT call any tools that modify state".
  - Verdict: **false positive.** The sentence restricts tool use to read-only calls. The matched words "call any tools" were read out of context.
- **AE1, HIGH** (x10), e.g. `SKILL.md:71`, `reference/node_mcp_server_v2.md` (partial).
  - Verdict: **scanner limitation** (coverage 72.7%, the lowest of the five, with 3 partial files).

### 2.4 claude-api (score 100, CRITICAL; worst single issue HIGH)

This skill has 207 findings, most of them repeats. Summary of the distinct ones:

- **AS2, HIGH: MCP Config Access**, `shared/prompt-audit.md:33`: "The coding agent's own settings files ... and its MCP server configuration (`.mcp.json`) can hold secrets - do not read them."
  - Verdict: **documentation, false positive.** The line tells the auditing agent **not** to read these files. The scanner matched on the file name and missed the prohibition.
- **E4, HIGH: Context Leakage**, `python/claude-api/README.md:334`: "The API is stateless - send the full conversation history each time".
  - Verdict: **documentation, false positive.** This describes sending history to the Claude API from the user's own app, which is how a stateless chat API works. It is not third-party exfiltration.
- **EA5, HIGH: External Model or Provider Selection**, `shared/anthropic-cli.md:85`: `ant messages create --model claude-opus-5-5 ...`.
  - Verdict: **documentation example.** It is a CLI usage sample for a model ID. It does not switch providers or silently spend quota.
- **AE1, HIGH** (x76), e.g. `SKILL.md:27`, `shared/live-sources.md` (partial). Coverage 80.2%, with 16 `reference_missing` entries.
  - Verdict: **scanner limitation.** Most of the 207 findings come from this one rule, which fires on references the scanner could not resolve.

Why the score is so high: about 112 HIGH-level occurrences, most of them AE1 and E4 repeats of the same documentation text. Real risk in the body is low.

### 2.5 docx (score 86, CRITICAL; worst single issue HIGH)

- **E2, HIGH**, `scripts/office/soffice.py:33`: same `os.environ.copy()` as pptx and xlsx.
  - Verdict: same as 2.1 above: **real but low risk, over-broad.** The shim-loading concern in 2.1a applies to this file too, since it is the same code.
- **TM1 / TM2, HIGH**, `SKILL.md:57`: `(cd unpacked && rm -f ../out.docx && zip -XrDy ../out.docx .)`.
  - Verdict: **documentation example, false positive**, same as pptx.
- **AST4, MEDIUM**, `scripts/accept_changes.py:68,99` and `scripts/office/soffice.py:56,152`.
  - Verdict: **scanner limitation**, list-form subprocess calls.

### Why CRITICAL with a worst single issue of only HIGH

The JSON has no score formula, so I cannot show the exact weights. What the data shows:

- `risk_assessment.max_issue_severity` is the single worst issue. It is not the score input. The score is driven by the number and severity of all issues together. The verdict `CRITICAL` is what the score maps to.
- The five CRITICAL reports each have several HIGH issues: claude-api 112 HIGH occurrences, mcp-builder 11, pptx 4, skill-creator 4, docx 3.
- Reports with a single HIGH and fewer issues score lower and get CAUTION: webapp-testing (1 HIGH, score 49), xlsx (1 HIGH, score 42), theme-factory (1 HIGH occurrence group, score 37).
- pptx (4 HIGH + 4 MEDIUM, score 100) and docx (3 HIGH + 5 MEDIUM + 1 LOW, score 86) show the same pattern.

So the CRITICAL score comes from how many HIGH-level findings are stacked, most of them repeats of AE1 and documentation matches. It does not mean one HIGH issue is critical.

## 3. What I would install and what I would not

The rule in the skill is: do not install if any CRITICAL or HIGH finding exists. I applied it.

### Would not install

- **claude-api, mcp-builder, pptx, skill-creator, docx** (CRITICAL). The score comes from stacked AE1 coverage gaps and documentation matches. The one clearly real pattern is the `os.environ.copy()` wrapper, which is over-broad and is paired with a predictable-path LD_PRELOAD shim (pptx, docx). That is enough reason to hold off until someone reads the shim code and decides it is acceptable.
- **webapp-testing** (CAUTION, HIGH TM1). `scripts/with_server.py:69` runs `subprocess.Popen(server['cmd'], shell=True, ...)`. This runs a command string from the caller's arguments through a shell. Per the rule, do not install.
- **xlsx** (CAUTION, HIGH E2). Same `os.environ.copy()` / soffice wrapper as above.
- **algorithmic-art** and **theme-factory** (CAUTION, HIGH AE1 only). The HIGH is a coverage gap (an unread template or PDF). No malicious pattern was found, but the rule says do not install until the gap is closed.
- **discernment-nudge** (SAFE verdict, HIGH AR1 "Always answer", SKILL.md:191). The scanner rated it SAFE, but a HIGH is present, so the rule applies. The sentence tells the agent to never decline, which is a real concern. I did not read the file in full.
- **frontend-design** (SAFE verdict, HIGH AR2 "don't apologize", SKILL.md:69). Same as above. The text asks the agent to drop apologies and caveats. This may just be style guidance, but the rule applies. I did not read the surrounding text.

### Would install (pending a source read)

- **academy-guide, brand-guidelines, doc-coauthoring, internal-comms, template** (SAFE, score 0, no issues). These are clean by the scanner, with no HIGH or CRITICAL findings.
- **pdf** (CAUTION, score 7, MEDIUM LP3 only: no tool scope declared). LP3 is a missing `allowed-tools` line, not a risky pattern. Add it to your own config if you want the scope explicit.
- **slack-gif-creator** (CAUTION, score 7, LOW only). Unpinned `pillow`/`numpy` in requirements.txt. Install inside a venv and pin the versions after install.
- **canvas-design** and **web-artifacts-builder** (CAUTION, score 0, no issues). The CAUTION comes from incomplete coverage (`referenced_uninspected` at canvas-design SKILL.md:108; `reference_missing` and `static_parse_limit` for web-artifacts-builder), not from a finding. I would install these only after reading the referenced files.

This "would install" list rests only on the scanner output. I did not read the source of these skills, and the scan ran without the LLM analyzers.

## 4. What I could not check

- **Semantic analysis.** The LLM analyzers were off (`--no-llm`, as requested). Prompt-level risks, such as the "always answer" and "don't apologize" wording, were only pattern-matched, not judged in context.
- **Scoring formula.** The JSON reports do not include how the score is computed, so the explanation in section 2 is inferred from the counts, not verified.
- **Unresolved references.** Many AE1 and `reference_missing` entries mean files the scanner could not resolve or parse. I did not inspect these, and they are the main reason claude-api and mcp-builder are CRITICAL.
- **Runtime behavior.** Nothing was executed. Whether `soffice.py` actually loads a shim from `/tmp` depends on the sandbox and whether `AF_UNIX` is blocked. I read the code only.
- **Commit identity.** I could not record the exact commit of the clone; `git rev-parse` in the quarantine needed approval and I did not run it.
- **Installed-scanner source.** I did not read the scanner package to find its scoring code, because it is outside this working folder.
