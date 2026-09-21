# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Обзор проекта

`ubuntu-rockchip` — это форк [Joshua-Riek/ubuntu-rockchip](https://github.com/Joshua-Riek/ubuntu-rockchip), который собирает live-образы Ubuntu (Desktop/Server) для ARM-плат на базе SoC Rockchip (RK3568/RK3588/RK3588S/RK3576). Результат сборки — сжатый `.img.xz`, готовый к записи на SD-карту через USBimager / balenaEtcher. Используется модифицированное ядро `linux-rockchip` и пакет `u-boot-${BOARD}` из Launchpad PPA `jjriek/rockchip`.

## Команды сборки (все требуют root)

Точка входа — `./build.sh`. Параметры:

```bash
sudo ./build.sh --board=<name> --suite=<jammy|noble|oracular|plucky> --flavor=<server|desktop>
```

Доп. флаги:
- `-ko, --kernel-only` — собрать только .deb ядра (`linux-rockchip/build/linux-image-*.deb`)
- `-uo, --uboot-only` — собрать только U-Boot (требуется `BOARD`)
- `-ro, --rootfs-only` — собрать только rootfs через `live-build` (требуется `SUITE` + `FLAVOR`)
- `-l,  --launchpad` — не пересобирать ядро/U-Boot локально, а ставить их из Launchpad PPA
- `-c,  --clean` — снести каталог `build/` (предварительно отмонтировав `build/rootfs`)
- `-v,  --verbose` — `set -x`

Полезные команды-запросы (выводят список значений и выходят):
```bash
sudo ./build.sh --suite=help
sudo ./build.sh --flavor=help
sudo ./build.sh --board=help
```

Отдельные стадии можно запускать напрямую: `scripts/build-kernel.sh`, `scripts/build-u-boot.sh`, `scripts/build-rootfs.sh`, `scripts/build-image.sh <rootfs.tar>`.

## Архитектура сборки

```
┌────────────────────────────┐
│ ./build.sh                 │  оркестратор + парсинг аргументов, source'ит config/<boards|suites|flavors>/*.sh
└──────────────┬─────────────┘
               │
   ┌───────────┼───────────────────────────────────────────┐
   ▼           ▼                   ▼                       ▼
kernel       u-boot           rootfs                  disk image
scripts/     scripts/         scripts/                 scripts/
build-       build-u-boot.sh  build-rootfs.sh          build-image.sh
kernel.sh                                          (losetup+parted+mkfs, пишет u-boot на raw)
   │           │                   │
   │           │                   ▼
   │           │              live-build (lb config / lb build)
   │           │              клонирует https://github.com/Joshua-Riek/livecd-rootfs,
   │           │              подключает extra-ppas для jjriek/rockchip{, -multimedia}
   │           ▼
   │     packages/u-boot-<vendor>-<soc>/debian/{upstream,rules,control,targets.mk}
   │     (читает GIT/BRANCH/COMMIT из upstream, собирает через dpkg-buildpackage)
   ▼
linux-rockchip/ (git clone из KERNEL_REPO)
   fakeroot debian/rules clean binary-headers binary-rockchip do_mainline_build=true
   → build/linux-{image,headers,modules,buildinfo,rockchip-headers}-*.deb
```

Поток артефактов:
1. `build-kernel.sh` → `build/linux-*.deb`
2. `build-u-boot.sh` → `build/u-boot-${BOARD}_*.deb`
3. `build-rootfs.sh` распаковывает rootfs из PPA, монтирует devtmpfs/proc/sys (см. `setup_mountpoint`), запускает per-board `config_image_hook__<BOARD>`, ставит u-boot и linux-пакеты (с `apt-mark hold`), затем сжимает в `.rootfs.tar`
4. `build-image.sh` создаёт loop-устройство, GPT-раздел (для server — 2 раздела с CIDATA cloud-init, для desktop — 1 root ext4), распаковывает rootfs, пишет idbloader/u-boot на raw-диск, вызывает per-board `build_image_hook__<BOARD>`, делает `xz -6` + `sha256sum`

## Структура каталогов

- **`config/suites/`** — `jammy.sh` (22.04, kernel 5.10), `noble.sh` (24.04, kernel 6.1), `oracular.sh` (24.10), `plucky.sh` (25.04). Экспортируют: `RELASE_VERSION` (sic, опечатка сохранена), `KERNEL_REPO`, `KERNEL_BRANCH`, `KERNEL_FLAVOR=rockchip`, `EXTRA_PPAS`.
- **`config/flavors/`** — `desktop.sh` (`PROJECT=ubuntu`, `SUBPROJECT=desktop-preinstalled`) и `server.sh` (`PROJECT=ubuntu-cpc`). Эти значения уходят в `live-build`.
- **`config/boards/`** — по файлу на плату (Rock 3A, Orange Pi 5/5+/5b/.../CM5, Radxa CM5/NX5/Zero3, Turing RK1, Indiedroid Nova, AIO-3588L, Armsom Sige7/W3/Aim7, Mixtile Blade3/Core3588E, Lubancat 4, NanoPC-T6, NanoPi R6C/R6S, ROC-RK3588S-PC, Rock 5 ITX/5A/5B/5B+/5C/5D). Каждый файл экспортирует: `BOARD_NAME`, `BOARD_SOC`, `BOARD_CPU`, `UBOOT_PACKAGE` (имя каталога в `packages/`), `UBOOT_RULES_TARGET` (цель из `debian/targets.mk`), `UBOOT_RULES_TARGET_EXTRA` (опц.), `COMPATIBLE_SUITES`, `COMPATIBLE_FLAVORS`, и определяет `config_image_hook__<board>` + опц. `build_image_hook__<board>`.
- **`packages/u-boot-<vendor>-<soc>/debian/`** — `upstream` (`GIT=`, `BRANCH=`, `COMMIT=`, `VERSION=`), `rules` (Makefile с целями сборки per-platform, ссылки на `debian/rkbin/*.bin` для BL31/DDR), `control` (Package=`u-boot-${BOARD}`, `Provides=u-boot, u-boot-<vendor>-<soc>`), `targets.mk` (список `u-boot-rockchip_platforms` + имена bin'ов rkbin), `bin/` (скрипты установки: `u-boot-install`, `u-boot-install-mtd`).
- **`overlay/`** — статические файлы, копируемые в rootfs: `boot/firmware/{meta-data,user-data,network-config}` (cloud-init для server), `usr/bin/{brcm_patchram_plus, hciattach_opi, rtk_hciattach, bt_*, bt_test}`, `usr/lib/systemd/`, `usr/lib/scripts/`. Per-board overlay добавляется в hook'ах.
- **`scripts/`** — оркестраторы (`build-kernel.sh`, `build-u-boot.sh`, `build-rootfs.sh`, `config-image.sh`, `build-image.sh`). Все используют `set -eE` + `trap 'echo Error: in $0 on line $LINENO' ERR` и требуют root.
- **`.github/workflows/`** — `build.yml` (ручной), `next.yml`, `nightly.yml` (cron `0 0 * * *` на ubuntu-22.04, использует `--launchpad`), `release.yml` (черновик релиза v2.4.2), `stale.yml`. Все генерируют матрицу через `for file in config/boards/*; do source "${file}"; ...` — поэтому добавлять новую плату достаточно созданием одного `.sh` с правильными `COMPATIBLE_*`.
- **`build/`** — кеш сборки (gitignore'нут). `images/` (тоже gitignore) — артефакты `.img.xz` + `.sha256`.

## Конвенции для добавления новой платы

1. Создать `packages/u-boot-<vendor>-<soc>/debian/{upstream,rules,control,targets.mk}` + положить BL31/DDR файлы в `packages/.../debian/rkbin/`.
2. Создать `config/boards/<board>.sh`:
   - объявить `UBOOT_PACKAGE`, `UBOOT_RULES_TARGET`, `COMPATIBLE_SUITES`, `COMPATIBLE_FLAVORS`
   - определить `config_image_hook__<board>` (если нужен специфичный набор apt-пакетов / unit'ов / overlay)
   - определить `build_image_hook__<board>` (если нужен специфичный финальный шаг сборки образа; запускается из `build-image.sh`)
3. В `upstream` зафиксировать `COMMIT` (sha), чтобы сборка была воспроизводимой.

В `next.yml` матрица генерируется так же, как и в `nightly.yml`/`release.yml`, поэтому новая плата автоматически попадёт в ночные и release-билды.

## Часто используемые окружения

Все скрипты используют `set -eE` и `trap ... ERR`, плюс требуют `id -u == 0`. Логи пишутся в `build/logs/build-YYYYmmddHHMMSS.log` (через `tee` от всего stdout/stderr). Имена файлов переменных окружения: `BOARD`, `SUITE`, `FLAVOR`, `LAUNCHPAD`, `CLEAN`, `KERNEL_ONLY`, `UBOOT_ONLY`, `ROOTFS_ONLY`.

В CI зависимости ставятся пачкой:
```
build-essential gcc-aarch64-linux-gnu bison qemu-user-static qemu-system-arm qemu-efi
u-boot-tools binfmt-support debootstrap flex libssl-dev bc rsync kmod cpio xz-utils
fakeroot parted udev dosfstools uuid-runtime git-lfs device-tree-compiler python2
python3 python-is-python3 fdisk bc debhelper python3-pyelftools python3-setuptools
python3-distutils python3-pkg-resources swig libfdt-dev libpython3-dev dctrl-tools
```

## Известные особенности

- В именах переменных сохранена опечатка `RELASE_VERSION` / `RELASE_NAME` (вместо `RELEASE_*`) — менять не нужно, используется повсеместно в скриптах.
- В `packages/u-boot-radxa-rock-3a/debian/` есть файл-дубль `upstream2` с другим URL (joshuariek/u-boot) — активный `upstream` указывает на radxa/u-boot. Перед сборкой перепроверьте содержимое.
- Для RK3568 (Rock 3A) hook `config_image_hook__rock-3a` пустой — GPU работает через Panfrost в ядре, проприетарные блобы не требуются.
- Ночные сборки (`nightly.yml`) запускаются на `ubuntu-22.04`, остальные — на `ubuntu-latest`.