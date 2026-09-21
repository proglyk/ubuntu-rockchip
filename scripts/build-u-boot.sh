#!/bin/bash

echo "build-u-boot.sh"

# SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# echo "Директория скрипта (через BASH_SOURCE): $SCRIPT_DIR"
# cd ..
# SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# echo "Директория скрипта (через BASH_SOURCE): $SCRIPT_DIR"

set -eE 
trap 'echo Error: in $0 on line $LINENO' ERR

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root"
    exit 1
fi

cd "$(dirname -- "$(readlink -f -- "$0")")" && cd ..
mkdir -p build && cd build

if [[ -z ${UBOOT_PACKAGE} ]]; then
    echo "Error: UBOOT_PACKAGE is not set"
    exit 1
fi

# if [ ! -d "${UBOOT_PACKAGE}" ]; then
#     # shellcheck source=/dev/null
#     echo "Error: SUITE is not set"
#     source ../packages/"${UBOOT_PACKAGE}"/debian/upstream
#     echo "============================================"
#     echo "git clone: ${BRANCH}, ${GIT}, ${UBOOT_PACKAGE}"
#     echo "git -C:    ${UBOOT_PACKAGE}, ${COMMIT}"
#     echo "============================================"
#     git clone --single-branch --progress -b "${BRANCH}" "${GIT}" "${UBOOT_PACKAGE}"
#     git -C "${UBOOT_PACKAGE}" checkout "${COMMIT}"
#     cp -r ../packages/"${UBOOT_PACKAGE}"/debian "${UBOOT_PACKAGE}"
# fi
# cd "${UBOOT_PACKAGE}"

# 1. Если папки с исходниками U-Boot нет - клонируем
if [ ! -d "${UBOOT_PACKAGE}" ]; then
    source ../packages/"${UBOOT_PACKAGE}"/debian/upstream
    echo "============================================"
    echo "git clone: ${BRANCH}, ${GIT}, ${UBOOT_PACKAGE}"
    echo "git -C:    ${UBOOT_PACKAGE}, ${COMMIT}"
    echo "============================================"
    echo "Cloning U-Boot from ${GIT}..."
    git clone --single-branch --progress -b "${BRANCH}" "${GIT}" "${UBOOT_PACKAGE}"
    git -C "${UBOOT_PACKAGE}" checkout "${COMMIT}"
fi

# 2. ВСЕГДА обновляем папку debian из репозитория проекта в папку сборки.
# Это гарантирует, что изменения в rules, targets.mk или control подхватятся сразу.
echo "Syncing debian/ configuration for ${UBOOT_PACKAGE}..."
rm -rf "${UBOOT_PACKAGE}/debian"
cp -r ../packages/"${UBOOT_PACKAGE}"/debian "${UBOOT_PACKAGE}"

# !!! ВОТ ЭТОЙ КОМАНДЫ НЕ ХВАТАЛО !!!
cd "${UBOOT_PACKAGE}"
# !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

# Target package to build
rules=${UBOOT_RULES_TARGET},package-${UBOOT_RULES_TARGET}
if [[ -n ${UBOOT_RULES_TARGET_EXTRA} ]]; then
    rules=${UBOOT_RULES_TARGET_EXTRA},${rules}
fi

# Compile u-boot into a deb package
dpkg-source --before-build .
dpkg-buildpackage -a "$(cat debian/arch)" -d -b -nc -uc --rules-target="${rules}"
dpkg-source --after-build .

rm -f ../*.buildinfo ../*.changes
