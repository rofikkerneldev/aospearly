#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# apply.sh - apply the patches in patches/ to an already-synced tree.
#
# Usage:
#   ./apply.sh /path/to/los24.2            # apply everything
#   ./apply.sh /path/to/los24.2 frameworks_av   # only one patch set
#   DRY_RUN=1 ./apply.sh /path/to/los24.2  # show what would happen
#
# Patches are applied with `git am --3way`, never `git apply`.  git am
# preserves the original author, so every commit keeps its attribution
# (Abdur Rofik <rofikcoga@gmail.com>) no matter who runs this script or
# pushes the result.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP="${1:-}"
ONLY="${2:-}"
DRY_RUN="${DRY_RUN:-0}"

if [ -z "$TOP" ] || [ ! -d "$TOP/.repo" ]; then
    echo "usage: $0 /path/to/los24.2 [patches/<set>]" >&2
    exit 1
fi
TOP="$(cd "$TOP" && pwd)"

apply_set() {
    local dir="$1" repo="$2"
    local repo_path="${repo//_//}"
    local target="$TOP/$repo_path"

    if [ ! -d "$target" ]; then
        echo "  skip  $repo_path (not in tree)"
        return 0
    fi

    local patches=("$dir"/*.patch)
    [ -e "${patches[0]}" ] || return 0

    echo "==> $repo_path"
    if [ "$DRY_RUN" = "1" ]; then
        for p in "${patches[@]}"; do
            echo "    would am $(basename "$p")"
        done
        return 0
    fi

    if ! git -C "$target" am --3way --keep-cr "${patches[@]}"; then
        echo
        echo "error: failed to apply $repo_path patches." >&2
        echo "Resolve the conflicts, then 'git -C $target am --continue'," >&2
        echo "or abandon with 'git -C $target am --abort'." >&2
        return 1
    fi
}

rc=0
for dir in "$HERE"/patches/*/; do
    [ -d "$dir" ] || continue
    set_name="$(basename "$dir")"
    if [ -n "$ONLY" ] && [ "$set_name" != "$ONLY" ] && [ "patches/$set_name" != "$ONLY" ]; then
        continue
    fi
    apply_set "$dir" "$set_name" || rc=1
done

echo
if [ "$rc" = "0" ]; then
    echo "All patches applied."
else
    echo "One or more patch sets failed; see the messages above." >&2
fi
exit "$rc"
