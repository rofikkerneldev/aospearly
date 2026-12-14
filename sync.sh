#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# sync.sh - fetch an Android 17 / LineageOS 24.x tree and switch the
#           manifest to the early QPR2 (android-17.0.0_r2) manifest.
#
# Usage:
#   ./sync.sh                       # clone into ./los24.2
#   ./sync.sh /path/to/tree         # clone into a given directory
#
# The tree is initialised from lineage-24.0 (that is the branch LineageOS
# currently publishes) and then overlayed with manifest/qpr2-early.xml,
# which pins the AOSP projects to android-17.0.0_r2.  Change that file if
# you want to track a different revision.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${1:-$PWD/los24.2}"
MANIFEST_URL="https://github.com/LineageOS/android.git"
MANIFEST_BRANCH="lineage-24.0"
JOBS="$(nproc 2>/dev/null || echo 4)"

command -v repo >/dev/null 2>&1 || {
    echo "error: 'repo' is not in PATH. Get it from https://storage.googleapis.com/git-repo-downloads/repo" >&2
    exit 1
}

mkdir -p "$DEST"
cd "$DEST"

if [ ! -d .repo ]; then
    repo init -u "$MANIFEST_URL" -b "$MANIFEST_BRANCH" --no-clone-bundle
fi

# Overlay the early QPR2 manifest.
mkdir -p .repo/local_manifests
cp "$HERE/manifest/qpr2-early.xml" .repo/local_manifests/qpr2-early.xml

repo sync -c -j"$JOBS" --no-clone-bundle --force-sync

# MANDATORY: bring QPR2 into the LineageOS forks.  qpr2-early.xml only
# pins the AOSP remote to the QPR2 tag; without this step the forks stay
# on lineage-24.0 and patches/ will not apply.  Not optional.
"$HERE/merge-qpr2.sh" "$DEST"

# MANDATORY: QPR2 removed release_config/build_config from the release
# config map.  Without this the build aborts on "unknown field:
# release_config".
"$HERE/fix-vendor-lineage.sh" "$DEST"

echo
echo "Tree ready at: $DEST"
echo "Next: $HERE/apply.sh $DEST"
echo "Then: source build/envsetup.sh && lunch lineage_timelm-cp4a-eng && mka bacon"
