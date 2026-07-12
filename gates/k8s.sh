#!/usr/bin/env bash
# Kubernetes gate, honest fallback chain:
#   1. kubeconform          — real schema validation, fully offline (brew install kubeconform)
#   2. kubectl + LIVE cluster — full server dry-run (kubectl alone is useless offline:
#                               even --dry-run=client needs API discovery)
#   3. YAML syntax parse     — ruby/python, labeled syntax-only, catches malformed YAML
#   4. loud SKIP             — never a silent pass
#   k8s.sh <manifest.yaml>
set -uo pipefail
mf="${1:?usage: k8s.sh <manifest.yaml>}"

json_str() {  # stdin → JSON string literal; must not itself depend on jq
  if command -v jq >/dev/null 2>&1; then jq -Rs .
  elif command -v python3 >/dev/null 2>&1; then python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
  else printf '"%s"' "$(sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n\t' '  ' | tr -d '\000-\037')"
  fi
}
emit() { printf '{"gate":"k8s","status":"%s","detail":%s}\n' "$1" "$(printf '%s' "$2" | json_str)"; }
[ -f "$mf" ] || { emit FAIL "manifest not found: $mf"; exit 1; }

# 1) kubeconform — the real gate
if command -v kubeconform >/dev/null 2>&1; then
  out="$(kubeconform -summary -strict "$mf" 2>&1)"; rc=$?
  if [ $rc -ne 0 ]; then
    emit FAIL "kubeconform:
$(printf '%s' "$out" | head -20)"
    exit 1
  fi
  emit PASS "kubeconform strict: $(printf '%s' "$out" | tail -1)"; exit 0
fi

# 2) kubectl, only when a cluster answers (otherwise discovery fails offline)
if command -v kubectl >/dev/null 2>&1 && kubectl version --request-timeout=3s >/dev/null 2>&1; then
  out="$(kubectl apply --dry-run=server -f "$mf" 2>&1)"; rc=$?
  if [ $rc -ne 0 ]; then
    emit FAIL "kubectl --dry-run=server:
$(printf '%s' "$out" | head -20)"
    exit 1
  fi
  emit PASS "kubectl server dry-run accepted: $(printf '%s' "$out" | head -3)"; exit 0
fi

# 3) syntax-only parse — catches malformed YAML, validates NOTHING about k8s schemas
if command -v ruby >/dev/null 2>&1; then
  out="$(ruby -ryaml -e 'YAML.load_stream(File.read(ARGV[0])); puts "ok"' "$mf" 2>&1)"; rc=$?
elif python3 -c 'import yaml' 2>/dev/null; then
  out="$(python3 -c 'import sys,yaml; list(yaml.safe_load_all(open(sys.argv[1]))); print("ok")' "$mf" 2>&1)"; rc=$?
else
  emit SKIP "no kubeconform, no reachable cluster, no YAML parser — manifest NOT validated at all (brew install kubeconform)"; exit 0
fi
if [ $rc -ne 0 ]; then
  emit FAIL "YAML syntax error:
$(printf '%s' "$out" | head -10)"
  exit 1
fi
emit PASS "YAML syntax only — NO Kubernetes schema validation ran (brew install kubeconform for the real gate)"
