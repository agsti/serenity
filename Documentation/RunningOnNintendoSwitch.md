# Running Serenity on Nintendo Switch

Serenity's Nintendo Switch support is experimental.

The current target is a first-boot proof of life through Hekate's L4T boot path.
Text mode is the known-good fallback and graphical portrait mode is available
for testing WindowServer on the bootloader-provided framebuffer.

## Requirements

- A Nintendo Switch that can launch Hekate.
- Hekate with Nyx.
- An SD card that Hekate can read.
- `dtc` and `mkimage` installed on the build host.
- A Switchroot L4T boot directory containing `bl31.bin`, `bl33.bin`,
  `boot.scr`, `initramfs`, and `nx-plat.dtimg`.
- An ext2 Serenity root filesystem on the SD card.

## Build

From the Serenity source tree:

```console
Meta/serenity.sh build aarch64
SWITCH_ROOTDEV=mmcblk0p2 \
SWITCHROOT_BOOTSTACK_DIR=/path/to/switchroot/ubuntu-jammy \
ninja -C Build/aarch64 switch-first-boot-package
```

The package is written to:

```text
Build/aarch64/switch_first_boot
```

## SD Card Layout

Copy the contents of `Build/aarch64/switch_first_boot` to the root of the Switch SD card.

The generated layout includes:

```text
/switchroot/serenity/Image
/switchroot/serenity/uImage
/switchroot/serenity/tegra210-nintendo-switch-serenity.dtb
/switchroot/serenity/bl31.bin
/switchroot/serenity/bl33.bin
/switchroot/serenity/boot.scr
/switchroot/serenity/initramfs
/switchroot/serenity/nx-plat.dtimg
/bootloader/ini/serenity.ini
```

## Boot

In Hekate, open `More Configs`.

Launch `SerenityOS Text Mode` for the known-good shell path.

Launch `SerenityOS Graphical Portrait` to try graphical userspace on the
native 720x1280 framebuffer. This mode intentionally uses portrait orientation;
landscape output requires a rotated framebuffer path that is not implemented
yet.

## Current Limits

- No native Switch display controller driver; graphical portrait mode relies on
  the framebuffer initialized by Hekate/Switchroot.
- No USB, Joy-Con, touchscreen, Wi-Fi, audio, battery, fan, sleep, or charging support.
- Graphical mode may be display-only until input support is added.
- Failures before framebuffer console setup may appear as a black screen.
