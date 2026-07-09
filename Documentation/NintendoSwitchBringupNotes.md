# Nintendo Switch Bring-up Notes

These notes summarize the first SerenityOS-on-Switch boot investigation.
They are intentionally more detailed than the user-facing run instructions and
include temporary debug probes, failed assumptions, and current unknowns.

## Goal

The current known-good milestone is a Nintendo Switch boot through Hekate's L4T
flow into a Serenity text shell:

- Hekate launches the Switchroot L4T boot stack.
- U-Boot loads a Serenity AArch64 image.
- Serenity initializes the Switch framebuffer handoff and SDHCI controller.
- Serenity mounts the ext2 root filesystem from the SD card.
- `/bin/init` starts SystemServer in text mode and reaches Shell.

Known-good milestone:
Hekate/L4T -> U-Boot -> Serenity uImage -> Switchroot DTB -> SDHCI -> ext2
root -> /bin/init -> SystemServer text mode -> Shell.

Keep a `system_mode=text` Hekate entry as the known-good fallback. A separate
graphical portrait entry can omit `system_mode=text` and pass
`graphics_subsystem_mode=limited` to test WindowServer on the
bootloader-provided framebuffer.

## Committed Serenity Changes

The branch currently contains these relevant committed changes:

- `Kernel: Add Nintendo Switch AArch64 platform stub`
  - Adds `Kernel::nintendo_switch_platform_init()`.
  - Registers `nintendo,nintendo-switch` and `nvidia,tegra210`.
  - Adds the Switch platform init source to the AArch64 kernel build.
  - Adds `LINKER:-z,max-page-size=4096` for the AArch64 kernel link.
- `Meta: Add Nintendo Switch first-boot device tree`
  - Adds `Meta/Switch/serenity-switch.dts`.
  - Defines 4 GiB RAM at `0x80000000`.
  - Reserves a framebuffer region at `0xc0400000`.
  - Adds a root-level `simple-framebuffer` node so Serenity's current
    devicetree scanner can discover it.
- `Meta: Add Switch first boot package target`
  - Adds `switch-first-boot-package`.
  - The original committed form used `/serenity/Image` and `extlinux.conf`.
  - Later investigation showed this is not compatible with the Jammy
    Switchroot bootstack described below.
- `Documentation: Add Nintendo Switch first boot notes`
  - Adds first-pass user-facing instructions.
  - This page should be updated once the Switchroot-style package layout is
    settled.
- `Kernel: Use 4K max page size for EFI prekernel`
  - Fixes the same GNU ld `MAXPAGESIZE` issue for `EFIPrekernel`.
- `Kernel: Add AArch64 Linux image header`
  - Adds an ARM64 Linux Image-style header to `Kernel.bin`.
  - Header fields currently include:
    - `text_offset = 0x80000`
    - `image_size = 0x4000000`
    - magic `ARMd` at offset `0x38`

## Host Tools

These packages are needed for the current package flow:

```sh
sudo apt install device-tree-compiler u-boot-tools
```

`device-tree-compiler` provides `dtc`.
`u-boot-tools` provides `mkimage`.

## Hekate And Switchroot Files

The Hekate zip must be copied to the SD root so these files exist:

```text
/bootloader/sys/libsys_lp0.bso
/bootloader/sys/libsys_minerva.bso
/bootloader/sys/nyx.bin
/bootloader/sys/res.pak
```

If those are missing, Hekate shows messages like:

```text
missing lp0 (sleep) lib
missing minerva lib
update bootloader folder
```

The Switchroot Jammy package layout observed locally was:

```text
bootloader/ini/L4T-jammy.ini
switchroot/ubuntu-jammy/bl31.bin
switchroot/ubuntu-jammy/bl33.bin
switchroot/ubuntu-jammy/boot.scr
switchroot/ubuntu-jammy/initramfs
switchroot/ubuntu-jammy/nx-plat.dtimg
switchroot/ubuntu-jammy/uImage
```

Hekate's `l4t=1` path requires `bl31.bin`. Without it, Hekate reports:

```text
L4T error: BL31 missing
failed to launch L4T
```

## Important Bootstack Finding

The initial Serenity package used:

```text
/serenity/Image
/serenity/tegra210-nintendo-switch-serenity.dtb
/serenity/extlinux/extlinux.conf
```

That layout does not match the observed Switchroot Jammy bootstack.

The Jammy `boot.scr` loads these files from `${boot_dir}`:

```text
uImage
initramfs
nx-plat.dtimg
```

It sets:

```text
kernload=0xA0000000
initaddr=0x92000000
fdtrload=0xA8000000
fdtraddr=0x8d000000
```

Then it runs:

```text
bootm ${kernload} ${initaddr} ${fdtraddr}
```

The working local package experiment therefore changed the package layout to:

```text
/bootloader/ini/serenity.ini
/switchroot/serenity/bl31.bin
/switchroot/serenity/bl33.bin
/switchroot/serenity/boot.scr
/switchroot/serenity/initramfs
/switchroot/serenity/nx-plat.dtimg
/switchroot/serenity/uImage
/switchroot/serenity/Image
/switchroot/serenity/tegra210-nintendo-switch-serenity.dtb
```

The package now emits two Hekate entries. The known-good text entry uses:

```ini
[SerenityOS Text Mode]
l4t=1
boot_prefixes=/switchroot/serenity/
id=SWR-SER
rootdev=mmcblk0p2
bootargs_extra=init=/bin/init system_mode=text
r2p_action=normal
fbconsole=0
uart_port=0
```

The experimental graphical portrait entry uses the same boot files but asks the
kernel to use only the preinitialized framebuffer:

```ini
[SerenityOS Graphical Portrait]
l4t=1
boot_prefixes=/switchroot/serenity/
id=SWR-SGP
rootdev=mmcblk0p2
bootargs_extra=init=/bin/init graphics_subsystem_mode=limited
r2p_action=normal
fbconsole=0
uart_port=0
```

The local packaging command was:

```sh
SWITCH_ROOTDEV=mmcblk0p2 \
SWITCHROOT_BOOTSTACK_DIR=/path/to/switchroot/ubuntu-jammy \
ninja -C Build/aarch64 switch-first-boot-package
```

The package script consumes these external bootstack files from
`SWITCHROOT_BOOTSTACK_DIR`:

```text
bl31.bin
bl33.bin
boot.scr
initramfs
nx-plat.dtimg
```

These files are not Serenity-owned and should not be vendored into the repo.

## SD Root Filesystem

The known-good SD layout is:

```text
Partition 1: FAT32 Switchroot/Hekate boot files.
Partition 2: ext2 Serenity root filesystem.
Generated Hekate config must set rootdev=mmcblk0p2.
```

Build and refresh the ext2 root filesystem from the host with:

```sh
ninja -C Build/aarch64 install
sudo mount /dev/sda2 Build/aarch64/mnt
cd Build/aarch64
sudo -E env \
  SERENITY_SOURCE_DIR=/home/gus/projects/serenity \
  SERENITY_ARCH=aarch64 \
  SERENITY_TOOLCHAIN=GNU \
  ../../Meta/build-root-filesystem.sh
cd /home/gus/projects/serenity
sudo umount Build/aarch64/mnt
```

## Current Debug State

The temporary halt in `Kernel/Arch/aarch64/boot.S` has been removed. The
kernel now continues through the normal AArch64 entry path after the ARM64
Image header branch.

The first probe halted immediately after the ARM64 Image header branch. Result:

- The Switch hung instead of returning to Hekate.
- This proves the L4T/U-Boot chain reached Serenity's image.

The later framebuffer probe used this guessed address:

```text
framebuffer paddr = 0xc0400000
size              = 0x003c0000
pixel value       = 0xffff00ff
```

That address is not the framebuffer advertised by the Switchroot Jammy boot
flow. The extracted `nx-plat.dtimg` DTBs do not include a `simple-framebuffer`
node, and the copied `boot.scr` ignores Serenity's generated
`tegra210-nintendo-switch-serenity.dtb`. Instead, the Switchroot boot script
sets:

```text
tegra_fbmem=0x400000@0xf5a00000
```

The current Serenity Switch platform init publishes that framebuffer to the
existing boot framebuffer console path as:

```text
paddr  = 0xf5a00000
width  = 720
height = 1280
pitch  = 2880
format = BGRx8888
```

This matches Hekate's native portrait framebuffer layout for the built-in
panel. Hekate draws landscape content by rotating writes into this layout
instead of by exposing a conventional `1280 * 4` byte pitch. If Serenity
describes the buffer as `1280x720` with pitch `5120`, early console clearing
and glyph writes run past each displayed row and produce garbage on the right
side of the screen.

## Observed Results

So far:

- Missing Hekate support libraries were fixed by copying the matching Hekate
  `bootloader/` folder to the SD root.
