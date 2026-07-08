# Nintendo Switch First Boot Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the minimum SerenityOS changes and boot artifacts needed to show early Serenity kernel text on a Nintendo Switch screen.

**Architecture:** Add a Nintendo Switch/Tegra210 AArch64 platform stub that is selected from the flattened device tree. Package the existing AArch64 `Kernel.bin` with a Serenity-owned Switch DTS/DTB and a Hekate L4T-style SD layout that exposes a `simple-framebuffer` node for early visible output.

**Tech Stack:** SerenityOS kernel C++, CMake/Ninja, flattened device tree/DTS, `dtc`, Hekate L4T boot configuration.

## Global Constraints

- The target boot path is Hekate's Linux-style AArch64 boot flow.
- The user does not have UART access, so serial-only output is not useful for this milestone.
- Atmosphere can be used as a behavioral reference for Switch hardware, but code must not be copied into SerenityOS because of license incompatibility.
- The first milestone should avoid Switch display controller bring-up inside SerenityOS.
- The first milestone should avoid SD/eMMC, USB, Joy-Con, GPU acceleration, battery, fan, sleep, and power-management work.
- The first implementation should produce or document `Build/aarch64/Kernel/Kernel.bin`, a Switch-compatible DTB, and a Hekate boot entry snippet.
- Hardware verification is manual: boot via Hekate and check for visible Serenity text.

---

## File Structure

- `Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp`: Switch platform stub. It must not initialize display, SD/eMMC, USB, or power hardware.
- `Kernel/Arch/aarch64/PlatformInit.h`: declaration for `nintendo_switch_platform_init(StringView)`.
- `Kernel/Firmware/DeviceTree/PlatformInit.cpp`: compatible-string dispatch for `nintendo,nintendo-switch` and `nvidia,tegra210`.
- `Kernel/CMakeLists.txt`: include the new AArch64 platform source and add the optional Switch package target.
- `Meta/Switch/serenity-switch.dts`: minimal Serenity-owned DT source for first boot.
- `Meta/build-image-switch.sh`: package `Kernel.bin`, compile the DTB with `dtc`, and write a Hekate/L4T-style file layout under `Build/aarch64/switch_first_boot`.
- `Documentation/RunningOnNintendoSwitch.md`: manual boot instructions and known first-boot limits.

---

### Task 1: Add The Nintendo Switch Platform Stub

**Files:**
- Create: `Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp`
- Modify: `Kernel/Arch/aarch64/PlatformInit.h`
- Modify: `Kernel/Firmware/DeviceTree/PlatformInit.cpp`
- Modify: `Kernel/CMakeLists.txt`

**Interfaces:**
- Consumes: `void Kernel::DeviceTree::run_platform_init()` from `Kernel/Firmware/DeviceTree/PlatformInit.cpp`.
- Produces: `void Kernel::nintendo_switch_platform_init(StringView compatible_string)`.

- [ ] **Step 1: Confirm the platform is not registered yet**

Run:

```sh
rg -n "nintendo_switch_platform_init|nintendo,nintendo-switch|nvidia,tegra210" Kernel/Arch/aarch64 Kernel/Firmware/DeviceTree Kernel/CMakeLists.txt
```

Expected: no matches.

- [ ] **Step 2: Add the platform declaration**

Edit `Kernel/Arch/aarch64/PlatformInit.h` so the declarations become:

```cpp
namespace Kernel {

void raspberry_pi_3_4_platform_init(StringView compatible_string);
void raspberry_pi_5_platform_init(StringView compatible_string);
void nintendo_switch_platform_init(StringView compatible_string);
void virt_platform_init(StringView compatible_string);

}
```

- [ ] **Step 3: Add the platform implementation**

Create `Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp`:

```cpp
/*
 * Copyright (c) 2026, the SerenityOS developers.
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include <Kernel/Arch/aarch64/PlatformInit.h>

namespace Kernel {

void nintendo_switch_platform_init(StringView)
{
    // First-boot target: Hekate prepares display state and passes a simple-framebuffer node.
    // Keep this stub side-effect free until Serenity has native Tegra210 drivers.
}

}
```

