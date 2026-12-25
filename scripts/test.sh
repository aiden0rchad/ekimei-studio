#!/bin/bash
# Runs the unit tests. The Command Line Tools keep Swift Testing where the compiler doesn't look, so point to it.
set -euo pipefail
cd "$(dirname "$0")/.."

flags=()
tools="$(xcode-select -p)/Library/Developer"
if [ -d "$tools/Frameworks/Testing.framework" ]; then
  flags=(-Xswiftc "-F$tools/Frameworks" -Xlinker -rpath -Xlinker "$tools/Frameworks" -Xlinker -rpath -Xlinker "$tools/usr/lib")
fi
swift test --disable-sandbox ${flags[@]+"${flags[@]}"} "$@"
