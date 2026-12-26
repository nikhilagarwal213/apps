#!/usr/bin/env bash
# Tests the Safari version on the newest simulated iPhone this Mac has. Only for GitHub's machines.
set -uo pipefail
[ -n "${GITHUB_ACTIONS:-}" ] || { echo "only for GitHub's machines"; exit 1; }
cd "$(dirname "$0")"; mkdir -p /tmp/pictures; node beat.mjs /tmp/beat.wav; (node server.mjs ../living-blob 8090 > /tmp/server.txt 2>&1 &)
command -v xcodegen > /dev/null || brew install -q xcodegen > /tmp/brew.txt 2>&1 || tail -5 /tmp/brew.txt; xcodegen -q || exit 1; xcodebuild -version | head -1
read -r udid version model <<< "$(xcrun simctl list devices available -j | node -e 'const all = Object.entries(JSON.parse(require("fs").readFileSync(0)).devices).filter(([r]) => r.includes("iOS-")).sort(([a], [b]) => b.localeCompare(a, "en", { numeric: true })).flatMap(([r, l]) => l.map((d) => ({ ...d, v: r.split("iOS-")[1].replaceAll("-", ".") }))); const d = all.find((d) => d.name.startsWith(process.argv[1])); console.log(d.udid, d.v, d.name)' "${KIND:-iPhone}")"
echo "$model, iOS $version"; xcrun simctl boot "$udid"; xcrun simctl bootstatus "$udid" -b > /dev/null
files=/tmp/none; for d in "$HOME/Library/Developer/CoreSimulator/Devices/$udid/data/Containers/Shared/AppGroup/"*; do [ "$(plutil -extract MCMMetadataIdentifier raw "$d/.com.apple.mobile_container_manager.metadata.plist" 2> /dev/null)" = group.com.apple.FileProvider.LocalStorage ] && files="$d/File Provider Storage"; done; mkdir -p "$files"; cp /tmp/beat.wav "$files/beat.wav"
export TEST_RUNNER_FILES="$files" TEST_RUNNER_SITE="${SITE:-}" TEST_RUNNER_OPENER="${OPENER:-}"; only=(); for t in ${TESTS:-testHere testHomeScreen}; do only+=("-only-testing:Check/SafariCheck/$t"); done
xcodebuild test -project Check.xcodeproj -scheme Check -destination "id=$udid" "${only[@]}" > /tmp/xcode.txt 2>&1; echo "xcodebuild ended with $?"; grep -E "error:|\*\* TEST|Executed|passed|failed" /tmp/xcode.txt | cut -c1-300 | head -30; cp /tmp/xcode.txt /tmp/pictures/xcode.txt; tail -c 60000 /tmp/reports.jsonl > /tmp/pictures/reports.jsonl 2> /dev/null
echo; cat /tmp/pictures/log.txt 2> /dev/null; ! grep -q "^FAIL" /tmp/pictures/log.txt