- Missing `BL31` was fixed by using Switchroot L4T bootstack files.
- Raw `/serenity/Image` plus `extlinux.conf` black-screened and returned to
  Hekate.
- Adding an ARM64 Image header did not fix that old layout.
- Switching to the Jammy-style `uImage` layout made the immediate-halt probe
  hang, proving Serenity image entry.
- The framebuffer color-fill probe was removed so the kernel can continue into
  normal init and use the Switchroot-advertised framebuffer for early console
  output.

## Current Best Hypotheses

Known:

- Hekate's L4T path is usable.
- The Switchroot Jammy bootstack must be treated as U-Boot `bootm` flow, not as
  plain extlinux `Image` flow.
- Serenity's raw `Kernel.bin` needs boot-protocol wrapping for this stack.
- U-Boot `uImage` at load/entry address `0x80200000` reaches Serenity's first
  instructions.
- The Switchroot DT image does not appear to provide `simple-framebuffer`;
  framebuffer handoff currently comes from the Switchroot `tegra_fbmem`
  bootarg convention.
- The Switchroot/Hekate framebuffer memory layout is native portrait
  `720x1280`, pitch `720 * 4`, even though the user-facing display is normally
  treated as landscape `1280x720`.
- The Switchroot DTB uses `compatible = "arm,cortex-a15-gic"` for the GICv2
  controller and describes the CPU-interface MMIO span as `0x100` bytes. That
  covers the registers Serenity currently uses, including `GICC_IIDR` at
  offset `0xfc`; it does not cover the optional deactivate interrupt register
  at `0x1000`.
- The Switchroot boot script passes Linux-style storage roots such as
  `root=/dev/mmcblk0p2`. Serenity now accepts that spelling during boot-device
  resolution by treating it as SD controller 0, card 0, partition 1
  (`sd0:0:0;part1` in Serenity's native addressing).
- The Switchroot DTB exposes the external SD-card slot as root-level
  `sdhci@700b0000`, compatible `nvidia,tegra210-sdhci`, with `status = "okay"`
  and `max-clk-limit = <208000000>`. Serenity now has a minimal
  Nintendo Switch SDHCI devicetree driver that maps this controller and
  registers it with `StorageManagement`.

Unknown:

- Whether Serenity should grow a rotated boot framebuffer console for this
  path, or whether the first milestone can tolerate portrait-orientation
  output.
- Whether U-Boot can be made to pass Serenity's DTB directly, or whether we
  should patch the Switchroot DT in `boot.scr`.
- Whether Hekate/U-Boot leaves the Tegra SDHCI clock, reset, power, and pinmux
  state usable enough for Serenity's generic SDHCI initialization. The minimal
  driver currently uses the DT `max-clk-limit` as the SD host clock because
  Serenity does not yet have a Tegra CAR/reset/pinctrl driver.

## Useful Commands

Build the AArch64 kernel only:

```sh
ninja -C Build/aarch64 Kernel/Kernel.bin
```

Build the Switch package with the Switchroot bootstack and ext2 root partition:

```sh
SWITCH_ROOTDEV=mmcblk0p2 \
SWITCHROOT_BOOTSTACK_DIR=/path/to/switchroot/ubuntu-jammy \
ninja -C Build/aarch64 switch-first-boot-package
```

Check the packaged U-Boot image:

```sh
file Build/aarch64/switch_first_boot/switchroot/serenity/uImage
```

Check the ARM64 Image header inside the raw image:

```sh
xxd -g 1 -l 80 Build/aarch64/switch_first_boot/switchroot/serenity/Image
```

Expected magic at offset `0x38`:

```text
41 52 4d 64
```

Inspect likely Switchroot DT files:

```sh
find /path/to/sd -iname '*.dtb' -o -iname '*.dtbo' -o -iname '*.dtimg'
```

Inspect a DTB:

```sh
dtc -I dtb -O dts /path/to/file.dtb | rg -n "framebuffer|simple-framebuffer|width|height|stride|c040|f5a0"
```

## Remaining Work

- Test graphical portrait mode on hardware and collect the first WindowServer
  failure, if any.
- Add a rotated framebuffer connector for landscape `1280x720` output on top
  of the Switch's portrait memory layout.
- Add native Tegra display support so Serenity does not depend on Hekate's
  preinitialized framebuffer.
- Replace bootloader-provided Tegra SDHCI state with native clock, reset,
  pinctrl, and power management drivers.
