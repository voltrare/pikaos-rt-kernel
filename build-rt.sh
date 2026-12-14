#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${OUT_DIR:-/out}"
PROFILE="${PROFILE:-host-slim}"
WORK_DIR="/tmp/pika-rt-build"

export DEBIAN_FRONTEND="noninteractive"
export PIKA_LLVM_MAJOR="$(clang -dumpversion | cut -d. -f1)"
export PIKA_KERNEL_META="kernel-pika"

echo "=== Building PikaOS 7.3 PREEMPT_RT Kernel (profile=${PROFILE}, LLVM=${PIKA_LLVM_MAJOR}) ==="

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"

echo "=== 1. Cloning official git.pika-os.com/kernel-packages/linux-pikaos-7.3 ==="
git clone --depth=1 https://git.pika-os.com/kernel-packages/linux-pikaos-7.3.git "${WORK_DIR}/linux-pikaos-7.3"
cd "${WORK_DIR}/linux-pikaos-7.3"

PIKA_VER="$(tr -d '[:space:]' < ./VERSION)"
echo "Upstream PikaOS VERSION: ${PIKA_VER}"

echo "=== 2. Fetching CachyOS ${PIKA_VER} base source & applying PikaOS patches ==="
. ./scripts/source.sh
# Now inside cachyos-${PIKA_VER}/
. ../scripts/patch.sh

echo "=== 3. Applying CachyOS 7.3 0001-rt-i915.patch (enables Intel i915 under PREEMPT_RT) ==="
curl -fsSL "https://raw.githubusercontent.com/CachyOS/kernel-patches/master/7.3/misc/0001-rt-i915.patch" \
  -o ../patches/0001-rt-i915.patch
patch -Np1 -i ../patches/0001-rt-i915.patch

# Match ThinLTO job count to runner vCPUs to avoid linker OOM on 16 GiB CI runners
sed -i "s/--thinlto-jobs=16/--thinlto-jobs=$(nproc)/g" Makefile

echo "=== 4. Applying PikaOS base config + PREEMPT_RT configuration ==="
. ../scripts/config.sh

# Reset hardcoded PikaOS CI temp signing key path to kbuild's auto-generated signing key
scripts/config --set-str MODULE_SIG_KEY "certs/signing_key.pem"

if [[ "$PROFILE" == "host-slim" ]]; then
  echo "=== Applying host-slim localmodconfig from host-lsmod.txt ==="
  (
    set +o pipefail
    yes "" | make LLVM="-${PIKA_LLVM_MAJOR}" LLVM_IAS=1 LSMOD="${REPO_ROOT}/host-lsmod.txt" localmodconfig
  )
  # Skip multi-GB DWARF debug info package for fast CI builds
  scripts/config \
    -d DEBUG_INFO \
    -d DEBUG_INFO_DWARF5 \
    -d DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT \
    -d DEBUG_INFO_BTF \
    -d DEBUG_INFO_BTF_MODULES \
    -e DEBUG_INFO_NONE
fi

# Enable true PREEMPT_RT and guarantee core storage/graphics/network/booster modules remain active
scripts/config \
  -e EXPERT \
  -e PREEMPT_RT \
  -d PREEMPT_DYNAMIC \
  -d PREEMPT \
  -d PREEMPT_VOLUNTARY \
  -d PREEMPT_NONE \
  -m DRM_I915 \
  -e BTRFS_FS \
  -e EXT4_FS \
  -e SATA_AHCI \
  -e BLK_DEV_SD \
  -m USB_HID \
  -m HID_GENERIC \
  -m HID_MULTITOUCH \
  -m MAC_HID \
  -m RTW88_CORE \
  -m RTW88_USB \
  -m RTW88_8821C \
  -m RTW88_8821CU \
  -m R8169 \
  -m TUN \
  -m FUSE_FS \
  -m ZRAM \
  -m INPUT_UINPUT

make LLVM="-${PIKA_LLVM_MAJOR}" LLVM_IAS=1 olddefconfig

echo "=== 5. Asserting required PREEMPT_RT + hardware Kconfig symbols ==="
grep -E '^CONFIG_(PREEMPT_RT|DRM_I915|BTRFS_FS|EXT4_FS|SATA_AHCI|BLK_DEV_SD|RTW88_8821CU|HZ_1000)=' .config
grep -q '^CONFIG_PREEMPT_RT=y$' .config
grep -q '^CONFIG_DRM_I915=[ym]$' .config
grep -q '^CONFIG_BTRFS_FS=y$' .config
grep -q '^CONFIG_RTW88_8821CU=[ym]$' .config

echo "=== 6. Compiling .deb packages (LOCALVERSION=-pikaos-rt) ==="
KVER="$(make -s kernelversion)"
make LLVM="-${PIKA_LLVM_MAJOR}" LLVM_IAS=1 -j"$(nproc)" bindeb-pkg \
  LOCALVERSION=-pikaos-rt \
  KDEB_PKGVERSION="${KVER}-101pikart1"

echo "=== 7. Collecting output .deb packages ==="
cd ..
rm -f linux-libc-dev_*.deb linux-image-*-dbg_*.deb
cp -v linux-image-*pikaos-rt*.deb linux-headers-*pikaos-rt*.deb "${OUT_DIR}/"
echo "${KVER}" > "${OUT_DIR}/KERNEL_VERSION"
ls -lh "${OUT_DIR}"
