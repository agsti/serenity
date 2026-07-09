/*
 * Copyright (c) 2026, the SerenityOS developers.
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include <Kernel/Arch/aarch64/PlatformInit.h>
#include <Kernel/Boot/BootInfo.h>

namespace Kernel {

void nintendo_switch_platform_init(StringView)
{
    // Switchroot's L4T boot script passes the display carveout through
    // tegra_fbmem=0x400000@0xf5a00000 rather than a simple-framebuffer node.
    // Hekate configures that framebuffer in the panel's native portrait layout:
    // 720 pixels per row, 1280 rows. Landscape drawing needs rotation on top.
    g_boot_info.boot_framebuffer = {
        .paddr = PhysicalAddress { 0xf5a0'0000 },
        .pitch = 720 * 4,
        .width = 720,
        .height = 1280,
        .bpp = 32,
        .type = BootFramebufferType::BGRx8888,
    };
}

}
