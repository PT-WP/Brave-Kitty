#!/usr/bin/env bash
# Builds the signed Android release APK: tools/build_release.sh OUT.apk
# Used by .github/workflows/release.yml. Needs `godot` (or $GODOT) with export
# templates and the GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD variables.
#
# The version comes from project.godot. If it was released before (a tag vX.Y.Z
# exists), the last number is raised until it is free, so every push gets its own
# version. Prints the version to $GITHUB_OUTPUT when that is set.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(realpath -m "$1")
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
IFS=. read -r major minor patch <<<"$version"
while git rev-parse -q --verify "refs/tags/v$major.$minor.$patch" >/dev/null; do
	patch=$((patch + 1))
done
version=$major.$minor.$patch
code=$((major * 1000000 + minor * 1000 + patch))  # Android: has to grow with every release
echo "Building BraveKitty $version (version code $code)"
sed -i "s/^config\/version=.*/config\/version=\"$version\"/" project.godot
sed -i "s/^version\/code=.*/version\/code=$code/; s/^version\/name=.*/version\/name=\"$version\"/" export_presets.cfg
godot=${GODOT:-godot}
mkdir -p "$(dirname "$out")"
"$godot" --headless --path . --import
"$godot" --headless --path . --export-release Android "$out"
test -s "$out"
if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "version=$version" >>"$GITHUB_OUTPUT"; fi
