#!/usr/bin/env bash
# Fail when a tracked file names an internal working document or a private org.
#
# Usage: bash scripts/ci/check-public-terms.sh [repo-dir]
#
# This repository holds the current solution and its support documentation. Decision record
# numbers, internal document paths and the names of private orgs point to things a reader here
# cannot open, so code comments, guides and scripts explain the reason in words instead.
# Prints only the lines that fail.
set -uo pipefail

dir="${1:-.}"
pattern='\bD-[0-9]{2,3}[a-z]?\b|\bADR-([0-9]{4}|NEXT)\b|BMemory|product-plan|docs/architecture|docs/release-notes|\broadmap\.md|\bmemory\.md|mwdbdevsb|mwdsb|siforgoodpbo|Pegwork'

hits="$(cd "$dir" && git grep --untracked -nIE "$pattern" -- . ':!package-lock.json' ':!scripts/ci/check-public-terms.sh' 2>/dev/null)"
if [ -n "$hits" ]; then
	echo "$hits"
	echo "Internal references found (lines above): explain the reason in words instead."
	exit 1
fi
echo "No internal references found."
