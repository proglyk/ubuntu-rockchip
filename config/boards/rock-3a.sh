# shellcheck shell=bash

export BOARD_NAME="Radxa ROCK 3A"
export BOARD_MAKER="Radxa"
export BOARD_SOC="Rockchip RK3568"
export BOARD_CPU="ARM Cortex A55"

# Имя папки в каталоге packages (которую вы создали)
export UBOOT_PACKAGE="u-boot-radxa-rock-3a"

# Имя цели в файле debian/targets.mk (u-boot-rockchip_platforms += rock-3a-rk3568)
export UBOOT_RULES_TARGET="rock-3a-rk3568"

# Если вы не делали отдельную цель для SPI в targets.mk, оставляем пустым
export UBOOT_RULES_TARGET_EXTRA=""

export COMPATIBLE_SUITES=("jammy" "noble" "oracular" "plucky")
export COMPATIBLE_FLAVORS=("server" "desktop")

function config_image_hook__rock-3a() {
    local rootfs="$1"
    local overlay="$2"
    local suite="$3"

    # Базовая конфигурация без специфичных драйверов и фиксов.
    # GPU (Mali G52) на RK3568 обычно работает через открытый драйвер Panfrost в ядре,
    # поэтому проприетарные блобы G610 здесь не нужны и даже вредны.

    return 0
}
