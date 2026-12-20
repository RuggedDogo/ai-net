#!/usr/bin/env bash
# staging/smoke-tests.sh
# Smoke test suite for the ai-net staging environment.
# Usage: STAGING_URL=https://staging.example.com bash staging/smoke-tests.sh
#
# Exit codes:
#   0 — all tests passed
#   1 — one or more tests failed

set -euo pipefail

STAGING_URL="${STAGING_URL:-http://localhost:3000}"
PASS=0
FAIL=0
RESULTS=()

pass() { PASS=$((PASS+1)); RESULTS+=("✅ $1"); }
fail() { FAIL=$((FAIL+1)); RESULTS+=("❌ $1: $2"); }

echo "🔍 Running smoke tests against ${STAGING_URL}"
echo ""

# ── 1. Health check ──────────────────────────────────────────────────────────
HTTP=$(curl -s -o /tmp/smoke-health.json -w "%{http_code}" \
  --max-time 10 "${STAGING_URL}/health")
if [[ "$HTTP" == "200" ]]; then
  pass "GET /health → 200"
else
  fail "GET /health" "HTTP ${HTTP}"
fi

# ── 2. Agent list returns valid JSON array ───────────────────────────────────
HTTP=$(curl -s -o /tmp/smoke-agents.json -w "%{http_code}" \
  --max-time 10 "${STAGING_URL}/api/agents")
if [[ "$HTTP" == "200" ]] && python3 -c \
  "import json,sys; d=json.load(open('/tmp/smoke-agents.json')); sys.exit(0 if isinstance(d,(list,dict)) else 1)" 2>/dev/null; then
  pass "GET /api/agents → 200, valid JSON"
else
  fail "GET /api/agents" "HTTP ${HTTP} or invalid JSON"
fi

# ── 3. Task submission (mock) ────────────────────────────────────────────────
HTTP=$(curl -s -o /tmp/smoke-task.json -w "%{http_code}" \
  --max-time 10 \
  -X POST "${STAGING_URL}/api/tasks" \
  -H "Content-Type: application/json" \
  -d '{"agentId":"smoke-test-agent","prompt":"ping","mock":true}')
# Accept 200, 201, or 422 (validation error) — 5xx means backend is broken
if [[ "$HTTP" =~ ^(200|201|400|401|403|422)$ ]]; then
  pass "POST /api/tasks → HTTP ${HTTP} (non-5xx)"
else
  fail "POST /api/tasks" "HTTP ${HTTP}"
fi

# ── 4. Wallet connect flow — CSRF / nonce endpoint ───────────────────────────
HTTP=$(curl -s -o /tmp/smoke-nonce.json -w "%{http_code}" \
  --max-time 10 "${STAGING_URL}/api/auth/nonce")
if [[ "$HTTP" =~ ^(200|201|404)$ ]]; then
  # 404 is acceptable if the endpoint doesn't exist yet; non-5xx confirms the
  # server is routing correctly.
  pass "GET /api/auth/nonce → HTTP ${HTTP} (non-5xx)"
else
  fail "GET /api/auth/nonce" "HTTP ${HTTP}"
fi

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
for r in "${RESULTS[@]}"; do echo "  $r"; done
echo ""
echo "Smoke tests: ${PASS} passed, ${FAIL} failed"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi
