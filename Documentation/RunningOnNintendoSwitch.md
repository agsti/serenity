# Running Serenity on Nintendo Switch

Serenity's Nintendo Switch support is experimental.

The current target is a first-boot proof of life through Hekate's L4T boot path. It is expected to show early Serenity boot or panic text on the built-in screen. It is not expected to mount a root filesystem or reach the desktop.

## Requirements

- A Nintendo Switch that can launch Hekate.
- Hekate with Nyx.
- An SD card that Hekate can read.
- `dtc` installed on the build host.
- No UART access is required for this first milestone.

## Build

From the Serenity source tree:

```console
Meta/serenity.sh build aarch64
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
/serenity/Image
/serenity/tegra210-nintendo-switch-serenity.dtb
/serenity/extlinux/extlinux.conf
/bootloader/ini/serenity.ini
```

## Boot

In Hekate, open `More Configs` and launch `SerenityOS First Boot`.

Expected result:

- Hekate starts the L4T boot flow.
- Serenity reaches its AArch64 kernel entry.
- The Switch screen shows early Serenity boot or panic text.

## Current Limits

- No native Switch display controller driver.
- No SD/eMMC driver for mounting a Serenity root filesystem.
- No USB, Joy-Con, touchscreen, Wi-Fi, audio, battery, fan, sleep, or charging support.
- Failures before framebuffer console setup may appear as a black screen.
