#!/bin/bash

echo "point1"

set -eE 
trap 'echo Error: in $0 on line $LINENO' ERR

if [ "$(id -u)" -ne 0 ]; then 
    echo "Please run as root"
    exit 1
fi

cd "$(dirname -- "$(readlink -f -- "$0")")" && cd ..
repo_root="$(pwd)"
mkdir -p build && cd build

echo "point2"

if [[ -z ${SUITE} ]]; then
    echo "Error: SUITE is not set"
    exit 1
fi

# shellcheck source=/dev/null
source "../config/suites/${SUITE}.sh"

# Board files may override the suite kernel (Larus L100 uses Firefly 5.10).
if [[ -n ${BOARD} ]]; then
    # shellcheck source=/dev/null
    source "../config/boards/${BOARD}.sh"
fi

# shellcheck disable=SC2046
export $(dpkg-architecture -aarm64)
export CROSS_COMPILE=aarch64-linux-gnu-
export CC=aarch64-linux-gnu-gcc
export LANG=C

pack_vendor_deb() {
    local pkg="$1"
    local version="$2"
    local staging="$3"
    local depends="$4"

    mkdir -p "${staging}/DEBIAN"
    {
        echo "Package: ${pkg}"
        echo "Version: ${version}"
        echo "Architecture: arm64"
        echo "Maintainer: ubuntu-rockchip <noreply@localhost>"
        echo "Section: kernel"
        echo "Priority: optional"
        if [[ -n ${depends} ]]; then
            echo "Depends: ${depends}"
        fi
        echo "Description: Firefly vendor kernel package ${pkg}"
    } > "${staging}/DEBIAN/control"

    dpkg-deb --build "${staging}" "${repo_root}/build/${pkg}_${version}_arm64.deb"
}

