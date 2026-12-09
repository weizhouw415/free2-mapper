#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
app_path="$project_dir/build/Free2 配置器.app"
cache_path="${TMPDIR:-/tmp}/free2-mapper-swift-cache"

mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources" "$cache_path"
swiftc -O -parse-as-library -target arm64-apple-macos13.0 \
  -module-cache-path "$cache_path" \
  "$project_dir"/Sources/*.swift \
  -framework SwiftUI -framework IOKit \
  -o "$app_path/Contents/MacOS/Free2Mapper"
cp "$project_dir/Info.plist" "$app_path/Contents/Info.plist"
cp "$project_dir/Assets/AppIcon.icns" "$app_path/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app_path" >/dev/null 2>&1
printf '已生成：%s\n' "$app_path"
