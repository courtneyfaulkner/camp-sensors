#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

"$root/scripts/build-app.sh"
swift build -c release --product camp-sensors -Xswiftc -warnings-as-errors

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

cp -R "$root/build/Camp Sensors.app" "$stage/Camp Sensors.app"
cp "$root/.build/release/camp-sensors" "$stage/camp-sensors"
chmod 755 "$stage/camp-sensors"
ln -s /Applications "$stage/Applications"

mkdir -p "$root/build"
rm -f "$root/build/Camp Sensors.dmg"
diskutil image create from \
  --format UDZO \
  --volumeName "Camp Sensors" \
  "$stage" \
  "$root/build/Camp Sensors.dmg"

echo "Built $root/build/Camp Sensors.dmg"
