#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
PTPL="$ROOT/bin/ptpl"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/ptpl-tests.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

failures=0
checks=0

assert_eq() {
  local label=$1 expected=$2 actual=$3
  checks=$((checks + 1))
  if [[ $expected == "$actual" ]]; then
    printf 'ok %s\n' "$label"
  else
    printf 'not ok %s\n' "$label" >&2
    printf 'expected: %s\nactual:   %s\n' "$expected" "$actual" >&2
    failures=$((failures + 1))
  fi
}

cat > "$TMP/basic.prompt" <<'EOF'
Job ${JOB_NAME} runs at $SCHEDULE.
EOF
export JOB_NAME="backup"
export SCHEDULE="0 2 * * *"
actual=$("$PTPL" "$TMP/basic.prompt")
assert_eq "braced and bare placeholders" "Job backup runs at 0 2 * * *." "$actual"

cat > "$TMP/missing.prompt" <<'EOF'
owner=${OWNER}
EOF
unset OWNER || true
actual=$("$PTPL" "$TMP/missing.prompt")
assert_eq "missing placeholders become empty" "owner=" "$actual"

if "$PTPL" --strict "$TMP/missing.prompt" >"$TMP/out" 2>"$TMP/err"; then
  checks=$((checks + 1))
  printf 'not ok strict mode exits non-zero\n' >&2
  failures=$((failures + 1))
else
  status=$?
  assert_eq "strict mode exit code" "1" "$status"
  checks=$((checks + 1))
  if grep -q 'missing variable OWNER' "$TMP/err"; then
    printf 'ok strict mode message\n'
  else
    printf 'not ok strict mode message\n' >&2
    failures=$((failures + 1))
  fi
fi

cat > "$TMP/defaults.env" <<'EOF'
JOB_NAME=backup-nightly
SCHEDULE=0 2 * * *
EOF
cat > "$TMP/env.prompt" <<'EOF'
${JOB_NAME} at ${SCHEDULE}
EOF
actual=$("$PTPL" --env-file "$TMP/defaults.env" "$TMP/env.prompt")
assert_eq "env file defaults" "backup-nightly at 0 2 * * *" "$actual"

"$PTPL" -o "$TMP/rendered.txt" --env-file "$TMP/defaults.env" "$TMP/env.prompt"
actual=$(cat "$TMP/rendered.txt")
assert_eq "output file" "backup-nightly at 0 2 * * *" "$actual"

if (( failures > 0 )); then
  printf '%d of %d checks failed\n' "$failures" "$checks" >&2
  exit 1
fi
printf 'all %d checks passed\n' "$checks"