build_vendor_kernel() {
    local src_dir="linux-firefly"
    local dts_dir="${repo_root}/${KERNEL_DTS_DIR}"
    local krel
    local version
    local stage
    local image_pkg
    local modules_pkg

    if [[ -z ${KERNEL_REPO} || -z ${KERNEL_BRANCH} || -z ${KERNEL_COMMIT} || -z ${KERNEL_DEFCONFIG} || -z ${KERNEL_DTS} ]]; then
        echo "Error: vendor kernel pin is incomplete"
        exit 1
    fi

    if [ -d "${src_dir}" ]; then
        echo "Updating existing Firefly kernel repository..."
        git -C "${src_dir}" fetch --depth 1 origin "${KERNEL_COMMIT}"
        git -C "${src_dir}" checkout --force "${KERNEL_COMMIT}"
    else
        echo "Cloning Firefly kernel ${KERNEL_REPO} ${KERNEL_BRANCH}..."
        git clone --progress -b "${KERNEL_BRANCH}" "${KERNEL_REPO}" "${src_dir}" --depth=1
        git -C "${src_dir}" fetch --depth 1 origin "${KERNEL_COMMIT}"
        git -C "${src_dir}" checkout --force "${KERNEL_COMMIT}"
    fi

    cd "${src_dir}"

    if [[ ! -f "${dts_dir}/rk3568-larus-l100-5.10.dts" || ! -f "${dts_dir}/rk3568-firefly-itx-3568q.dtsi" ]]; then
        echo "Error: Larus L100 DTS files are missing in ${dts_dir}"
        exit 1
    fi

    cp "${dts_dir}/rk3568-firefly-itx-3568q.dtsi" arch/arm64/boot/dts/rockchip/
    cp "${dts_dir}/rk3568-larus-l100-5.10.dts" arch/arm64/boot/dts/rockchip/
    if ! grep -q 'rk3568-larus-l100-5.10.dtb' arch/arm64/boot/dts/rockchip/Makefile; then
        sed -i 's#\(rk3568-firefly-aioj.dtb\)#\1 \\\n\trk3568-larus-l100-5.10.dtb#' arch/arm64/boot/dts/rockchip/Makefile
    fi

    make ARCH=arm64 CROSS_COMPILE="${CROSS_COMPILE}" "${KERNEL_DEFCONFIG}"
    make ARCH=arm64 CROSS_COMPILE="${CROSS_COMPILE}" -j"$(nproc)" Image dtbs modules

    krel="$(make -s ARCH=arm64 CROSS_COMPILE="${CROSS_COMPILE}" kernelrelease)"
    version="${krel}-1"
    image_pkg="linux-image-${krel}"
    modules_pkg="linux-modules-${krel}"

    rm -rf "${repo_root}/build/vendor-kernel-pkg"
    stage="${repo_root}/build/vendor-kernel-pkg"

    mkdir -p "${stage}/${image_pkg}/boot"
    cp arch/arm64/boot/Image "${stage}/${image_pkg}/boot/vmlinuz-${krel}"

    mkdir -p "${stage}/${modules_pkg}/boot"
    mkdir -p "${stage}/${modules_pkg}/lib/firmware/${krel}/device-tree/rockchip"
    make ARCH=arm64 CROSS_COMPILE="${CROSS_COMPILE}" modules_install INSTALL_MOD_PATH="${stage}/${modules_pkg}"
    cp System.map "${stage}/${modules_pkg}/boot/System.map-${krel}"
    cp .config "${stage}/${modules_pkg}/boot/config-${krel}"
    cp "arch/arm64/boot/dts/rockchip/${KERNEL_DTS}.dtb" \
        "${stage}/${modules_pkg}/lib/firmware/${krel}/device-tree/rockchip/${KERNEL_DTS}.dtb"

    mkdir -p "${stage}/linux-headers-${krel}/usr/src/linux-headers-${krel}"
    mkdir -p "${stage}/linux-buildinfo-${krel}/usr/lib/linux/${krel}"
    cp .config "${stage}/linux-buildinfo-${krel}/usr/lib/linux/${krel}/config"
    mkdir -p "${stage}/linux-rockchip-headers-${krel}/usr/src/linux-rockchip-headers-${krel}"

    pack_vendor_deb "${modules_pkg}" "${version}" "${stage}/${modules_pkg}" "kmod"
    pack_vendor_deb "${image_pkg}" "${version}" "${stage}/${image_pkg}" "kmod, linux-base, ${modules_pkg}"
    pack_vendor_deb "linux-headers-${krel}" "${version}" "${stage}/linux-headers-${krel}" ""
    pack_vendor_deb "linux-buildinfo-${krel}" "${version}" "${stage}/linux-buildinfo-${krel}" ""
    pack_vendor_deb "linux-rockchip-headers-${krel}" "${version}" "${stage}/linux-rockchip-headers-${krel}" ""

    echo "Vendor kernel packages:"
    ls -l "${repo_root}/build"/linux-*-"${krel}"_*.deb
    {
        echo "${KERNEL_COMMIT}"
        echo "${krel}"
    } > "${repo_root}/build/linux-firefly-${BOARD}.stamp"
}

if [[ ${KERNEL_BUILD} == "vendor" ]]; then
    echo "point3"
    build_vendor_kernel
    exit 0
fi

# Clone the kernel repo
# if ! git -C linux-rockchip pull; then
#     git clone --progress -b "${KERNEL_BRANCH}" "${KERNEL_REPO}" linux-rockchip --depth=2
# fi
# СТАЛО (Безопасная проверка):
if [ -d "linux-rockchip" ]; then
    echo "Updating existing kernel repository..."
    git -C linux-rockchip pull
else
    echo "Cloning kernel repository..."
    git clone --progress -b "${KERNEL_BRANCH}" "${KERNEL_REPO}" linux-rockchip --depth=1
fi

echo "point3"

cd linux-rockchip
git checkout "${KERNEL_BRANCH}"

# Compile the kernel into a deb package
fakeroot debian/rules clean binary-headers binary-rockchip do_mainline_build=true
