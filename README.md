# aospearly

Early Android 17 / LineageOS 24.x (**QPR2**, `android-17.0.0_r2`) working
tree — patches and a sync/apply toolchain for people who want to build
before LineageOS opens the `lineage-24.2` branches.

Built and boot-tested on **LG V60 ThinQ (timelm, sm8250)**. The patches are
generic (framework / build-system), so other devices should work too, but
only timelm is verified.

## Status

As of **2026-12-13** LineageOS has not yet published a `lineage-24.2`
branch on Gerrit, and the Core QPR2 merges are still `NEW` (not merged).
This repository is the early tree that fills that gap.

- `manifest/qpr2-early.xml` — the QPR2 project pins used to sync the tree
- `patches/` — the local fixes needed to build the merged tree
- `sync.sh` — initialise and sync a tree
- `apply.sh` — apply the patches, keeping original authorship

## Quick start

```sh
git clone https://github.com/rofikkerneldev/aospearly.git
cd aospearly

./sync.sh ~/los24.2        # repo init + sync with the QPR2 manifest
./apply.sh ~/los24.2       # apply the patches onto the synced tree

cd ~/los24.2
source build/envsetup.sh
lunch lineage_timelm-cp4a-eng
mka bacon
```

`apply.sh` uses `git am --3way`, so the commits keep their original
author. That matters: if you push the result to Gerrit later, the
attribution stays with the original author, not whoever pushed it.

`sync.sh` initialises from `lineage-24.0` (the branch LineageOS actually
publishes today) and overlays `manifest/qpr2-early.xml`. Do **not** use
`repo init -b lineage-24.2` yet — the GitHub manifest branch with that
name still points at the old 24.0 content.

## Patch sets

| Directory | Project | What it does |
|---|---|---|
| `patches/frameworks_av/` | `frameworks/av` | tolerate kernels without binder freeze notifications; adapt Wi-Fi display to `MediaSurfaceType` |
| `patches/system_core/` | `system/core` | `init`: use `StrCat` instead of `StringPrintf` |
| `patches/packages_modules_Bluetooth/` | `packages/modules/Bluetooth` | replace removed `osi_property_get_int32` |
| `patches/bionic/` | `bionic` | expose libstdc++ headers to vendor/product/ramdisk/recovery |
| `patches/build_soong/` | `build/soong` | allowlist the kernel build env vars |
| `patches/build_make/` | `build/make` | drop a missing supplemental security patches file |

Each patch is a normal `git am` mailbox commit with a `Change-Id`, so it
can be pushed to Gerrit once the branch opens.

## Requirements

- A Linux host with the usual AOSP build dependencies
- `repo` from https://storage.googleapis.com/git-repo-downloads/repo
- **~250 GB** free disk for a full tree

## License

The scripts and repository glue are **GPL-3.0-or-later** (see `LICENSE`).

The patches in `patches/` are derived from AOSP/LineageOS and remain under
their upstream licenses: **Apache-2.0** for the framework and build-system
projects, **GPL-2.0** for kernel-related changes.

## Support

Pre-release snapshot, no guarantees. Issues and reports are welcome; please
say which device and which commit you were on.
