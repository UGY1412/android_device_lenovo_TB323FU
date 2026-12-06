#!/usr/bin/env bash
# 从你合法持有的原厂固件提取构建所需的原厂二进制（本仓库不包含它们）。
#
# 用法:
#   bash tools/extract-stock-images.sh /path/to/boot.img [dtbo.img]
#   bash tools/extract-stock-images.sh /path/to/firmware-dir/
#
# 产出:
#   prebuilt/Image        ← boot.img 内的 kernel（编译期 VINTF 检查需要）
#   prebuilts/dtbo.img    ← dtbo.img 原样拷贝（刷机时用；不参与编译）
#
# 期望值（本项目实测，2026-10-06 全量回读）:
#   Image  sha256 = bb251454c689ad55ab4fad6580ffffc6eb47f8ca6414e70b617b4d95c3bec69c
#   Image  bytes  = 42,097,152
# 若你的固件版本不同，sha256 会不同；脚本会打印实际值并给出警告，不阻断（编译只要求文件存在）。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXPECT_IMAGE_SHA="bb251454c689ad55ab4fad6580ffffc6eb47f8ca6414e70b617b4d95c3bec69c"

BOOT_IMG=""
DTBO_IMG=""
if [ $# -ge 1 ]; then
  if [ -d "$1" ]; then
    BOOT_IMG="$1/boot.img"; DTBO_IMG="$1/dtbo.img"
  else
    BOOT_IMG="$1"; [ $# -ge 2 ] && DTBO_IMG="$2"
  fi
else
  echo "用法: $0 <boot.img|firmware-dir> [dtbo.img]" >&2
  exit 2
fi

[ -f "$BOOT_IMG" ] || { echo "找不到 boot.img: $BOOT_IMG" >&2; exit 2; }

UNPACK_PY="${ANDROID_BUILD_TOP:-}/system/tools/mkbootimg/unpack_bootimg.py"
if [ ! -f "$UNPACK_PY" ]; then
  echo "找不到 unpack_bootimg.py；请在已 repo sync 的 LineageOS 树内 source build/envsetup.sh 后运行，" >&2
  echo "或显式设置 ANDROID_BUILD_TOP=/path/to/los24。" >&2
  exit 2
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo ">> unpack: $BOOT_IMG"
python3 "$UNPACK_PY" --boot_img "$BOOT_IMG" --out "$TMP/boot" >/dev/null
KERNEL="$TMP/boot/kernel"
[ -f "$KERNEL" ] || { echo "该 boot.img 中没有 kernel 条目（可能是 GKI vendor_boot 形态）" >&2; exit 3; }

mkdir -p "$HERE/prebuilt"
cp -f "$KERNEL" "$HERE/prebuilt/Image"
ACT_SHA="$(sha256sum "$HERE/prebuilt/Image" | awk '{print $1}')"
ACT_SIZE="$(stat -c%s "$HERE/prebuilt/Image")"
echo "    prebuilt/Image $ACT_SIZE B  sha256 $ACT_SHA"
if [ "$ACT_SHA" = "$EXPECT_IMAGE_SHA" ]; then
  echo "    OK: 与项目实测一致"
else
  echo "    WARN: 与项目实测不一致（$EXPECT_IMAGE_SHA）——不同固件版本可能不同；编译可用，但请记录你的版本。" >&2
fi

if [ -n "$DTBO_IMG" ] && [ -f "$DTBO_IMG" ]; then
  mkdir -p "$HERE/prebuilts"
  cp -f "$DTBO_IMG" "$HERE/prebuilts/dtbo.img"
  echo "    prebuilts/dtbo.img $(stat -c%s "$HERE/prebuilts/dtbo.img") B  sha256 $(sha256sum "$HERE/prebuilts/dtbo.img" | awk '{print $1}')"
else
  echo "    (可选) 未提供 dtbo.img；只影响刷机包，不影响编译。"
fi

echo "完成。"
