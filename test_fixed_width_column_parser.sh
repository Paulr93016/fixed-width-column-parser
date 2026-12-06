#!/usr/bin/env bash
# Tests for fixed_width_column_parser.sh.
#
# Run with: bash test_fixed_width_column_parser.sh
#
# Uses a tiny TAP-like harness. Sources the library and calls its functions
# directly; no subprocesses, no external tools.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=fixed_width_column_parser.sh
. "$SCRIPT_DIR/fixed_width_column_parser.sh"

PASS=0
FAIL=0

assert_eq() {
  local expected="$1"
  local actual="$2"
  local label="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS + 1))
    printf 'ok %d - %s\n' "$PASS" "$label"
  else
    FAIL=$((FAIL + 1))
    printf 'not ok - %s\n' "$label"
    printf '  expected: %q\n' "$expected"
    printf '  actual:   %q\n' "$actual"
  fi
}

assert_status() {
  local expected="$1"
  local actual="$2"
  local label="$3"
  assert_eq "$expected" "$actual" "$label"
}

# --- happy path -------------------------------------------------------------

line="John      Doe       42"
out="$(fwc_parse "$line" 'first:0:10' 'last:10:10' 'age:20:2')"
want=$'first=John      \nlast=Doe       \nage=42'
assert_eq "$want" "$out" "parses three fixed-width fields"

# --- single field convenience ----------------------------------------------

val="$(fwc_field "$line" 0 10)"
assert_eq "John      " "$val" "fwc_field extracts a single slice"

val="$(fwc_field "$line" 20 2)"
assert_eq "42" "$val" "fwc_field extracts trailing field"

# --- empty fields -----------------------------------------------------------

line="abc   def"
out="$(fwc_parse "$line" 'a:0:3' 'gap:3:3' 'b:6:3')"
want=$'a=abc\ngap=   \nb=def'
assert_eq "$want" "$out" "preserves whitespace-only fields"

# --- short trailing record --------------------------------------------------

# A record shorter than the declared width should truncate, not error.
line="abc"
out="$(fwc_parse "$line" 'a:0:3' 'b:3:5')"
want=$'a=abc\nb='
assert_eq "$want" "$out" "start past end yields empty, length past end truncates"

# --- start beyond end -------------------------------------------------------

line="hi"
out="$(fwc_parse "$line" 'x:10:4')"
want='x='
assert_eq "$want" "$out" "start beyond line length yields empty value"

# --- CRLF handling ----------------------------------------------------------

line=$'John      Doe       42\r'
out="$(fwc_parse "$line" 'age:20:2')"
want='age=42'
assert_eq "$want" "$out" "trailing CR is stripped"

val="$(fwc_field $'abc\r' 0 3)"
assert_eq "abc" "$val" "fwc_field strips trailing CR"

# --- zero-length field ------------------------------------------------------

line="abcdef"
out="$(fwc_parse "$line" 'z:2:0')"
want='z='
assert_eq "$want" "$out" "zero-length field is empty"

# --- argument validation ----------------------------------------------------

set +e
fwc_parse "only-one-arg" >/dev/null 2>&1
status=$?
set -e
assert_status 2 "$status" "fwc_parse with too few args returns 2"

set +e
fwc_parse "abc" 'noseparator' >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_parse with malformed spec returns 1"

set +e
fwc_parse "abc" 'a:x:2' >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_parse with non-numeric start returns 1"

set +e
fwc_parse "abc" 'a:0:-1' >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_parse with negative length returns 1"

set +e
fwc_parse "abc" ':0:2' >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_parse with empty name returns 1"

set +e
fwc_field "abc" 0 >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_field with wrong arg count returns 1"

set +e
fwc_field "abc" x 2 >/dev/null 2>&1
status=$?
set -e
assert_status 1 "$status" "fwc_field with non-numeric start returns 1"

# --- no output on failure ---------------------------------------------------

set +e
out="$(fwc_parse "abc" 'a:0:1' 'bad' 2>/dev/null)"
status=$?
set -e
assert_status 1 "$status" "mixed valid/invalid specs return 1"
assert_eq "" "$out" "no output is produced on failure"

# --- summary ----------------------------------------------------------------

printf '\n1..%d\n' "$((PASS + FAIL))"
printf '# passed: %d\n' "$PASS"
printf '# failed: %d\n' "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
