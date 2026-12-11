#!/usr/bin/env bash
set -euo pipefail

WORKDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_REPO="${KERNEL_REPO:-https://github.com/Redmi-MT6768/android_kernel_xiaomi_mt6768.git}"
KERNEL_BRANCH="${KERNEL_BRANCH:-twelve}"
DEFCONFIG="${DEFCONFIG:-shiva_defconfig}"
LOCALVERSION="${LOCALVERSION:--NetHunter-shiva}"
APPLY_EXTRA_WIFI_DRIVERS="${APPLY_EXTRA_WIFI_DRIVERS:-false}"

TD="${HOME}/android/toolchains"
CLANG_ROOT="${TD}/clang-10.0"
CCD64="${TD}/aarch64-4.9"
CCD32="${TD}/armhf-4.9"

NH_BUILDER="${WORKDIR}/nh-builder"
KDIR="${WORKDIR}/kernel_source"
OUT_DIR="${KDIR}/out"
MODULES_OUT="${WORKDIR}/modules_out"
OUTPUT_DIR="${WORKDIR}/output"

echo "=== [1/6] Setting up toolchains ==="
mkdir -p "${TD}" "${OUTPUT_DIR}"

if [ ! -d "${CLANG_ROOT}/bin" ]; then
  echo "Downloading Google Clang 10.0.4..."
  mkdir -p "${CLANG_ROOT}"
  curl -fsSL "https://kali.download/nethunter-images/toolchains/google_clang-10.0.4.tar.xz" -o /tmp/clang.tar.xz
  tar -xf /tmp/clang.tar.xz -C "${CLANG_ROOT}" --strip-components=1 || tar -xf /tmp/clang.tar.xz -C "${CLANG_ROOT}"
  rm -f /tmp/clang.tar.xz
fi

if [ ! -d "${CCD64}/bin" ]; then
  echo "Downloading GCC aarch64 4.9..."
  mkdir -p "${CCD64}"
  curl -fsSL "https://kali.download/nethunter-images/toolchains/google_aarch64-4.9.tar.xz" -o /tmp/gcc64.tar.xz
  tar -xf /tmp/gcc64.tar.xz -C "${CCD64}" --strip-components=1 || tar -xf /tmp/gcc64.tar.xz -C "${CCD64}"
  rm -f /tmp/gcc64.tar.xz
fi

if [ ! -d "${CCD32}/bin" ]; then
  echo "Downloading GCC armhf 4.9..."
  mkdir -p "${CCD32}"
  curl -fsSL "https://kali.download/nethunter-images/toolchains/google_armhf-4.9.tar.xz" -o /tmp/gcc32.tar.xz
  tar -xf /tmp/gcc32.tar.xz -C "${CCD32}" --strip-components=1 || tar -xf /tmp/gcc32.tar.xz -C "${CCD32}"
  rm -f /tmp/gcc32.tar.xz
fi

