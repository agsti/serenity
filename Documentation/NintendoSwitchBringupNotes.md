# Nintendo Switch Bring-up Notes

These notes summarize the first SerenityOS-on-Switch boot investigation.
They are intentionally more detailed than the user-facing run instructions and
include temporary debug probes, failed assumptions, and current unknowns.

## Goal

The current milestone is a proof of life on a Nintendo Switch through Hekate's
L4T boot flow:

- Hekate launches the Switchroot L4T boot stack.
- U-Boot loads a Serenity AArch64 image.
- Serenity reaches its first AArch64 instructions.
- With no UART available, early progress must be visible on the screen or
  inferred from boot behavior.

This is not yet expected to mount a root filesystem, use SD/eMMC from Serenity,
or reach the desktop.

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

The updated `serenity.ini` used:

```ini
[SerenityOS First Boot]
l4t=1
boot_prefixes=/switchroot/serenity/
id=SWR-SER
r2p_action=normal
fbconsole=0
uart_port=0
```

The local packaging command was:

```sh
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

## Current Debug Probes

There are temporary debug changes in `Kernel/Arch/aarch64/boot.S`.

The first probe halted immediately after the ARM64 Image header branch. Result:

- The Switch hung instead of returning to Hekate.
- This proves the L4T/U-Boot chain reached Serenity's image.

The current probe writes a solid color to the guessed framebuffer before any
MPIDR/core check, then halts:

```text
framebuffer paddr = 0xc0400000
size              = 0x003c0000
pixel value       = 0xffff00ff
```

Expected interpretations:

- Solid color and hang:
  - Serenity entry works.
  - The guessed framebuffer address is visible.
- Black screen and hang:
  - Serenity entry works.
  - The guessed framebuffer address is wrong, not visible, or display scanout
    is not preserved by the bootstack.
- Black screen and return to Hekate:
  - L4T/U-Boot failed before useful Serenity execution, or a reset path fired.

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
- The next active test is the framebuffer color-fill probe.

## Current Best Hypotheses

Known:

- Hekate's L4T path is usable.
- The Switchroot Jammy bootstack must be treated as U-Boot `bootm` flow, not as
  plain extlinux `Image` flow.
- Serenity's raw `Kernel.bin` needs boot-protocol wrapping for this stack.
- U-Boot `uImage` at load/entry address `0x80200000` reaches Serenity's first
  instructions.

Unknown:

- Whether `0xc0400000` is the visible framebuffer for this boot path.
- Whether the Switchroot DT image contains a usable simple framebuffer node.
- Whether U-Boot can be made to pass Serenity's DTB directly, or whether we
  should patch the Switchroot DT in `boot.scr`.
- Whether Serenity can continue past early entry without Switch-specific timer,
  interrupt, memory-map, or MMU assumptions failing.

## Useful Commands

Build the AArch64 kernel only:

```sh
cmake --build Build/aarch64 --target Kernel
```

Build the Switch package with the Switchroot bootstack:

```sh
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

## Next Steps

1. Boot the current framebuffer color-fill probe.
2. If it hangs black, inspect or extract the effective Switchroot DT from
   `nx-plat.dtimg` to find the actual framebuffer address.
3. Replace the guessed `0xc0400000` in the probe and DTS with the real scanout
   buffer, or modify `boot.scr` to reserve/pass a known simple framebuffer.
4. Once screen output is confirmed, remove the probe and let Serenity continue
   into `pre_init`.
5. If it hangs or resets after removing the probe, add the next visual progress
   markers in early AArch64 init stages.
