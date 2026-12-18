#!/bin/sh
# Runs the logic tests. The app has no test target: each folder under Tests/ holds a
# main.swift that is compiled together with the dependency-free sources it checks.
set -eu

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

swiftc -O -o "$out/EntitySearchTests" \
    "$root/Core/EntitySearch.swift" \
    "$root/Tests/EntitySearchTests/main.swift"
"$out/EntitySearchTests"

swiftc -O -o "$out/PlaylistFileTests" \
    "$root"/Core/PlaylistFile/*.swift \
    "$root/Managers/Playlist/M3UTrackMatcher.swift" \
    "$root"/Tests/Support/*.swift \
    "$root"/Tests/PlaylistFileTests/*.swift
"$out/PlaylistFileTests"

swiftc -O -o "$out/DTSWaveTests" \
    "$root/Core/Playback/DTSWave.swift" \
    "$root/Tests/Support/Harness.swift" \
    "$root/Tests/DTSWaveTests/main.swift"
"$out/DTSWaveTests"

swiftc -O -o "$out/PlaylistAlbumsTests" \
    "$root/Core/PlaylistAlbums.swift" \
    "$root/Tests/Support/Harness.swift" \
    "$root/Tests/PlaylistAlbumsTests/main.swift"
"$out/PlaylistAlbumsTests"

swiftc -O -o "$out/DefaultPlayerTests" \
    "$root"/Core/DefaultPlayer/*.swift \
    "$root/Managers/DefaultPlayerManager.swift" \
    "$root/Tests/Support/Harness.swift" \
    "$root"/Tests/DefaultPlayerTests/*.swift
"$out/DefaultPlayerTests"

swiftc -O -o "$out/OutputRateChoiceTests" \
    "$root/Core/Playback/OutputRateChoice.swift" \
    "$root/Tests/Support/Harness.swift" \
    "$root/Tests/OutputRateChoiceTests/main.swift"
"$out/OutputRateChoiceTests"
