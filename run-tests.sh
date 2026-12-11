#!/usr/bin/env bash
#
# Run all functional tests and compare the output of the simulated programs
# with the expected one, both without and with tag propagation.
#
# Usage: RISCV=<install-prefix> ./run-tests.sh
#
# Expects spike-tag and tag-parser in $RISCV/bin and the proxy kernel in
# $RISCV/riscv64-unknown-elf/bin. Each can be overridden by the variables
# SPIKE, TAG_PARSER, and PK; the RISC-V compiler by CC.

set -u

if [ -z "${RISCV:-}" ]; then
	echo "Set RISCV to the installation prefix." >&2
	exit 2
fi

SPIKE="${SPIKE:-$RISCV/bin/spike-tag}"
TAG_PARSER="${TAG_PARSER:-$RISCV/bin/tag-parser}"
PK="${PK:-$RISCV/riscv64-unknown-elf/bin/pk}"
CC="${CC:-riscv64-unknown-elf-gcc}"
TIMEOUT="${TIMEOUT:-60}"

for tool in "$SPIKE" "$TAG_PARSER" "$CC" perl; do
	command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 2; }
done
[ -f "$PK" ] || { echo "Missing proxy kernel: $PK" >&2; exit 2; }

TESTS="$(cd "$(dirname "$0")" && pwd)/tests"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/spike-ift.XXXXXX")" || exit 2

passed=0
failed=0

# simulate <label> <expected-output> <expected-error> [spike-options...]
# The proxy kernel prints "bbl loader" first; requiring it ensures that
# a simulator that fails to start is not mistaken for blocked output.
simulate() {
	local label="$1" expected="$2" error="$3" ok=1
	shift 3
	{ echo 12345678 | perl -e 'alarm shift; exec @ARGV or die' "$TIMEOUT" \
		"$SPIKE" "$@" "$PK" prog >out.txt 2>err.txt; } 2>/dev/null
	local status=$?
	printf 'bbl loader\n%s' "$expected" >expected.txt
	# ignore carriage returns and blank lines
	tr -d '\r' <out.txt | grep -v '^$' >actual.txt
	grep -v '^$' expected.txt >expected-clean.txt
	cmp -s actual.txt expected-clean.txt || ok=0
	if [ -n "$error" ]; then
		grep -q "$error" err.txt || ok=0
	elif [ "$status" -ge 128 ]; then
		ok=0 # crashed or timed out
	fi
	if [ "$ok" = 1 ]; then
		echo "PASS  $label"
		passed=$((passed + 1))
	else
		echo "FAIL  $label (exit status $status)"
		diff expected-clean.txt actual.txt | sed 's/^/      /'
		sed 's/^/      stderr: /' err.txt | head -5
		failed=$((failed + 1))
	fi
}

# run <name> <source> <tags> <policy> <output-untagged> <output-tagged>
#     [error-tagged] [compiler-options...]
run() {
	local name="$1" src="$TESTS/$2" tags="$TESTS/$3" policy="$TESTS/$4"
	local plain="$5" tagged="$6" error="${7:-}"
	shift 6
	[ $# -gt 0 ] && shift
	mkdir "$WORK/$name" && cd "$WORK/$name" || exit 2
	if ! "$CC" "$src" -o prog "$@" 2>build.log ||
			! "$TAG_PARSER" prog "$tags" "$policy" >>build.log 2>&1; then
		echo "FAIL  $name (build)"
		sed 's/^/      /' build.log | head -10
		failed=$((failed + 1))
		return
	fi
	simulate "$name, tags off" "$plain" ""
	simulate "$name, tags on" "$tagged" "$error" --tag-files=policy.mtag,tags.mtag
}

NL='
'

# Data permitted by the perimeter guard is printed, other data is not.
run hello-public hello-privacy/hello-privacy.c \
	hello-privacy/string-public/hello-privacy.{tags,policy} \
	"Hello, privacy!$NL" "Hello, privacy!$NL"
run hello-private hello-privacy/hello-privacy.c \
	hello-privacy/string-private/hello-privacy.{tags,policy} \
	"Hello, privacy!$NL" ""

# Implicit flow: output must be blocked whether or not the branch is taken.
run missing-branch-false missing-branch/missing-branch.{c,tags,policy} \
	"5$NL" ""
run missing-branch-true missing-branch/missing-branch.{c,tags,policy} \
	"6$NL" "" "" -DEQUALITY

# Implicit flow through a write address: the address tag flows into the PC,
# so output must be blocked for both private values (see readme.md).
run address-leak-one address-leak/address-leak.{c,tags,policy} \
	"7$NL" ""
run address-leak-two address-leak/address-leak.{c,tags,policy} \
	"3$NL" "" "" -DTWO

# Input perimeter guard.
run pg-in pg-in/pg-in.{c,tags,policy} \
	"Please enter password:${NL}Password: 12345678$NL" \
	"Please enter password:$NL"

# Floating-point instructions.
run floats floats/floats.{c,tags,policy} \
	"6.500000${NL}1.500000$NL" "6.500000${NL}1.500000$NL"

# Byte-granular tags (default memory semantics).
run half-tag half-tag/half-tag.{c,tags,policy} "abc4$NL" "abc4$NL"

# Incompatible tags: the simulator stops when they interact.
run separate-policies-one separate-policies/separate-policies.c \
	separate-policies/case-one/separate-policies.tags \
	separate-policies/separate-policies.policy \
	"11${NL}32$NL" "" "invalid tag"
run separate-policies-two separate-policies/separate-policies.c \
	separate-policies/case-two/separate-policies.tags \
	separate-policies/separate-policies.policy \
	"11${NL}32$NL" "" "invalid tag"
run separate-policies-three separate-policies/separate-policies.c \
	separate-policies/case-three/separate-policies.tags \
	separate-policies/separate-policies.policy \
	"11${NL}32$NL" ""

echo
echo "Passed: $passed, failed: $failed"
echo "Work directory: $WORK"
[ "$failed" -eq 0 ]
