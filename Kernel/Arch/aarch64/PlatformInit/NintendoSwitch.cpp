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