- [ ] **Step 4: Register Switch compatible strings**

Edit `Kernel/Firmware/DeviceTree/PlatformInit.cpp` and add the Switch entries inside `s_platform_init_table`, before the generic `linux,dummy-virt` entry:

```cpp
static constinit auto const s_platform_init_table = to_array<PlatformInitTableEntry>({
#if ARCH(AARCH64)
    { "nintendo,nintendo-switch"sv, nintendo_switch_platform_init },
    { "nvidia,tegra210"sv, nintendo_switch_platform_init },
    { "linux,dummy-virt"sv, virt_platform_init },
    { "raspberrypi,3-model-b"sv, raspberry_pi_3_4_platform_init },
    { "raspberrypi,4-model-b"sv, raspberry_pi_3_4_platform_init },
    { "raspberrypi,5-model-b"sv, raspberry_pi_5_platform_init },
#endif
});
```

- [ ] **Step 5: Add the file to the AArch64 kernel build**

Edit `Kernel/CMakeLists.txt` in the `if ("${SERENITY_ARCH}" STREQUAL "aarch64")` source list and add:

```cmake
        Arch/aarch64/PlatformInit/NintendoSwitch.cpp
```

Place it next to the existing platform init sources:

```cmake
        Arch/aarch64/PlatformInit/NintendoSwitch.cpp
        Arch/aarch64/PlatformInit/RaspberryPi.cpp
        Arch/aarch64/PlatformInit/Virt.cpp
```

- [ ] **Step 6: Verify registration by inspection**

Run:

```sh
rg -n "nintendo_switch_platform_init|nintendo,nintendo-switch|nvidia,tegra210" Kernel/Arch/aarch64 Kernel/Firmware/DeviceTree Kernel/CMakeLists.txt
```

Expected:

```text
Kernel/Arch/aarch64/PlatformInit.h
Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp
Kernel/Firmware/DeviceTree/PlatformInit.cpp
Kernel/CMakeLists.txt
```

- [ ] **Step 7: Build the kernel**

Run:

```sh
Meta/serenity.sh build aarch64
```

Expected: build succeeds and `Build/aarch64/Kernel/Kernel.bin` exists.

- [ ] **Step 8: Commit**

```sh
git add Kernel/Arch/aarch64/PlatformInit.h Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp Kernel/Firmware/DeviceTree/PlatformInit.cpp Kernel/CMakeLists.txt
git commit -m "Kernel: Add Nintendo Switch AArch64 platform stub"
```

---

### Task 2: Add A Minimal Switch First-Boot Device Tree

**Files:**
- Create: `Meta/Switch/serenity-switch.dts`

**Interfaces:**
- Consumes: Serenity's existing `simple-framebuffer` devicetree driver for compatible string `simple-framebuffer`.
- Produces: a DTS whose compiled DTB can be passed in `x0` by the bootloader.

- [ ] **Step 1: Confirm there is no existing Switch DTS**

Run:

```sh
rg -n "nintendo,nintendo-switch|serenity-switch|simple-framebuffer" Meta Kernel Documentation
```

Expected: no `Meta/Switch/serenity-switch.dts` match.

- [ ] **Step 2: Create the DTS**

Create `Meta/Switch/serenity-switch.dts`:

```dts
/dts-v1/;

/ {
    #address-cells = <2>;
    #size-cells = <2>;

    compatible = "nintendo,nintendo-switch", "nvidia,tegra210";
    model = "Nintendo Switch";

    memory@80000000 {
        device_type = "memory";
        reg = <0x0 0x80000000 0x1 0x00000000>;
    };

    reserved-memory {
        #address-cells = <2>;
        #size-cells = <2>;
        ranges;

        framebuffer@c0400000 {
            reg = <0x0 0xc0400000 0x0 0x003c0000>;
            no-map;
        };
    };

    chosen {
        bootargs = "graphics_subsystem_mode=off serial_debug";

        framebuffer@c0400000 {
            compatible = "simple-framebuffer";
            reg = <0x0 0xc0400000 0x0 0x003c0000>;
            width = <1280>;
            height = <768>;
            stride = <5120>;
            format = "a8r8g8b8";
            status = "okay";
        };
    };
};
```

