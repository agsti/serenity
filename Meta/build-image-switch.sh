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

if ! command -v mkimage >/dev/null 2>&1; then
    die "mkimage is required to build the Switch first-boot uImage; install u-boot-tools"
fi

if [ -z "${SWITCHROOT_BOOTSTACK_DIR:-}" ]; then
    die "SWITCHROOT_BOOTSTACK_DIR must point to a Switchroot L4T boot directory containing bl31.bin, bl33.bin, boot.scr, initramfs, and nx-plat.dtimg"
fi

switch_rootdev="${SWITCH_ROOTDEV:-mmcblk0p1}"

kernel_bin="${PWD}/Kernel/Kernel.bin"
dts="${SERENITY_SOURCE_DIR}/Meta/Switch/serenity-switch.dts"
output_dir="${PWD}/switch_first_boot"
serenity_dir="${output_dir}/switchroot/serenity"
hekate_ini_dir="${output_dir}/bootloader/ini"
compressed_kernel="${output_dir}/Kernel.bin.gz"

[ -f "${kernel_bin}" ] || die "missing ${kernel_bin}; run Meta/serenity.sh build aarch64 first"
[ -f "${dts}" ] || die "missing ${dts}"
for bootstack_file in bl31.bin bl33.bin boot.scr initramfs nx-plat.dtimg; do
    [ -f "${SWITCHROOT_BOOTSTACK_DIR}/${bootstack_file}" ] || die "missing ${SWITCHROOT_BOOTSTACK_DIR}/${bootstack_file}"
done

rm -rf "${output_dir}"
mkdir -p "${serenity_dir}" "${hekate_ini_dir}"

cp "${kernel_bin}" "${serenity_dir}/Image"
gzip -c "${kernel_bin}" > "${compressed_kernel}"
mkimage -A arm64 -O linux -T kernel -C gzip -a 0x80200000 -e 0x80200000 -n "SerenityOS" -d "${compressed_kernel}" "${serenity_dir}/uImage"
rm -f "${compressed_kernel}"

cp "${SWITCHROOT_BOOTSTACK_DIR}/bl31.bin" "${serenity_dir}/bl31.bin"
cp "${SWITCHROOT_BOOTSTACK_DIR}/bl33.bin" "${serenity_dir}/bl33.bin"
cp "${SWITCHROOT_BOOTSTACK_DIR}/boot.scr" "${serenity_dir}/boot.scr"
cp "${SWITCHROOT_BOOTSTACK_DIR}/initramfs" "${serenity_dir}/initramfs"
cp "${SWITCHROOT_BOOTSTACK_DIR}/nx-plat.dtimg" "${serenity_dir}/nx-plat.dtimg"
dtc -I dts -O dtb -o "${serenity_dir}/tegra210-nintendo-switch-serenity.dtb" "${dts}"

cat >"${hekate_ini_dir}/serenity.ini" <<EOF
[SerenityOS Text Mode]
l4t=1
boot_prefixes=/switchroot/serenity/
id=SWR-SER
rootdev=${switch_rootdev}
bootargs_extra=init=/bin/init system_mode=text
r2p_action=normal
fbconsole=0
uart_port=0

[SerenityOS Graphical Portrait]
l4t=1
boot_prefixes=/switchroot/serenity/
id=SWR-SGP
rootdev=${switch_rootdev}
bootargs_extra=init=/bin/init graphics_subsystem_mode=limited
r2p_action=normal
fbconsole=0
uart_port=0
EOF

cat >"${output_dir}/README.txt" <<'EOF'
Copy the contents of this directory to the root of the Switch SD card.
In Hekate, open More Configs and launch "SerenityOS Text Mode" for the
known-good text shell, or "SerenityOS Graphical Portrait" to try WindowServer
on the bootloader-provided portrait framebuffer.

Expected milestones:
- Hekate loads the Switchroot L4T bootstack from /switchroot/serenity/.
- U-Boot loads /switchroot/serenity/uImage.
- Text mode reaches the Serenity shell.
- Graphical portrait mode starts graphical userspace on the native 720x1280
  framebuffer. Landscape orientation requires a later rotated framebuffer path.
EOF

echo "Switch first-boot package written to ${output_dir}"
