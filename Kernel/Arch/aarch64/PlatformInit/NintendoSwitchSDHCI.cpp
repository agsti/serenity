/*
 * Copyright (c) 2026, the SerenityOS developers.
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#include <AK/Array.h>
#include <Kernel/Devices/Storage/SD/SDHostController.h>
#include <Kernel/Devices/Storage/StorageManagement.h>
#include <Kernel/Firmware/DeviceTree/DeviceTree.h>
#include <Kernel/Firmware/DeviceTree/Driver.h>
#include <Kernel/Firmware/DeviceTree/Management.h>
#include <Kernel/Memory/TypedMapping.h>

namespace Kernel::NintendoSwitch {

class TegraSDHostController final : public ::SDHostController {
public:
    TegraSDHostController(Memory::TypedMapping<SD::HostControlRegisterMap volatile> registers, u32 clock_frequency)
        : m_registers(move(registers))
        , m_clock_frequency(clock_frequency)
    {
    }

    virtual ~TegraSDHostController() override = default;

private:
    virtual SD::HostControlRegisterMap volatile* get_register_map_base_address() override { return m_registers.ptr(); }
    virtual ErrorOr<u32> retrieve_sd_clock_frequency() override { return m_clock_frequency; }
    virtual bool is_card_inserted() const override { return true; }
    virtual void prepare_controller_for_command_io() override
    {
        static constexpr u32 sdhci_programmed_clock_mode = 1 << 5;
        static constexpr u32 sdhci_host_version_4_enable = 1 << 12;
        static constexpr u32 sdhci_preset_value_enable = 1 << 15;

        m_registers->host_configuration_1 &= ~sdhci_programmed_clock_mode;
        m_registers->host_configuration_2 = (m_registers->host_configuration_2 & ~sdhci_preset_value_enable) | sdhci_host_version_4_enable;
    }

    Memory::TypedMapping<SD::HostControlRegisterMap volatile> m_registers;
    u32 m_clock_frequency { 0 };
};

static constinit Array compatibles_array = {
    "nvidia,tegra210-sdhci"sv,
};

DEVICETREE_DRIVER(Tegra210SDHCIController, compatibles_array);

ErrorOr<void> Tegra210SDHCIController::probe(DeviceTree::Device const& device, StringView) const
{
    auto resource = TRY(device.get_resource(0));
    auto registers = TRY(Memory::map_typed_writable<SD::HostControlRegisterMap volatile>(resource.paddr));

    // Switchroot's DTB exposes the enabled SD-card slot as sdhci@700b0000 and
    // supplies max-clk-limit=208MHz. We do not have a Tegra CAR driver yet, so
    // use the bootloader-provided clock state with this DT clock limit.
    auto clock_frequency = device.node().get_u32_property("max-clk-limit"sv).value_or(204'000'000);

    auto sdhc = TRY(adopt_nonnull_ref_or_enomem(new (nothrow) TegraSDHostController(move(registers), clock_frequency)));
    TRY(StorageManagement::the().add_controller(*sdhc));

    auto init_result = sdhc->initialize();
    if (init_result.is_error()) {
        dmesgln("Tegra210SDHCI: Failed to initialize {}: {}", device.node_name(), init_result.release_error());
        return {};
    }

    return {};
}

}
