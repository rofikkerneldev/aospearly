#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# fix-vendor-lineage.sh - make vendor/lineage understand QPR2 release configs.
#
# WHY
#   QPR2 removed the `release_config {}` and `build_config {}` blocks from
#   ReleaseConfigMap (build/soong/.../build_flags_src.proto).  The 24.0
#   vendor/lineage/release/release_config_map.textproto still has them, so
#   Soong aborts with:
#       unknown field: release_config
#   Remove them and point os_branch at 24.2.
#
# USAGE
#   ./fix-vendor-lineage.sh /path/to/los24.2
#   ./fix-vendor-lineage.sh /path/to/los24.2 relative   # leave changes uncommitted
#
# By default the change is committed locally (no Change-Id, it is a local
# build fix, exactly like a manual edit).

set -euo pipefail

TOP="${1:-}"
MODE="${2:-commit}"
if [ -z "$TOP" ] || [ ! -e "$TOP/vendor/lineage/.git" ]; then
    echo "usage: $0 /path/to/los24.2 [commit|relative]" >&2
    exit 1
fi
TOP="$(cd "$TOP" && pwd)"
V="$TOP/vendor/lineage"
MAP="$V/release/release_config_map.textproto"
CHANGED=0

if [ -f "$MAP" ] && grep -qE '^\s*(release_config|build_config)\s*\{' "$MAP"; then
    # Drop commented-out header through the two stanzas; keep the
    # default_containers lines and the trailing newline.
    python3 - "$MAP" <<'PY'
import re, sys
p = sys.argv[1]
t = open(p).read()
t = re.sub(r'\nrelease_config\s*\{[^}]*\}\n', '\n', t)
t = re.sub(r'\nbuild_config\s*\{[^}]*\}\n', '\n', t)
t = re.sub(r'\n{3,}', '\n\n', t).rstrip('\n') + '\n'
open(p, 'w').write(t)
PY
    echo "  release_config_map.textproto: removed release_config/build_config"
    CHANGED=1
fi

COMMON="$V/vars/common"
if [ -f "$COMMON" ] && grep -q '^readonly os_branch=lineage-24.0' "$COMMON"; then
    sed -i 's/^readonly os_branch=lineage-24\.0$/readonly os_branch=lineage-24.2/' "$COMMON"
    echo "  vars/common: os_branch -> lineage-24.2"
    CHANGED=1
fi

if [ "$CHANGED" = "0" ]; then
    echo "vendor/lineage already fixed"
    exit 0
fi

if [ "$MODE" = "commit" ]; then
    git -C "$V" add release/release_config_map.textproto vars/common 2>/dev/null || true
    git -C "$V" commit -q -m "lineage: Adapt release config and branch for QPR2" \
        -m "QPR2 dropped the release_config/build_config blocks from ReleaseConfigMap, so drop them here and point os_branch at 24.2."
    echo "  committed in vendor/lineage"
else
    echo "  left uncommitted in vendor/lineage"
fi
