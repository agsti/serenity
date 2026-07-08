# Nintendo Switch First Boot Design

## Goal

Boot SerenityOS on a Nintendo Switch far enough to show visible kernel output on the built-in screen. This first milestone does not need to mount a root filesystem or reach userspace. A later panic is acceptable if the screen proves that the kernel entered, parsed boot data, and initialized an early console.

## Constraints

- The target boot path is Hekate's Linux-style AArch64 boot flow.
- The user does not have UART access, so serial-only output is not useful for this milestone.
- Atmosphere can be used as a behavioral reference for Switch hardware, but code must not be copied into SerenityOS because of license incompatibility.
- The first milestone should avoid Switch display controller bring-up inside SerenityOS.
- The first milestone should avoid SD/eMMC, USB, Joy-Con, GPU acceleration, battery, fan, sleep, and power-management work.

## Approach

Use Hekate to load Serenity's AArch64 `Kernel.bin` and pass a Nintendo Switch device tree in `x0`, matching Serenity's existing raw AArch64 boot expectation. The device tree should describe a preinitialized framebuffer using a standard `simple-framebuffer` node, or equivalent boot framebuffer information that Serenity can consume early.

Serenity will add a minimal Nintendo Switch/Tegra210 platform entry in the AArch64 device-tree platform dispatch. The platform initializer will recognize the board compatible string, leave hardware state alone, and rely on the loader-provided framebuffer for visible output.

## Serenity Components

- `Kernel/Arch/aarch64/boot.S`: existing raw AArch64 entry point. It expects `x0` to contain a flattened device tree pointer.
- `Kernel/Firmware/DeviceTree/PlatformInit.cpp`: add Switch/Tegra210 compatible strings and dispatch them to a new platform init function.
- `Kernel/Arch/aarch64/PlatformInit.h`: declare the Switch platform init function.
- `Kernel/Arch/aarch64/PlatformInit/NintendoSwitch.cpp`: new minimal board init file.
- `Kernel/Devices/GPU/Generic/SimpleFramebuffer.cpp`: existing simple-framebuffer devicetree driver used for early visible output.
- Build metadata: add the new source file to the AArch64 kernel build if required by the existing CMake file layout.

## Boot Artifacts

The first implementation should produce or document these artifacts:

- `Build/aarch64/Kernel/Kernel.bin`
- A Switch-compatible DTB containing:
  - a root compatible string such as `nintendo,nintendo-switch` and `nvidia,tegra210`
  - `/chosen/bootargs`
  - a usable `simple-framebuffer` node for the loader-initialized display
- A Hekate boot entry snippet that loads the kernel and DTB.

The DTB can initially be checked in as a source DTS file or documented as a user-supplied external artifact. Checking in a small Serenity-specific DTS is preferred if the required hardware descriptions are limited to the first-boot scope.

## Success Criteria

The milestone is successful when:

1. Hekate loads Serenity's AArch64 `Kernel.bin`.
2. Serenity reaches `Kernel/Arch/aarch64/boot.S`.
3. Serenity receives and maps the flattened device tree.
4. Serenity recognizes the Nintendo Switch/Tegra210 compatible string.
5. Serenity initializes an early framebuffer console from the loader-provided framebuffer.
6. The Switch screen shows Serenity boot or panic text.

## Non-Goals

- Booting through Atmosphere or reusing Atmosphere's package format.
- Implementing a Switch display controller driver.
- Implementing Switch SD/eMMC storage.
- Reaching the desktop.
- Supporting docked mode, touchscreen, Joy-Con input, audio, networking, sleep, or charging behavior.
- Supporting Mariko/Aula-specific differences beyond not breaking the first-boot path.

## Risks

- Hekate may require a Linux arm64 image header that Serenity's raw `Kernel.bin` does not currently provide. If so, add a small build step to wrap or prepend an arm64 image header without changing the kernel entry ABI.
- Hekate may not leave a framebuffer in a form compatible with Serenity's `simple-framebuffer` driver. If that happens, a tiny loader shim or a minimal Switch display initialization path will be needed in a later revision.
- The DTB memory map may need reserved-memory entries to avoid Serenity overwriting the framebuffer, DTB, or loader-reserved regions.
- Without UART, failures before framebuffer setup will be hard to diagnose. The implementation should keep the first code path small and add visible checkpoints as early as Serenity's console model allows.

## Test Strategy

- Build `aarch64` normally and verify `Kernel.bin` is still produced.
- Add narrow compile coverage for the new Switch platform init file.
- Use static inspection of the DTS/DTB to confirm the root compatible string and simple-framebuffer node are present.
- Hardware verification is manual: boot via Hekate and check for visible Serenity text.
