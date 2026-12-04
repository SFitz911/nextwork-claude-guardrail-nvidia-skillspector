# Personal skill audit: `anatomy`

**Target:** `candidates/anatomy` (third-party skill installed from a public GitHub repo)
**Scanner:** NVIDIA SkillSpector, run via the project's `/skillspector` skill
**Command run:** `bash .claude/skills/skillspector/scripts/audit.sh candidates/anatomy`
(which runs `skillspector scan candidates/anatomy --no-llm -f json`; LLM mode was not used)

## Verdict

| Skill     | Recommendation | Score | Severity | Issues |
|-----------|----------------|-------|----------|--------|
| `anatomy` | DO_NOT_INSTALL | 100   | CRITICAL | 627    |

The scanner's summary line gives severity CRITICAL. The printed output shows 5 entries across 3 finding IDs (`AS1`, `AE1`, `P6`, all HIGH), then `(+29 more distinct finding(s))`, which I could not see. **I did not identify which finding drove the CRITICAL severity.**

## HIGH findings

**1. `AS1` — Agent Config Directory Access**
- Location: `README.md:173` (×1)
- Scanner's claim: the skill reads from agent config directories (`.claude/`, `.codex/`, `.gemini/`).
- What the line says: a Codex troubleshooting step that tells the user to add to `~/.codex/config.toml`:
  `approval_policy = "on-request"`, `sandbox_mode = "workspace-write"`, `[sandbox_workspace_write] network_access = true`, `writable_roots = ["/tmp"]`.
- Assessment: **Real concern, but not code access.** The skill does not read any config directory. The text tells the *user* to loosen their Codex sandbox (enable network access and make `/tmp` writable) so headless Chrome can run. That is a documented, user-applied instruction, not code that reads secrets. Still, it asks for a real security relaxation, and a reader should decide whether to apply it. It is not a pattern normal for a figure-drawing skill.

**2. `AE1` — Incomplete referenced artifact analysis**
- Location: `SKILL.md:19,20,23,65…` (×41)
- Scanner's claim: a referenced artifact was not fully inspected.
- What the lines say: ordinary prose describing example directories (`examples/...`), build commands (`node examples/<name>/build.mjs`), and kit modules. Nothing in these lines is executable or hidden.
- Assessment: **Looks like a scanner parsing limitation, not a risk.** The fix text itself says the analyzer may misparse valid source. I did not verify this further, so treat it as likely noise, not cleared.

**3. `P6` — Direct Prompt Extraction**
- Location: `examples/turning-dial/turning-dial-light.html:3750,3774` (×2), and the same lines in `turning-dial-verify-light.html` and `turning-dial.html`.
- What the lines say (checked in `turning-dial.html`): `return rules.join("\n");` (line 3750) and the `t3Css()` CSS-string builder ending at line 3774. These are inlined build output for a WebGL/SVG renderer that assembles CSS rules.
- Assessment: **False positive.** Nothing here reveals a system prompt or hidden instructions. The match appears to be triggered by the word "rules" in generated code. The three HTML files are generated from the same source, so one false positive repeats across them.

## Findings not reviewed

The scan output shows only the first findings, then `(+29 more distinct finding(s))`. I did not read those. The full JSON was written to a `/tmp` path by the script, which is outside this project folder, and I did not open it. So I cannot say whether any of the 29 hidden findings is the real source of the CRITICAL score.

## Recommendation

**Do not install** (based on this scan).

- The three HIGH findings I could check are mostly weak: one is a scanner parsing limit (`AE1`), one is a false positive on generated CSS code (`P6`), and one is a real but user-applied sandbox relaxation in the README (`AS1`).
- The CRITICAL score and the 29 unseen findings are unexplained. Under this project's rule, any CRITICAL or HIGH finding means do not install, and that rule holds here.
- To move forward, re-scan and print the full finding list (or read the JSON the script writes), then check whether any unseen finding is a real behavior issue. Only then would I reconsider.
- If you decide to use it anyway, at minimum do not apply the Codex `network_access` / `writable_roots` change from `README.md:173` to your global config.
