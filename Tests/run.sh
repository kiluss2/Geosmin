#!/bin/sh
# Runs the logic tests. The app has no test target: each folder under Tests/ holds a
# main.swift that is compiled together with the dependency-free source it checks.
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

swiftc -O -o "$out/EntitySearchTests" \
    "$root/Core/EntitySearch.swift" \
    "$root/Tests/EntitySearchTests/main.swift"
"$out/EntitySearchTests"
