#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# merge-qpr2.sh - bring Android 17 QPR2 (android-17.0.0_r2) into the
#                 LineageOS forks of an already-synced tree.
#
# WHY THIS IS REQUIRED
#   manifest/qpr2-early.xml only pins the *AOSP* remote to the QPR2 tag.
#   The LineageOS forks (bionic, build/make, build/soong, frameworks/av,
#   system/core, packages/modules/Bluetooth) are still synced from their
#   lineage-24.0 branch.  The patches in patches/ were written on top of
#   those forks *after* the QPR2 merge, so they do not apply to a plain
#   24.0 tree.  Run this once after ./sync.sh, then ./apply.sh.
#
#   The merge produces conflicts (up to 48 files).  resolve/<repo>.tar.gz
#   holds the file contents of the known-good merge, so the script can
#   finish the merge without asking anything.
#
# USAGE
#   ./merge-qpr2.sh /path/to/los24.2             # all repos
#   ./merge-qpr2.sh /path/to/los24.2 bionic      # one repo
#   NO_OVERLAY=1 ./merge-qpr2.sh ...             # merge only, leave conflicts
#   RESET=1 ./merge-qpr2.sh ...                  # discard a previous run
#
# The QPR2 commits are plain upstream commit ids, fetched from the
# LineageOS GitHub mirror, so you do not need a local android-17.0.0_r2 tag.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# repo-path:qpr2-commit  (the merge points this tree was built on)
PINS=(
  "bionic:1e1721d77f0129d8c097bc7a745c65cece499ae1"
  "build/make:db2af4273fbe327f4d082f92e42193fbbedc3d1b"
  "build/soong:dd2b84ae971545ef09410d658e19cc83722e4c9a"
  "frameworks/av:358ba8a2ab5cfa9316d24bce62fe5f3fd42dc50e"
  "system/core:f27a8b52f9bf2b6c185c244ea0d7373df6ecfd8a"
  "packages/modules/Bluetooth:7b79fed755a8431b61c86e899833e188a9999aba"
)

TOP="${1:-}"
ONLY="${2:-}"
RESET="${RESET:-0}"
NO_OVERLAY="${NO_OVERLAY:-0}"

if [ -z "$TOP" ] || [ ! -d "$TOP/.repo" ]; then
    echo "usage: $0 /path/to/los24.2 [repo-path]" >&2
    exit 1
fi
TOP="$(cd "$TOP" && pwd)"

fail=0

for pin in "${PINS[@]}"; do
    repo="${pin%%:*}"
    sha="${pin##*:}"
    [ -n "$ONLY" ] && [ "$repo" != "$ONLY" ] && continue

    dir="$TOP/$repo"
    if [ ! -d "$dir" ]; then
        echo "skip  $repo (not in tree)"
        continue
    fi
    name="$(echo "$repo" | tr / _)"
    echo "==> $repo"

    if [ "$RESET" = "1" ]; then
        git -C "$dir" merge --abort >/dev/null 2>&1 || true
        git -C "$dir" reset -q --hard
    fi

    if [ -e "$dir/.git/MERGE_HEAD" ] || git -C "$dir" rev-parse -q --verify MERGE_HEAD >/dev/null; then
        echo "    already mid-merge; rerun with RESET=1 to start over" >&2
        fail=1
        continue
    fi

    if ! git -C "$dir" fetch -q github "$sha" 2>/dev/null; then
        echo "    error: could not fetch $sha from github" >&2
        fail=1
        continue
    fi
    target="$(git -C "$dir" rev-parse FETCH_HEAD)"

    if git -C "$dir" merge-base --is-ancestor "$target" HEAD 2>/dev/null; then
        echo "    already merged"
        continue
    fi

    # Remember the pre-merge tip so a failed overlay can be rolled back.
    before="$(git -C "$dir" rev-parse HEAD)"

    git -C "$dir" merge --no-commit --no-ff -q "$target" >/dev/null 2>&1 || true
    conflicts="$(git -C "$dir" diff --name-only --diff-filter=U | wc -l)"

    if [ "$conflicts" -eq 0 ]; then
        git -C "$dir" commit -q --no-edit -m "Merge tag 'android-17.0.0_r2' into lineage-24.2" \
            -m "Merged from LineageOS GitHub commit $target."
        echo "    merged cleanly"
        continue
    fi

    echo "    $conflicts conflicted file(s)"

    tarball="$HERE/resolve/$name.tar.gz"
    if [ "$NO_OVERLAY" = "1" ] || [ ! -f "$tarball" ]; then
        git -C "$dir" diff --name-only --diff-filter=U | sed 's/^/      /'
        echo "    Resolve, 'git add', then 'git -C $dir commit --no-edit',"
        echo "    or rerun without NO_OVERLAY to use resolve/$name.tar.gz."
        fail=1
        continue
    fi

    # Apply the known-good resolution: overwrite every conflicted file,
    # delete the paths listed in .aospearly-absent, then verify that no
    # conflict marker survived before committing anything.
    if tar -xzf "$tarball" -C "$dir" \
        && { [ ! -f "$dir/.aospearly-absent" ] || \
             while IFS= read -r f; do [ -n "$f" ] && rm -f "$dir/$f"; done < "$dir/.aospearly-absent"; } \
        && rm -f "$dir/.aospearly-absent" "$dir/.aospearly-files" \
        && git -C "$dir" add -A; then

        # Do not trust "resolved": look for real markers on disk.
        markers="$(git -C "$dir" grep -IlE '^(<<<<<<<|>>>>>>>) ' -- . 2>/dev/null || true)"
        if [ -n "$markers" ]; then
            echo "    error: conflict markers remain after overlay:" >&2
            echo "$markers" | sed 's/^/      /' >&2
            echo "    (tarball is stale for this repo; restoring $before)" >&2
            git -C "$dir" reset -q --hard "$before"
            fail=1
            continue
        fi

        if git -C "$dir" commit -q --no-edit \
              -m "Merge tag 'android-17.0.0_r2' into lineage-24.2" \
              -m "Merged from LineageOS GitHub commit $target."; then
            echo "    resolved from resolve/$name.tar.gz"
        else
            echo "    error: merge commit failed; restoring $before" >&2
            git -C "$dir" reset -q --hard "$before"
            fail=1
        fi
    else
        echo "    error: overlay failed; restoring $before" >&2
        git -C "$dir" merge --abort >/dev/null 2>&1 || git -C "$dir" reset -q --hard "$before"
        fail=1
    fi
done

echo
if [ "$fail" -eq 0 ]; then
    echo "QPR2 merge complete. Now run ./apply.sh <tree>"
else
    echo "QPR2 merge incomplete (see above)." >&2
    exit 1
fi