# Handle nested bin directory if tarball had an extra top-level folder
for tc_dir in "${CLANG_ROOT}" "${CCD64}" "${CCD32}"; do
  if [ ! -d "${tc_dir}/bin" ]; then
    nested="$(find "${tc_dir}" -maxdepth 2 -type d -name bin | head -n1 || true)"
    if [ -n "${nested}" ]; then
      parent="$(dirname "${nested}")"
      mv "${parent}"/* "${tc_dir}/"
    fi
  fi
done

export ARCH=arm64
export SUBARCH=arm64
export PATH="${CLANG_ROOT}/bin:${CCD64}/bin:${CCD32}/bin:${PATH}"
export LD_LIBRARY_PATH="${CLANG_ROOT}/lib64:${CLANG_ROOT}/lib:${LD_LIBRARY_PATH:-}"
export CLANG_TRIPLE=aarch64-linux-gnu-
export CROSS_COMPILE="${CCD64}/bin/aarch64-linux-android-"
export CROSS_COMPILE_ARM32="${CCD32}/bin/arm-linux-androideabi-"
export LOCALVERSION="${LOCALVERSION}"

echo "=== [2/6] Cloning NetHunter Kernel Builder & Kernel Source ==="
if [ ! -d "${NH_BUILDER}" ]; then
  git clone --depth=1 https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder.git "${NH_BUILDER}"
fi

if [ ! -d "${KDIR}" ]; then
  git clone --depth=1 -b "${KERNEL_BRANCH}" "${KERNEL_REPO}" "${KDIR}"
fi

echo "=== [3/6] Applying Kali NetHunter 4.14 patches ==="
PATCH_DIR="${NH_BUILDER}/patches/4.14"
BASE_PATCHES=(
  "add-wifi-injection-4.14.patch"
  "fix-ath9k-naming-conflict.patch"
  "add-ub500-to-btusb.patch"
  "fix-thread_info.h-compile-time-errors.patch"
  "fix-yylloc.dtc-lexer.lex.c_shipped.patch"
)
EXTRA_PATCHES=(
  "add-rtl8188eus-to-rtl8xxxu-drivers-4.14.patch"
  "add-rtl88xxau-5.6.4.2-drivers.patch"
)

apply_safe_patch() {
  local pfile="$1"
  if [ ! -f "${pfile}" ]; then
    echo "[SKIP] Missing patch: $(basename "${pfile}")"
    return 0
  fi
  if patch -d "${KDIR}" -p1 --dry-run -s < "${pfile}" >/dev/null 2>&1; then
    echo "[APPLY] $(basename "${pfile}")"
    patch -d "${KDIR}" -p1 < "${pfile}"
  else
    echo "[SKIP] $(basename "${pfile}") (already applied or incompatible with this tree)"
  fi
}

for p in "${BASE_PATCHES[@]}"; do
  apply_safe_patch "${PATCH_DIR}/${p}"
done

if [ "${APPLY_EXTRA_WIFI_DRIVERS}" = "true" ]; then
  for p in "${EXTRA_PATCHES[@]}"; do
    apply_safe_patch "${PATCH_DIR}/${p}"
  done
fi

# Fix out-of-tree dtc include path in shiva.dts
if [ -f "${KDIR}/arch/arm64/boot/dts/mediatek/shiva.dts" ]; then
  sed -i 's|#include <lancelot/cust.dtsi>|#include "lancelot/cust.dtsi"|g' "${KDIR}/arch/arm64/boot/dts/mediatek/shiva.dts"
fi

echo "=== [4/6] Configuring kernel (${DEFCONFIG} + nethunter_shiva.fragment) ==="
cd "${KDIR}"
make O="${OUT_DIR}" ARCH=arm64 "${DEFCONFIG}"
"${KDIR}/scripts/kconfig/merge_config.sh" -m -O "${OUT_DIR}" "${OUT_DIR}/.config" "${WORKDIR}/configs/nethunter_shiva.fragment"
make O="${OUT_DIR}" ARCH=arm64 olddefconfig

echo "=== [5/6] Building kernel ==="
THREADS="$(nproc)"
make -j"${THREADS}" O="${OUT_DIR}" ARCH=arm64 \
  CC=clang \
  CLANG_TRIPLE="${CLANG_TRIPLE}" \
  CROSS_COMPILE="${CROSS_COMPILE}" \
  CROSS_COMPILE_ARM32="${CROSS_COMPILE_ARM32}" \
  LOCALVERSION="${LOCALVERSION}"

if grep -q "CONFIG_MODULES=y" "${OUT_DIR}/.config"; then
  rm -rf "${MODULES_OUT}"
  mkdir -p "${MODULES_OUT}"
  make -j"${THREADS}" O="${OUT_DIR}" ARCH=arm64 \
    CC=clang \
    CLANG_TRIPLE="${CLANG_TRIPLE}" \
    CROSS_COMPILE="${CROSS_COMPILE}" \
    CROSS_COMPILE_ARM32="${CROSS_COMPILE_ARM32}" \
    INSTALL_MOD_PATH="${MODULES_OUT}" \
    modules_install
  rm -f "${MODULES_OUT}"/lib/modules/*/source "${MODULES_OUT}"/lib/modules/*/build
fi

echo "=== [6/6] Packaging AnyKernel3 and NetHunter zips ==="
BOOT_DIR="${OUT_DIR}/arch/arm64/boot"
KERNEL_IMG=""
for candidate in "Image.gz-dtb" "Image.gz" "Image"; do
  if [ -f "${BOOT_DIR}/${candidate}" ]; then
    KERNEL_IMG="${BOOT_DIR}/${candidate}"
    break
  fi
done

if [ -z "${KERNEL_IMG}" ]; then
  echo "ERROR: No compiled kernel image found in ${BOOT_DIR}"
  exit 1
fi
echo "Using kernel image: ${KERNEL_IMG}"

# 1. AnyKernel3 zip
AK_STAGE="${WORKDIR}/anykernel_stage"
rm -rf "${AK_STAGE}"
cp -r "${NH_BUILDER}/anykernel3" "${AK_STAGE}"
cp -f "${WORKDIR}/anykernel3/anykernel.sh" "${AK_STAGE}/anykernel.sh"
cp -f "${KERNEL_IMG}" "${AK_STAGE}/"
if [ -f "${BOOT_DIR}/dtbo.img" ]; then
  cp -f "${BOOT_DIR}/dtbo.img" "${AK_STAGE}/dtbo.img"
fi
if [ -d "${MODULES_OUT}/lib" ]; then
  mkdir -p "${AK_STAGE}/modules/system_root"
  cp -r "${MODULES_OUT}/lib" "${AK_STAGE}/modules/system_root/"
fi

(
  cd "${AK_STAGE}"
  zip -r9 "${OUTPUT_DIR}/AnyKernel3${LOCALVERSION}.zip" . -x "*.git*"
)

# 2. NetHunter-installer kernel zip
NH_STAGE="${WORKDIR}/nethunter_stage"
rm -rf "${NH_STAGE}"
mkdir -p "${NH_STAGE}"
cp -f "${KERNEL_IMG}" "${NH_STAGE}/"
if [ -f "${BOOT_DIR}/dtbo.img" ]; then
  cp -f "${BOOT_DIR}/dtbo.img" "${NH_STAGE}/dtbo.img"
fi
if [ -d "${MODULES_OUT}/lib" ]; then
  mkdir -p "${NH_STAGE}/modules/system_root"
  cp -r "${MODULES_OUT}/lib" "${NH_STAGE}/modules/system_root/"
fi

(
  cd "${NH_STAGE}"
  zip -r9 "${OUTPUT_DIR}/nethunter-kernel${LOCALVERSION}.zip" .
)

ls -lh "${OUTPUT_DIR}"
