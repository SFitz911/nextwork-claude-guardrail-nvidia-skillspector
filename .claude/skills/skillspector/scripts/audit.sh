#!/usr/bin/env bash
# Usage: audit.sh <skill-dir | repo-dir | https://github.com/owner/repo>
# Remote repos are cloned into ./quarantine/ (inside the working folder, so the files can be read afterwards; clone only, no hooks,
# nothing installed or executed). Every SKILL.md folder is scanned with `skillspector scan --no-llm -f json`; the full JSON for each
# skill is kept in ./skillspector-reports/. For each skill the script prints a verdict line, then the evidence behind it:
# rule id, severity, file:line, the matched text, the pattern, why it matters and the fix. CRITICAL and HIGH findings come first.
# Set AUDIT_LLM=1 to add SkillSpector's LLM analyzers through a local Ollama model (default qwen2.5-coder:7b; override with
# SKILLSPECTOR_MODEL). It is slow on CPU (minutes per skill) and nothing leaves the machine. Without it the scan is static-only (--no-llm).
set -euo pipefail
T=${1:?target}
if [ -n "${AUDIT_LLM:-}" ]; then export SKILLSPECTOR_PROVIDER=${SKILLSPECTOR_PROVIDER:-ollama} SKILLSPECTOR_MODEL=${SKILLSPECTOR_MODEL:-qwen2.5-coder:7b}; LLMFLAG=(); MODE="static + LLM ($SKILLSPECTOR_PROVIDER/$SKILLSPECTOR_MODEL)"; else LLMFLAG=(--no-llm); MODE="static only (--no-llm)"; fi
REPORTS="$PWD/skillspector-reports"; mkdir -p "$REPORTS"
case "$T" in
  https://*) Q="$PWD/quarantine/$(date +%H%M%S)"; mkdir -p "$Q"; git -c core.hooksPath=/dev/null clone -q --depth 1 "$T" "$Q/repo"; ROOT="$Q/repo"; echo "quarantined clone: ${ROOT#$PWD/}";;
  http://*|git@*|ssh://*|file://*) echo "refusing non-HTTPS target: $T" >&2; exit 2;;
  *) ROOT="$T";;
esac
mapfile -t SKILLS < <(find "$ROOT" -name SKILL.md -not -path '*/.git/*' -printf '%h\n' | sort)
echo "found ${#SKILLS[@]} skill(s) under $T; mode: $MODE"
for d in "${SKILLS[@]}"; do
  name=$(basename "$d"); out="$REPORTS/$name.json"; skillspector scan "$d" "${LLMFLAG[@]}" -f json -o "$out" >/dev/null 2>&1 || true
  python3 - "$d" "$out" "${ROOT}" <<'P'
import json, sys, os, collections
d = json.load(open(sys.argv[2])); r = d["risk_assessment"]; root = sys.argv[3]
rank = {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3}
rel = os.path.relpath(sys.argv[1], root) if sys.argv[1].startswith(root) else sys.argv[1]
print(f'\n== {os.path.basename(sys.argv[1])}  verdict={r["recommendation"]} score={r["score"]} severity={r["severity"]} worst-single-issue={r.get("max_issue_severity","?")} issues={len(d["issues"])}  (dir: {rel})')
groups = collections.OrderedDict()
for i in sorted(d["issues"], key=lambda i: (rank.get(i["severity"], 9), i["id"])):
    k = (i["id"], i["severity"], i["location"]["file"], i["pattern"])
    g = groups.setdefault(k, {"lines": [], "i": i}); g["lines"].append(i["location"]["start_line"])
LIMIT = 8
for n, ((iid, sev, f, pat), g) in enumerate(groups.items()):
    if n == LIMIT: print(f'  (+{len(groups) - LIMIT} more distinct finding(s); full list in skillspector-reports/{os.path.basename(sys.argv[1])}.json)'); break
    i = g["i"]; ls = sorted(set(g["lines"])); lines = ",".join(map(str, ls[:4])) + ("..." if len(ls) > 4 else "")
    print(f'  [{sev}] {iid} {f}:{lines} (x{len(g["lines"])})  {pat[:120]}')
    print(f'      matched: {" ".join(str(i.get("finding","")).split())[:160]}')
    print(f'      why: {i.get("explanation","")}'); print(f'      fix: {i.get("remediation","")}')
P
done
