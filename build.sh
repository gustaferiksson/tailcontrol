#!/usr/bin/env bash
# Build Tailcontrol.app into ./dist. Ad-hoc signed unless .env sets a team identity.
# Ad-hoc builds cannot write the team-prefixed App Group, so the control never sees the connection state.
# Requires: Xcode, xcodegen (brew install xcodegen).
set -euo pipefail
cd "$(dirname "$0")"

if [[ -f .env ]]; then
  set -a
  source ./.env
  set +a
fi

SIGN_ID="${CODE_SIGN_IDENTITY:--}"
SIGN_ARGS=( "CODE_SIGN_IDENTITY=${SIGN_ID}" )
if [[ "$SIGN_ID" != "-" ]]; then
  SIGN_ARGS+=( "DEVELOPMENT_TEAM=${DEVELOPMENT_TEAM:?set DEVELOPMENT_TEAM in .env}" "OTHER_CODE_SIGN_FLAGS=--timestamp" "CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO" )
fi

MARKETING_VERSION="${MARKETING_VERSION:-$(git describe --tags --always --dirty 2>/dev/null || echo dev)-local}"
SIGN_ARGS+=( "MARKETING_VERSION=${MARKETING_VERSION}" )
[[ -n "${CURRENT_PROJECT_VERSION:-}" ]] && SIGN_ARGS+=( "CURRENT_PROJECT_VERSION=${CURRENT_PROJECT_VERSION}" )

echo "▸ Generating Xcode project…"
xcodegen generate

echo "▸ Building (Release)…  signing identity: ${SIGN_ID}"
xcodebuild \
  -project Tailcontrol.xcodeproj \
  -scheme Tailcontrol \
  -configuration Release \
  -derivedDataPath .build \
  "${SIGN_ARGS[@]}" \
  build

mkdir -p dist
rm -rf dist/Tailcontrol.app
cp -R .build/Build/Products/Release/Tailcontrol.app dist/Tailcontrol.app

echo "✅ Built dist/Tailcontrol.app"
[[ "$SIGN_ID" != "-" ]] && echo "   Notarize: ./notarize.sh"
echo "   Launch: open dist/Tailcontrol.app"