- [ ] **Step 3: Compile the DTB manually**

Run:

```sh
dtc -I dts -O dtb -o /tmp/serenity-switch.dtb Meta/Switch/serenity-switch.dts
```

Expected: command exits with status 0 and creates `/tmp/serenity-switch.dtb`.

- [ ] **Step 4: Inspect the compiled DTB**

Run:

```sh
dtc -I dtb -O dts /tmp/serenity-switch.dtb | rg -n "nintendo,nintendo-switch|nvidia,tegra210|simple-framebuffer|width|height|stride|a8r8g8b8"
```

Expected output includes all of:

```text
nintendo,nintendo-switch
nvidia,tegra210
simple-framebuffer
width
height
stride
a8r8g8b8
```

- [ ] **Step 5: Commit**

```sh
git add Meta/Switch/serenity-switch.dts
git commit -m "Meta: Add Nintendo Switch first-boot device tree"
```

---

### Task 3: Add A Switch First-Boot Packaging Script And Target

**Files:**
- Create: `Meta/build-image-switch.sh`
- Modify: `CMakeLists.txt`

**Interfaces:**
- Consumes: `Build/aarch64/Kernel/Kernel.bin` and `Meta/Switch/serenity-switch.dts`.
- Produces: `Build/aarch64/switch_first_boot/serenity/Image`, `Build/aarch64/switch_first_boot/serenity/tegra210-nintendo-switch-serenity.dtb`, `Build/aarch64/switch_first_boot/serenity/extlinux/extlinux.conf`, and `Build/aarch64/switch_first_boot/bootloader/ini/serenity.ini`.

- [ ] **Step 1: Confirm no Switch package target exists**

Run:

```sh
rg -n "switch-first-boot|switch_first_boot|build-image-switch" CMakeLists.txt Meta
```

Expected: no matches.

- [ ] **Step 2: Create the packaging script**

Create `Meta/build-image-switch.sh`:

```sh
#!/usr/bin/env bash

set -e

script_path=$(cd -P -- "$(dirname -- "$0")" && pwd -P)

. "${script_path}/shell_include.sh"

if [ "${SERENITY_ARCH:-}" != "aarch64" ]; then
    die "Switch first-boot packaging only supports SERENITY_ARCH=aarch64"
fi

if ! command -v dtc >/dev/null 2>&1; then
    die "dtc is required to build the Switch first-boot DTB"
fi

kernel_bin="${PWD}/Kernel/Kernel.bin"
dts="${SERENITY_SOURCE_DIR}/Meta/Switch/serenity-switch.dts"
output_dir="${PWD}/switch_first_boot"
serenity_dir="${output_dir}/serenity"
extlinux_dir="${serenity_dir}/extlinux"
hekate_ini_dir="${output_dir}/bootloader/ini"

[ -f "${kernel_bin}" ] || die "missing ${kernel_bin}; run Meta/serenity.sh build aarch64 first"
[ -f "${dts}" ] || die "missing ${dts}"

rm -rf "${output_dir}"
mkdir -p "${extlinux_dir}" "${hekate_ini_dir}"

cp "${kernel_bin}" "${serenity_dir}/Image"
dtc -I dts -O dtb -o "${serenity_dir}/tegra210-nintendo-switch-serenity.dtb" "${dts}"

cat >"${extlinux_dir}/extlinux.conf" <<'EOF'
TIMEOUT 1
DEFAULT serenity

LABEL serenity
    MENU LABEL SerenityOS first boot
    LINUX /serenity/Image
    FDT /serenity/tegra210-nintendo-switch-serenity.dtb
    APPEND graphics_subsystem_mode=off serial_debug
EOF

cat >"${hekate_ini_dir}/serenity.ini" <<'EOF'
[SerenityOS First Boot]
l4t=1
boot_prefixes=/serenity/
sld_type=0x31444C53
uart_port=0
EOF

cat >"${output_dir}/README.txt" <<'EOF'
Copy the contents of this directory to the root of the Switch SD card.
In Hekate, open More Configs and launch "SerenityOS First Boot".

Expected first milestone:
- Hekate loads /serenity/Image.
- Hekate passes /serenity/tegra210-nintendo-switch-serenity.dtb.
- Serenity recognizes the Nintendo Switch compatible string.
- Serenity uses the simple-framebuffer node for visible boot or panic text.
EOF

echo "Switch first-boot package written to ${output_dir}"
```

