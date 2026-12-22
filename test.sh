#!/bin/zsh
# Runs the checks for the tilt logic.
set -e
cd "${0:A:h}"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
swiftc Sources/LidLogic.swift Tests/main.swift -o "$TMP/tests"
"$TMP/tests"
