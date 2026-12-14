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
- `merge-qpr2.sh` — mandatory: merge QPR2 into the LineageOS forks
- `resolve/` — the known-good conflict resolution used by `merge-qpr2.sh`
- `patches/` — the local fixes needed to build the merged tree
- `sync.sh` — initialise, sync and merge in one go
- `apply.sh` — apply the patches to a synced tree

## Quick start

```sh
git clone https://github.com/rofikkerneldev/aospearly.git
cd aospearly

./sync.sh ~/los24.2        # repo init + sync + QPR2 merge (all-in-one)
./apply.sh ~/los24.2       # apply the patches onto the merged tree

cd ~/los24.2
source build/envsetup.sh
lunch lineage_timelm-cp4a-eng
mka bacon
```

`sync.sh` initialises from `lineage-24.0` (the branch LineageOS actually
publishes today) and overlays `manifest/qpr2-early.xml`. Do **not** use
`repo init -b lineage-24.2` yet — the GitHub manifest branch with that
name still points at the old 24.0 content.

### The QPR2 merge is mandatory

`qpr2-early.xml` only pins the **AOSP** remote to `android-17.0.0_r2`.
The LineageOS forks — `bionic`, `build/make`, `build/soong`,
`frameworks/av`, `system/core`, `packages/modules/Bluetooth` — are still
synced from `lineage-24.0`, i.e. **before** QPR2. The patches in
`patches/` were written on those forks *after* the merge, so a plain
`repo sync` alone will not build them:

```
deleted in HEAD and modified in ...   # bionic, build/soong: file added by QPR2
```

`sync.sh` therefore runs `merge-qpr2.sh` for you. It fetches the QPR2
merge commit for each fork from the LineageOS GitHub mirror and applies
`resolve/<repo>.tar.gz` to settle the conflicts (up to 48 in
`Bluetooth`). To run it by hand:

```sh
./merge-qpr2.sh ~/los24.2          # all six repos
./merge-qpr2.sh ~/los24.2 bionic   # one repo
```

The tarballs were generated against these `lineage-24.0` tips. They have
not moved since; if they ever do, `merge-qpr2.sh` refuses to commit a
merge that still contains `<<<<<<<` markers and tells you which files
need attention:

| Repo | `lineage-24.0` | QPR2 commit merged |
|---|---|---|
| bionic | `ff3bb041` | `1e1721d7` |
| build/make | `90d00638` | `db2af427` |
| build/soong | `e25cd8c9` | `dd2b84ae` |
| frameworks/av | `a4cbc7ea` | `358ba8a2` |
| system/core | `65d661b1` | `f27a8b52` |
| packages/modules/Bluetooth | `c5517a65` | `7b79fed7` |

### Release config

QPR2 removed the `release_config {}` / `build_config {}` blocks from the
release config map, so the stock 24.0 `vendor/lineage` aborts with
`unknown field: release_config`. `sync.sh` runs `fix-vendor-lineage.sh`,
which drops those blocks and points `os_branch` at `lineage-24.2`. Run it
by hand with `./fix-vendor-lineage.sh ~/los24.2`.

## Patch sets

| Directory | Project | What it does |
|---|---|---|
| `patches/frameworks_av/` | `frameworks/av` | tolerate kernels without binder freeze notifications; adapt Wi-Fi display to `MediaSurfaceType` |
| `patches/system_core/` | `system/core` | `init`: use `StrCat` instead of `StringPrintf` |
| `patches/packages_modules_Bluetooth/` | `packages/modules/Bluetooth` | replace removed `osi_property_get_int32` |
| `patches/bionic/` | `bionic` | expose libstdc++ headers to vendor/product/ramdisk/recovery |
| `patches/build_soong/` | `build/soong` | allowlist the kernel build env vars |
| `patches/build_make/` | `build/make` | drop a missing supplemental security patches file |



## Requirements

- A Linux host with the usual AOSP build dependencies
- `repo` 
- **~250 GB** free disk for a full tree

## License

The scripts and repository glue are **GPL-3.0-or-later** (see `LICENSE`).

The patches in `patches/` are derived from AOSP/LineageOS and remain under
their upstream licenses: **Apache-2.0** for the framework and build-system
projects, **GPL-2.0** for kernel-related changes.

## Support

Pre-release snapshot, no guarantees. Issues and reports are welcome; please
say which device and which commit you were on.
