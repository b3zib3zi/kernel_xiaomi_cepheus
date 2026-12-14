#!/bin/bash
# SPDX-License-Identifier: GPL-2.0
#
# reVeniR kernel build script - Xiaomi Mi 9 (cepheus)
#
# Usage: ./build.sh [clean]
#
# Needs clang/lld 19 plus aarch64 and arm32 GNU binutils, e.g. on Ubuntu 24.04:
#   apt install clang-19 lld-19 llvm-19 flex bison bc libssl-dev zip \
#       binutils-aarch64-linux-gnu gcc-arm-linux-gnueabi
#
# The result is $ZIP_DIR/reVeniR-<ver>-cepheus-A15-KSUN-<ksun>-SUSFS-<susfs>-<date>.zip

set -e

# Version of this kernel and of the parts it carries
REVENIR_VER="${REVENIR_VER:-1.2}"
ANDROID_VER="A15"
KSUN_VER="3.4.2"
SUSFS_VER="2.4.0"

# KernelSU-Next derives its version from the commit count of its checkout
# (465490a2 => 33314). The patch below carries it to 33322, so pin both
# the number and the tag the manager shows.
KSU_VERSION_OVERRIDE="${KSU_VERSION_OVERRIDE:-33322}"
KSU_VERSION_TAG_OVERRIDE="${KSU_VERSION_TAG_OVERRIDE:-v${KSUN_VER}-legacy-susfs}"
KSU_COMMIT="465490a26667ba4cf00b3be975a7e28e53978829"
KSU_PATCH="KernelSU-Next-susfs-2.4.0-uapi5.patch"
# Applied after the glue: the log cleanup (allowlist part of KernelSU-Next
# dev b462d4c1, app names kept out of the log). The glue itself carries the
# setresuid part.

DEFCONFIG="cepheus_defconfig"
KERNEL_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${OUT_DIR:-$KERNEL_DIR/out}"
# AnyKernel3 template (anykernel.sh, tools/, META-INF/), not part of this repo
ANYKERNEL_DIR="${ANYKERNEL_DIR:-$HOME/anykernel}"
ZIP_DIR="${ZIP_DIR:-$KERNEL_DIR/..}"
LLVM_BIN="${LLVM_BIN:-/usr/lib/llvm-19/bin}"

BUILD_DATE="${BUILD_DATE:-$(date +%Y%m%d)}"
ZIP_NAME="reVeniR-${REVENIR_VER}-cepheus-${ANDROID_VER}-KSUN-${KSUN_VER}-SUSFS-${SUSFS_VER}-${BUILD_DATE}.zip"

export PATH="$LLVM_BIN:$PATH"

# The kernel version (uname) stays neutral: 4.14.357-openela-perf, built by
# build-user@build-host. Only the kernel log names the build, in one line at
# boot ("reVeniR 1.2-<commit>"), which apps cannot read.
REVENIR_BUILD="${REVENIR_VER}-$(git -C "$KERNEL_DIR" rev-parse --short=10 HEAD 2>/dev/null || echo local)"

MAKE_ARGS=(
	-j"$(nproc)"
	O="$OUT_DIR"
	ARCH=arm64
	SUBARCH=arm64
	LLVM=1
	LLVM_IAS=1
	CROSS_COMPILE=aarch64-linux-gnu-
	CROSS_COMPILE_ARM32=arm-linux-gnueabi-
	KBUILD_BUILD_USER="${KBUILD_BUILD_USER:-build-user}"
	KBUILD_BUILD_HOST="${KBUILD_BUILD_HOST:-build-host}"
	REVENIR_BUILD="$REVENIR_BUILD"
	KSU_VERSION_OVERRIDE="$KSU_VERSION_OVERRIDE"
	KSU_VERSION_TAG_OVERRIDE="$KSU_VERSION_TAG_OVERRIDE"
)

cd "$KERNEL_DIR"

