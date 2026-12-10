#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cache_path="${TMPDIR:-/tmp}/free2-mapper-swift-cache"
test_binary="${TMPDIR:-/tmp}/free2-mapper-protocol-tests"

mkdir -p "$cache_path"
swiftc -parse-as-library -module-cache-path "$cache_path" \
  "$project_dir/Sources/Free2Protocol.swift" "$project_dir/Sources/KeyCapture.swift" "$project_dir/Tests/ProtocolTests.swift" \
  -o "$test_binary"
"$test_binary"
