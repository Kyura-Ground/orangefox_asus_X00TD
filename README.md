# OrangeFox for ASUS ZenFone Max Pro M1

Branch `fox_12.1-4.4` targets the X00TD Android 16/17 device layout
with kernel 4.4, physical system/vendor partitions, and FBEv1 Qualcomm ICE.
Build it with the OrangeFox **12.1 source base**, independently of the
Android version installed on the phone.

The existing `OrangeFox` branch is the separate 4.19 / dynamic-partition
configuration. Its recovery images are not interchangeable with this tree.

## Build

Sync a separate OrangeFox checkout using the official sync script:

```sh
git clone https://gitlab.com/OrangeFox/sync.git OrangeFox_sync
cd OrangeFox_sync
./orangefox_sync.sh --branch 12.1 --path ~/fox_12.1
cd ~/fox_12.1
git clone --branch fox_12.1-4.4 \
    https://github.com/Kyura-Ground/orangefox_asus_X00TD.git device/asus/X00TD
BUILD_JOBS=192 bash device/asus/X00TD/script.sh
```

The sync script supplies `device/qcom/common` and `device/qcom/twrp-common`.
The device build script loads the OrangeFox exports, applies the retained
GUI lifetime and crash-dumper patches, and checks the packaged recovery.
Output is in `out/target/product/X00TD/`.

The default prebuilt kernel is the unmodified `Image.gz-dtb` from
[CircleCI pipeline 377](https://app.circleci.com/pipelines/gh/Kyura-Ground/cooking-kernel/377).
Its exact source revision and SHA-256 are recorded in `prebuilt/`.
No AnyKernel installation or boot-image patch is involved.

To compile the kernel inline instead:

```sh
git clone --branch lineage-23.2 \
    https://github.com/Kyura-Ground/android_kernel_asus_sdm660.git kernel/asus/sdm660
X00TD_BUILD_KERNEL_FROM_SOURCE=true BUILD_JOBS=192 bash device/asus/X00TD/script.sh
```

## Layout and encryption

- Boot header v0, 4096-byte pages, appended DTB, dedicated 64 MiB recovery.
- Physical `system` and `vendor`; no retrofit super or fastbootd.
- Ext4 userdata with `fileencryption=ice`, matching the ROM fstab.
- Recovery uses its own `/metadata` tmpfs. It leaves `logdump` untouched,
  including on ROM builds that use it for persistent metadata.
- Qualcomm Keymaster 3.0 / Gatekeeper 1.0 binaries come from the 4.4 vendor
  tree; `proprietary-files.txt` records their origin and hashes.
- The image header advertises Android 17.0.0. The bootloader passes this
  value to Keymaster before recovery runs; changing runtime properties alone
  does not fix an older image header. Decryption preparation still reads
  the installed ROM's version and patch levels.
- `TW_USE_FSCRYPT_POLICY=2` selects the current TWRP policy-union API; it does
  not select an FBEv2 userdata policy. The fstab still requests FBEv1 ICE.
- OrangeFox ROM encryption/verity patching is disabled.

Full recovery compilation and device tests remain required. Test recovery
startup, touch/brightness, ADB/sideload/MTP, PIN-protected userdata decryption,
and installation before treating a source build as ready. The header-only
Android 17 hotfix passed startup and FBE initialization on the device.
Both fully unset headers and OS-version-only unset headers failed Keymaster
configuration with error -38. Android 16 compatibility of the shared static
image remains unverified; do not treat the Android 17 result as proof for 16.

References: [OrangeFox X00T](https://gitlab.com/OrangeFox/device/x00t),
[TeamWin X00T](https://github.com/TeamWin/android_device_asus_X00T),
[OrangeFox build guide](https://wiki.orangefox.tech/en/dev/building).
