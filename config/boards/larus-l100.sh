# shellcheck shell=bash

export BOARD_NAME="Larus L100"
export BOARD_MAKER="Larus"
export BOARD_SOC="Rockchip RK3568"
export BOARD_CPU="ARM Cortex A55"

# Firefly SDK U-Boot used by the legacy firmware-build path
# (itx-3568q-buildroot.mk -> RK_UBOOT_DEFCONFIG=firefly-rk3568).
export UBOOT_PACKAGE="u-boot-firefly-rk3568"
export UBOOT_RULES_TARGET="firefly-rk3568"
export UBOOT_RULES_TARGET_EXTRA=""

# Firefly 5.10 kernel. noble/jammy suites otherwise pull Joshua linux-rockchip.
export KERNEL_BUILD="vendor"
export KERNEL_REPO="https://gitlab.com/firefly-linux/kernel.git"
export KERNEL_BRANCH="rk356x/firefly-5.10"
export KERNEL_COMMIT="34d433bc5e754fb34a618049e103920a6737b508"
export KERNEL_DEFCONFIG="firefly_linux_defconfig"
export KERNEL_DTS="rk3568-larus-l100-5.10"
export KERNEL_FLAVOR="rockchip"
export KERNEL_DTS_DIR="overlay/larus-l100/dts"

# Launchpad PPA has neither this board nor the Firefly kernel.
export LAUNCHPAD_SUPPORTED="N"

export COMPATIBLE_SUITES=("noble")
export COMPATIBLE_FLAVORS=("server")

function config_image_hook__larus-l100() {
    local rootfs="$1"
    local overlay="$2"
    local suite="$3"

    return 0
}