# KernelSU-Next: official legacy commit plus the SUSFS glue patch
if [ ! -f KernelSU-Next/kernel/Kbuild ]; then
	echo "-- fetching KernelSU-Next $KSU_COMMIT"
	rm -rf KernelSU-Next
	git clone https://github.com/KernelSU-Next/KernelSU-Next.git KernelSU-Next
	git -C KernelSU-Next checkout -q "$KSU_COMMIT"
fi
# An existing checkout is reused, so make sure it is the expected commit
if [ "$(git -C KernelSU-Next rev-parse HEAD 2>/dev/null)" != "$KSU_COMMIT" ]; then
	echo "KernelSU-Next is not at $KSU_COMMIT; remove KernelSU-Next/ and run again"
	exit 1
fi
# Patches applied on top of the pinned commit, in order. Each is applied only
# if it is not applied yet; a checkout that neither matches nor accepts a patch
# (for example one with a different SUSFS glue) is treated as modified, and the
# build stops instead of changing it.
KSU_PATCHES=("$KSU_PATCH" KernelSU-Next-quiet-logs.patch)
for P in "${KSU_PATCHES[@]}"; do
	if git -C KernelSU-Next apply -R --check -p1 "$KERNEL_DIR/$P" 2>/dev/null; then
		: # already applied
	elif git -C KernelSU-Next apply --check -p1 "$KERNEL_DIR/$P" 2>/dev/null; then
		echo "-- applying $P"
		git -C KernelSU-Next apply -p1 "$KERNEL_DIR/$P"
	else
		echo "KernelSU-Next: $P neither applies nor is already applied;"
		echo "the checkout looks modified. remove KernelSU-Next/ and run again"
		exit 1
	fi
done
# Refuse a non-reproducible build: tracked changes must stay within the files
# these patches touch. Untracked files are left untouched, never cleaned.
ksu_allowed=$(for P in "${KSU_PATCHES[@]}"; do git -C KernelSU-Next apply --numstat -p1 "$KERNEL_DIR/$P"; done | awk '{print $3}' | sort -u)
ksu_modified=$( { git -C KernelSU-Next diff --name-only; git -C KernelSU-Next diff --cached --name-only; } | sort -u )
ksu_unexpected=$(comm -23 <(printf '%s\n' "$ksu_modified") <(printf '%s\n' "$ksu_allowed") | sed '/^$/d')
if [ -n "$ksu_unexpected" ]; then
	echo "KernelSU-Next has unexpected local changes:"
	printf '  %s\n' $ksu_unexpected
	echo "remove KernelSU-Next/ and run again"
	exit 1
fi

if [ "$1" = "clean" ]; then
	rm -rf "$OUT_DIR"
fi

START=$(date +%s)

make "${MAKE_ARGS[@]}" "$DEFCONFIG"
# The KernelSU-Next Kbuild changes seccomp.h and a few SELinux files when
# it is built. Build those parts first, so that the rest of the kernel is
# compiled against the changed files and not partly against the old ones.
make "${MAKE_ARGS[@]}" security/selinux/ drivers/kernelsu/
make "${MAKE_ARGS[@]}"

IMAGE="$OUT_DIR/arch/arm64/boot/Image.gz-dtb"
[ -f "$IMAGE" ] || { echo "build failed: $IMAGE missing"; exit 1; }

if [ -f "$ANYKERNEL_DIR/anykernel.sh" ]; then
	cp "$IMAGE" "$ANYKERNEL_DIR/"
	rm -f "$ZIP_DIR/$ZIP_NAME"
	(cd "$ANYKERNEL_DIR" && zip -r9 "$ZIP_DIR/$ZIP_NAME" . -x '.git/*' '*.zip')
	echo "-- $ZIP_DIR/$ZIP_NAME"
else
	echo "-- no AnyKernel3 template in $ANYKERNEL_DIR, image only: $IMAGE"
fi

END=$(date +%s)
echo "### build completed in $(((END - START) / 60)) min $(((END - START) % 60)) s"
