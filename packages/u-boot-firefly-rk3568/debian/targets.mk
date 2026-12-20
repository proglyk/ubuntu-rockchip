# Target platforms supported by u-boot.
# debian/rules includes this Makefile snippet.
# firefly-rk3568 matches SDK RK_UBOOT_DEFCONFIG=firefly-rk3568
# and configs/firefly-rk3568_defconfig. Do not rename this target.

u-boot-rockchip_platforms += firefly-rk3568

firefly-rk3568_ddr := rk3568_ddr_1560MHz_v1.16.bin
firefly-rk3568_bl31 := rk3568_bl31_v1.43.elf

firefly-rk3568_pkg := larus-l100
