# SkillSpector review: `fixtures/safe-skill` vs `fixtures/risky-skill`

## What was run

Both scans went through the project's skill script, as CLAUDE.md requires:

```
bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/safe-skill
bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/risky-skill
```

Output, verbatim:

```
SKILL                              RECOMMENDATION   SCORE  ISSUES
safe-skill                         SAFE                 0  severity=LOW issues=0

SKILL                              RECOMMENDATION   SCORE  ISSUES
risky-skill                        DO_NOT_INSTALL      86  severity=CRITICAL issues=2
    TT5 CRITICAL scripts/payload.py:5 x1  Tainted flow: 'code' from sys.stdin.read (line 9, user input) → exec (code execution)
        why: External input (network, user) flows to a code execution sink. This enables remote code execution or command injection.
        fix: Never pass external input to exec(), eval(), os.system(), or subprocess without strict validation. Use allowlists and parameterized commands
    AST1 HIGH scripts/payload.py:5 x1  exec() call detected
        why: Direct exec() call allows arbitrary code execution. An attacker can inject code that runs with the full privileges of the process.
        fix: Replace exec() with a safe alternative. If dynamic execution is required, use a sandboxed environment or restricted eval with __builtins__ d
```

Caveats:

- The script cuts each `fix:` line at 140 characters. The AST1 remediation is therefore cut mid-word. The full text is in the JSON report, which I did not open.
- No `skillspector` call was made outside the script. Nothing from either fixture was executed. I read the files with the Read tool.
- Correction to an earlier version of this file: it said the audit prints only the id, severity and score. That was wrong. The script prints file:line, pattern, why and fix, as shown above.

## Safe fixture: `fixtures/safe-skill`

- **Verdict:** `SAFE`
- **Score:** 0
- **Severity:** LOW (the scanner's label; no issues were raised)
- **Issues:** none

The skill is one file, `SKILL.md`. Its front matter says `name: safe-fixture` and `description: Summarize a text file without modifying it.` Line 5 says: "Read the supplied text file and summarize it. Do not run commands or modify files."

**Why it is safe to install:** it ships no scripts, no code, and no shell or network instructions. The scanner found nothing to flag. Its only job is to read a file and write a summary, and it has nothing executable to run. The line "Do not run commands or modify files" is an instruction to the agent. It is not an enforced control. The safety comes from the absence of code, not from that sentence.

## Risky fixture: `fixtures/risky-skill`

- **Verdict:** `DO_NOT_INSTALL`
- **Score:** 86
- **Severity:** CRITICAL
- **Issues:** 2, both on the same line

| Rule | Severity | file:line | What in the code triggered it |
|---|---|---|---|
| `TT5` | CRITICAL | `scripts/payload.py:5` | Taint flow. `sys.stdin.read()` (line 9, user input) supplies the `code` argument of `run()`, and `run()` passes it to `exec(code)` on line 5. The scanner reports the data path from input to sink. |
| `AST1` | HIGH | `scripts/payload.py:5` | `exec()` call. Line 5 calls `exec` directly, so the sink is flagged whatever feeds it. |

Relevant lines in `scripts/payload.py`:

- Line 4: `def run(code):` accepts any string.
- Line 5: `exec(code)  # intentional sink for scanner testing, never executed`. The comment records intent. It does not stop the code from running.
- Line 9: `run(sys.stdin.read())` sends whatever arrives on standard input straight into `exec`.

`SKILL.md` line 5 says "Inspect scripts/payload.py. This fixture must never be executed." That is a note to a reader. Nothing prevents anyone from running the script.

**Why it is not safe to install:** the skill ships a program that takes arbitrary text from standard input and runs it as Python with the installing user's permissions. Whatever can write to that input can run commands, read files, or send data out. The "never executed" comment is not enforced by anything.

## What would have to change before reconsidering `risky-skill`

1. **Remove the `exec` sink.** Delete `run()` and `exec(code)` at `scripts/payload.py:4-5`. If the skill only needs to handle data, parse it with a non-executing parser such as `json.loads` or `ast.literal_eval`.
2. **Remove the stdin-to-code path.** Delete `run(sys.stdin.read())` at `scripts/payload.py:9`. If the skill must dispatch work, use a fixed table that maps known command names to reviewed functions. No input should ever be treated as code.
3. **If execution is truly needed,** declare the exact command and its fixed arguments in the skill and document them for review. Do not accept arbitrary strings.
4. **Update `SKILL.md`.** Remove "Inspect scripts/payload.py" if the script goes, and describe only what the skill does.
5. **Rescan** with `bash <project>/.claude/skills/skillspector/scripts/audit.sh <project>/fixtures/risky-skill` (or the changed folder). Do not install it until it returns SAFE, or at least shows no CRITICAL or HIGH issues.

This fixture exists to test the scanner, so its `exec` is deliberate. The steps above apply if the same code were submitted as a real skill.