- [ ] **Step 3: Make the script executable**

Run:

```sh
chmod +x Meta/build-image-switch.sh
```

Expected: `test -x Meta/build-image-switch.sh` succeeds.

- [ ] **Step 4: Add the CMake target**

Edit root `CMakeLists.txt` in the existing architecture-specific image target block. Add this after the `raspberry-pi-image` target inside the `elseif("${SERENITY_ARCH}" STREQUAL "aarch64")` branch:

```cmake
    add_custom_target(switch-first-boot-package
        COMMAND "${CMAKE_COMMAND}" -E env ${SHARED_ENV_VARIABLES} "${SerenityOS_SOURCE_DIR}/Meta/build-image-switch.sh"
        BYPRODUCTS ${CMAKE_BINARY_DIR}/switch_first_boot
        USES_TERMINAL
    )
```

- [ ] **Step 5: Run the package target**

Run:

```sh
ninja -C Build/aarch64 switch-first-boot-package
```

Expected output includes:

```text
Switch first-boot package written to
```

Expected files:

```text
Build/aarch64/switch_first_boot/serenity/Image
Build/aarch64/switch_first_boot/serenity/tegra210-nintendo-switch-serenity.dtb
Build/aarch64/switch_first_boot/serenity/extlinux/extlinux.conf
Build/aarch64/switch_first_boot/bootloader/ini/serenity.ini
Build/aarch64/switch_first_boot/README.txt
```

- [ ] **Step 6: Inspect the packaged DTB**

Run:

```sh
dtc -I dtb -O dts Build/aarch64/switch_first_boot/serenity/tegra210-nintendo-switch-serenity.dtb | rg -n "nintendo,nintendo-switch|simple-framebuffer|c0400000"
```

Expected output includes:

```text
nintendo,nintendo-switch
simple-framebuffer
c0400000
```

- [ ] **Step 7: Commit**

```sh
git add Meta/build-image-switch.sh CMakeLists.txt
git commit -m "Meta: Add Switch first boot package target"
```

---

### Task 4: Document The Manual Hekate Boot Flow

**Files:**
- Create: `Documentation/RunningOnNintendoSwitch.md`
- Modify: `Documentation/README.md`

**Interfaces:**
- Consumes: package layout from Task 3.
- Produces: user-facing instructions for copying files and collecting the first hardware result.

- [ ] **Step 1: Create the documentation page**

Create `Documentation/RunningOnNintendoSwitch.md`:

```md
# Running Serenity on Nintendo Switch

Serenity's Nintendo Switch support is experimental.

The current target is a first-boot proof of life through Hekate's L4T boot path. It is expected to show early Serenity boot or panic text on the built-in screen. It is not expected to mount a root filesystem or reach the desktop.

## Requirements

- A Switch that can launch Hekate.
- Hekate with Nyx.
- An SD card readable by Hekate.
- `dtc` installed on the build host.
- No UART is required for this first milestone.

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

The copied files should include:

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
- Serenity enters its AArch64 kernel entry.
- The Switch screen shows Serenity boot or panic text.

## Current Limits

- No native Switch display controller driver.
- No SD/eMMC driver for mounting a Serenity root filesystem.
- No USB, Joy-Con, touchscreen, Wi-Fi, audio, battery, fan, sleep, or charging support.
- Failures before framebuffer console setup may appear as a black screen.
```

- [ ] **Step 2: Link the page from the documentation index**

Edit `Documentation/README.md` and add one bullet near the platform/run documentation entries:

