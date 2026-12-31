#!/bin/bash
set -euo pipefail

if [[ $# != 3 ]]; then
    echo "Usage: $0 /path/to/MathProofBound.app /path/to/Sparkle/bin /path/to/new-release-directory" >&2
    exit 2
fi

app=$1
sparkle_bin=$2
output=$3
repo_url=https://github.com/yepher/MathProofBound
account=MathProofBound
plist="$app/Contents/Info.plist"

require() {
    local message=$1
    shift
    if ! "$@"; then
        echo "$message" >&2
        exit 1
    fi
}

require "The output directory must not already exist." test ! -e "$output"
require "Select the exported MathProofBound.app bundle." test -f "$plist"
require "Select the Sparkle release's bin directory." test -x "$sparkle_bin/generate_appcast"
require "Select the Sparkle release's bin directory." test -x "$sparkle_bin/generate_keys"
require "Select the Sparkle release's bin directory." test -x "$sparkle_bin/sign_update"

plist_value() {
    /usr/bin/plutil -extract "$1" raw -o - "$plist"
}

require "The app must have the MathProofBound bundle ID." test "$(plist_value CFBundleIdentifier)" = com.yepher.mathproofbound
require "Use the ProofBoundGitHub scheme." test "$(plist_value SUFeedURL)" = "$repo_url/releases/latest/download/appcast.xml"
require "The app's Sparkle public key does not match the MathProofBound key in this Keychain." \
    test "$(plist_value SUPublicEDKey)" = "$("$sparkle_bin/generate_keys" --account "$account" -p)"
require "The app must have a valid code signature." /usr/bin/codesign --verify --deep --strict "$app"
signing_details=$(/usr/bin/codesign -d --verbose=2 "$app" 2>&1)
if [[ "$signing_details" != *"Authority=Developer ID Application:"* ]]; then
    echo "Export the GitHub build with a Developer ID Application certificate." >&2
    exit 1
fi
require "Staple the app's notarization ticket before packaging it." /usr/bin/xcrun stapler validate "$app"

version=$(plist_value CFBundleShortVersionString)
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
    echo "Use a numeric marketing version such as 0.2 or 1.0.1." >&2
    exit 1
fi

mkdir -p -- "$(dirname -- "$output")"
staging=$(mktemp -d "${output}.XXXXXX")
trap 'rm -rf -- "$staging"' EXIT
archive="MathProofBound-$version.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$staging/$archive"
"$sparkle_bin/generate_appcast" --account "$account" --maximum-deltas 0 \
    --link "$repo_url/releases" --download-url-prefix "$repo_url/releases/download/v$version/" "$staging"
require "Sparkle did not produce appcast.xml." test -s "$staging/appcast.xml"
/usr/bin/xmllint --noout "$staging/appcast.xml"
"$sparkle_bin/sign_update" --account "$account" --verify "$staging/appcast.xml"
signature=$(/usr/bin/xmllint --xpath 'string(//enclosure/@*[local-name()="edSignature"])' "$staging/appcast.xml")
require "The archive signature is missing from appcast.xml." test -n "$signature"
"$sparkle_bin/sign_update" --account "$account" --verify "$staging/$archive" "$signature"
/bin/mv "$staging" "$output"
trap - EXIT

printf 'Attach %s and appcast.xml to the stable GitHub release tagged v%s.\n' "$archive" "$version"
