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
mkdir -p "${serenity_dir}" "${extlinux_dir}" "${hekate_ini_dir}"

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