```md
-   [Running On Nintendo Switch](RunningOnNintendoSwitch.md)
```

- [ ] **Step 3: Verify links and command names by inspection**

Run:

```sh
rg -n "Running On Nintendo Switch|switch-first-boot-package|switch_first_boot|SerenityOS First Boot" Documentation Meta CMakeLists.txt
```

Expected output includes:

```text
Documentation/README.md
Documentation/RunningOnNintendoSwitch.md
Meta/build-image-switch.sh
CMakeLists.txt
```

- [ ] **Step 4: Commit**

```sh
git add Documentation/README.md Documentation/RunningOnNintendoSwitch.md
git commit -m "Documentation: Add Nintendo Switch first boot notes"
```

---

### Task 5: End-To-End Local Verification

**Files:**
- Read: `Build/aarch64/switch_first_boot/README.txt`
- Read: `Build/aarch64/switch_first_boot/serenity/extlinux/extlinux.conf`
- Read: `Build/aarch64/switch_first_boot/bootloader/ini/serenity.ini`

**Interfaces:**
- Consumes: completed Tasks 1 through 4.
- Produces: a locally verified package ready for manual hardware testing.

- [ ] **Step 1: Rebuild AArch64 from the top-level helper**

Run:

```sh
Meta/serenity.sh build aarch64
```

Expected: build succeeds.

- [ ] **Step 2: Rebuild the Switch package**

Run:

```sh
ninja -C Build/aarch64 switch-first-boot-package
```

Expected: command succeeds and rewrites `Build/aarch64/switch_first_boot`.

- [ ] **Step 3: Verify artifact sizes**

Run:

```sh
ls -lh Build/aarch64/Kernel/Kernel.bin Build/aarch64/switch_first_boot/serenity/Image Build/aarch64/switch_first_boot/serenity/tegra210-nintendo-switch-serenity.dtb
```

Expected:

```text
Kernel.bin size is greater than 1M
Image size matches Kernel.bin
DTB size is greater than 1K
```

- [ ] **Step 4: Verify DTB contents**

Run:

```sh
dtc -I dtb -O dts Build/aarch64/switch_first_boot/serenity/tegra210-nintendo-switch-serenity.dtb | rg -n "compatible|bootargs|simple-framebuffer|width|height|stride|format"
```

Expected output includes:

```text
compatible
bootargs
simple-framebuffer
width
height
stride
format
```

- [ ] **Step 5: Verify package instructions**

Run:

```sh
sed -n '1,120p' Build/aarch64/switch_first_boot/README.txt
sed -n '1,80p' Build/aarch64/switch_first_boot/serenity/extlinux/extlinux.conf
sed -n '1,80p' Build/aarch64/switch_first_boot/bootloader/ini/serenity.ini
```

Expected:

```text
README tells the user to copy the directory contents to the SD root
extlinux.conf references /serenity/Image
extlinux.conf references /serenity/tegra210-nintendo-switch-serenity.dtb
serenity.ini contains l4t=1
serenity.ini contains boot_prefixes=/serenity/
```

- [ ] **Step 6: Record final status**

Run:

```sh
git status --short
```

Expected: no uncommitted tracked changes. Generated files under `Build/aarch64` are ignored or untracked build artifacts.

---

### Manual Hardware Test

This step is performed by the user on Switch hardware after local verification.

- [ ] Copy the contents of `Build/aarch64/switch_first_boot` to the SD card root.
- [ ] Boot Hekate.
- [ ] Open `More Configs`.
- [ ] Launch `SerenityOS First Boot`.
- [ ] Photograph or transcribe the first visible result:
  - Serenity text or panic text: milestone reached.
  - Hekate error: collect the exact Hekate message.
  - Black screen: note whether the backlight turns on and how long it remains black.

---

## Source Notes

Hekate's public README documents `l4t=1`, `boot_prefixes`, `uart_port`, and `sld_type` as L4T/Linux boot-entry keys. It also documents `payload=` as a separate payload-launching path; this plan uses `l4t=1` because the design target is Hekate's Linux-style AArch64 boot flow.
