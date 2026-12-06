#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# TB323FU device configuration — 【最小内容替换】形态
# ============================================================================
# 本文件**只放设备侧配置**。
# product 继承链与 PRODUCT_* 身份字段都在 lineage_TB323FU.mk 里 —— 这是
# LineageOS 的标准分工（对照官方同平台树：FAIR-lineage.mk / FAIR-device.mk）。
# 把职责混在一起会导致 PRODUCT_* 落在错误的继承层。
# ============================================================================
#
# 本设备树**故意不 inherit 任何 vendor blobs 树**。
# 常规设备树会写：
#     $(call inherit-product, vendor/<oem>/<device>/<device>-vendor.mk)
# 那会把厂商 HAL / 库 / 固件打进 system 侧镜像。本项目不这么做的原因：
#   * 硬件层（vendor / odm / vendor_dlkm / system_dlkm）在设备上**保持原厂**、不参与编译；
#   * 厂商 blobs 与内核 ABI 绑死（本机内核 6.12.69-android16-6），混进来只会制造 VINTF/符号冲突；
#   * 真正需要换掉的只有 userland framework —— 那正是本设备树的产出。
# ============================================================================

# ---------------------------------------------------------------------------
# 屏幕
# ---------------------------------------------------------------------------
# ⚠️ 密度 440 已移到 **BoardConfig.mk**（它的消费者在 BoardConfig 阶段；见那边的注释），
#    不要在这里重复设。
# 分辨率 3040×1904 —— **已核实，两个独立来源**（work\research\B-tb323fu-hardware.md §1）：
#   ① handoff\2026-10-12-flash1\grab\logfs-full.strings.txt:29773 —— ABL 自打印
#      `DisplayDxe: Resolution 1904x3040`
#   ② handoff\2026-10-12-flash1\grab\dmesg.txt:2810 —— 内核 `hactive=1904, vactive=3040, fps=120`
#   面板 CSOT + NT36523N（dmesg.txt:2040），双 DSI（:2066），30~165 Hz（:2067-2087）。
#   注意：这两个必须留在 product 层 —— `vendor/lineage/config/common.mk` 用 `?=` 只在未设时
#   给 1080×1920 默认，我们必须先于它赋值才生效（继承顺序不能反，见 A 报告 §5.3 缺口 5）。
TARGET_SCREEN_HEIGHT := 3040
TARGET_SCREEN_WIDTH := 1904

# 平板形态（同厂商参考树的 device.mk 里也有这一行）
#  来源：子代理 A 的对照报告 §5.3 缺口 6（lolipuru asphalt 的 device.mk:25）
PRODUCT_CHARACTERISTICS := tablet

# ---------------------------------------------------------------------------
# AAPT
# ---------------------------------------------------------------------------
PRODUCT_AAPT_CONFIG := normal
# ★ 参考树（联想同厂 8.8" 平板 sm8475-common/common.mk:33-34）用 **xxhdpi**；本机 440 dpi 也落在
#   xxhdpi(480) 桶（AOSP 分级 xhdpi=320 / xxhdpi=480）。
#   修正记录：我先前写的是 xhdpi，那是**错的** —— 会让 system 只打 320dpi 资源，
#   在 440dpi 屏上图标被放大发糊。此项不阻塞编译、只影响观感，因此错了很难事后察觉。
PRODUCT_AAPT_PREF_CONFIG := xxhdpi

# ---------------------------------------------------------------------------
# Soong
# ---------------------------------------------------------------------------
PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)
# TB323FU: 可选预装应用（2026-11-22 用户需求）。
# Via.apk / GameHub.apk 是联想专有文件，**不随本仓库分发**。
# 如需恢复预装，把两个 APK 放进 preinstall/，并按 preinstall/README.md 取消注释两处：
#   ① 本文件下方的 include；② Android.bp 里的 android_app_import 片段（README 内附全文）。
-include $(LOCAL_PATH)/preinstall/local.mk

# TB323FU: 1.227x default animation rate (user request 2026-11-22)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-anim-default.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/tb323fu-anim-default.rc \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-anim-default.sh:$(TARGET_COPY_OUT_SYSTEM)/etc/tb323fu-anim-default.sh \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-vib-default.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/tb323fu-vib-default.rc \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-vib-default.sh:$(TARGET_COPY_OUT_SYSTEM)/etc/tb323fu-vib-default.sh



# ---------------------------------------------------------------------------
# TODO（等编译跑起来后按实际报错处理）
# ---------------------------------------------------------------------------
# TODO(1) overlay：若要当平板桌面用，需要把 `config_isDesktopModeSupported := true`
#         写进 overlay —— 先例作者实测：缺这一条时"小窗/桌面模式"相关配置会被整体忽略。
#         （来源：AwHsR15/aviumui-y700-2023-asphalt 的 README）
# TODO(2) VINTF：本设备树暂不提供 framework compatibility matrix 片段。原厂 device matrix
#         会有若干条要求无人认领；按 AOSP 源码，boot 期这类不匹配只 Slog.e，不阻塞启动。
# TODO(3) 不 inherit vendor blobs 树 ⇒ PRODUCT_PACKAGES 里不要引用任何 vendor/lenovo 下的目标，
#         否则会在 soong/kati 阶段报 "module not found"。

# ---------------------------------------------------------------------------
# 保留此行作为说明（不要打开）
# ---------------------------------------------------------------------------
# $(call inherit-product, vendor/lenovo/TB323FU/TB323FU-vendor.mk)


# ---------------------------------------------------------------------------
# EARLY LOG CAPTURE (debug build only): snapshot kernel/init logs into the
# AVB-unprotected metadata partition; read back via EDL after a hang.
# 2026-11-10: added while bringing up full-user-space LOS.
# ---------------------------------------------------------------------------
# P1-3 A-class cleanup (2026-11-13): diagnostic logdump install removed from release builds.
# It caused permissive-only AVCs (logdump/logpersist/kmsg) and was involved in the F0 /metadata
# logdump->superblock corruption incident. Keep the sources under device/lenovo/TB323FU/logdump/
# for explicit bring-up builds only (not installed by default).
# PRODUCT_COPY_FILES += \
#     device/lenovo/TB323FU/logdump/logdump.sh:$(TARGET_COPY_OUT_SYSTEM)/bin/logdump.sh \
#     device/lenovo/TB323FU/logdump/logdump.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/logdump.rc

# ---------------------------------------------------------------------------
# Framework / Settings resource overlays (static RRO merge)
# ---------------------------------------------------------------------------
#   overlay/frameworks/base/core/res/res/values/config.xml
#     - config_showNavigationBar = true (device has no hardware nav keys)
#   overlay/packages/apps/Settings/res/values/lineage_config.xml
#     - config_show_peak_refresh_rate_switch / config_show_min_refresh_rate_switch
#       = true (expose refresh-rate pickers in Display settings)
# Android 17 build/make still merges DEVICE_PACKAGE_OVERLAYS statically into the
# target APK when PRODUCT_ENFORCE_RRO_TARGETS is not set (see
# build/make/core/package_internal.mk:137-160); no separate RRO APK is produced.
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay

# TB323FU per-mode compositor scheduling (validated on clean boot 2026-11-14).
# Stock QCOM HWC requires a two-cycle SF presentation target at lower refresh rates.
# Keep the App budget and 144/165Hz paths unchanged.
# 120Hz: 11.5ms SF budget validated with repeated same-binary A/C/A motion traces.
PRODUCT_SYSTEM_PROPERTIES += \
    debug.sf.late.sf.duration.30=43833333 \
    debug.sf.early.sf.duration.30=43833333 \
    debug.sf.earlyGl.sf.duration.30=43833333 \
    debug.sf.late.sf.duration.60=27166666 \
    debug.sf.early.sf.duration.60=27166666 \
    debug.sf.earlyGl.sf.duration.60=27166666 \
    debug.sf.late.sf.duration.90=23000000 \
    debug.sf.early.sf.duration.90=23000000 \
    debug.sf.earlyGl.sf.duration.90=23000000 \
    debug.sf.late.sf.duration.120=11500000 \
    debug.sf.early.sf.duration.120=11500000 \
    debug.sf.earlyGl.sf.duration.120=11500000

# ---------------------------------------------------------------------------
# TB323FU 2026-11-22: surfaceflinger background blur + release identity.
#
# WHY: the 2026-11-19 package relied on a post-build build.prop INJECTION step to
# carry these. The v2 packager (fixed-slot-B, no VAB) deliberately does NOT inject,
# so they were silently lost -> `ro.surface_flinger.supports_background_blur` ended
# up EMPTY on device and SurfaceFlinger disabled background blur entirely
# (user report 2026-11-22 18:44: "模糊不见了，全部模糊都丢失了").
# Putting them in the BUILD means every future package carries them.
# ---------------------------------------------------------------------------
PRODUCT_SYSTEM_PROPERTIES += \
    ro.surface_flinger.supports_background_blur=1 \
    ro.tb323fu.release=20261203 \
    ro.product.motodesktop=1 \
    ro.product.countrycode=CN \
    ro.product.locale.language=zh-Hans \
    ro.product.locale.region=CN \
    ro.product.wifi_indication=true \
    ro.product.ota.model=TB323FU_CN_DF

# ---------------------------------------------------------------------------
# TB323FU uifix3 (2026-11-23): QQ 平板模式（真机验证通过）
# 反编译证据：QQ 9.3.85 com.tencent.common.config.pad.PadUtil#c() 对 Build.BRAND=Lenovo
# 只读 SystemProperties.get("ro.config.zui.devicetype")，仅 PAD / PAD_WITH_SIM 判为 TABLET。
# 与 ro.product.model/brand/manufacturer 无关（R1–R3 三轮实测无效）。ZUI 原厂有此属性。
# ---------------------------------------------------------------------------
PRODUCT_SYSTEM_PROPERTIES += \
    ro.config.zui.devicetype=PAD

# ---------------------------------------------------------------------------
# TB323FU 2026-11-23 (uifix5b): 让「设置 → 系统更新 → 本地导入」能校验我们自己的包。
# otacerts.zip 默认只含 AOSP testkey（指纹 A4:0D:A8:0A…），而发布包用 release 私钥签名
# （指纹 01:9C:05:BC…）⇒ Updater 报 "Verification failed, file has been deleted"。
# PRODUCT_EXTRA_RECOVERY_KEYS 会把证书一并打进 /system/etc/security/otacerts.zip。
# ---------------------------------------------------------------------------
PRODUCT_EXTRA_RECOVERY_KEYS += \
    $(LOCAL_PATH)/keys/release

# TB323FU 2026-11-23 (uifix5d): system 侧的 /system/etc/security/otacerts.zip 由
# PRODUCT_EXTRA_OTA_KEYS 决定（见 build/make/target/product/security/Android.bp 注释），
# 只加 PRODUCT_EXTRA_RECOVERY_KEYS 只会改 recovery 那份 ramdisk 里的。
# 两者都加，才能让「系统 OTA 本地导入」和「recovery 刷卡」都认 release 证书。
PRODUCT_EXTRA_OTA_KEYS += \
    $(LOCAL_PATH)/keys/release

# ---------------------------------------------------------------------------
# TB323FU 2026-11-30 (bt-audio): 经典蓝牙音频 profile 进 ROM 本体。
#
# 现状（2026-11-30 真机取证）：/vendor/build.prop 里只有 BAP/VCP/CSIP/MCP/CCP/HAP/ASHA
# 这 8 条 LE Audio 族属性 + 手工模块注入的 hid.host；a2dp.source / avrcp.target /
# avrcp.controller / hfp.ag / hid.device / map.server / pbap.server 全缺，
# 而 AOSP 的 BluetoothProperties.sysprop 对这些 key 都**没有 default_value**，
# 读不到即 false ⇒ AdapterServiceConfig 不启 A2dpService/HeadsetService/AvrcpTarget，
# 表现为「蓝牙耳机能配对但不能听歌」。证据：out/2026-11-30-bt-audio/evidence/。
#
# 为什么放 PRODUCT 而不是 vendor.prop：/vendor/build.prop 是 444 行原厂合并产物
# （含 lgsi/attestation/市场名等 54 行树外条目），重出 vendor.img 会丢这些；
# 而属性加载顺序 system → system_ext → vendor → odm → **product**（product 最后、
# 覆盖前者，system/core/init/property_service.cpp:1208-1224），放 product 既不动
# vendor 又能覆盖。改动只影响 product 分区。
# ---------------------------------------------------------------------------
PRODUCT_PRODUCT_PROPERTIES += \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.avrcp.controller.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true \
    bluetooth.profile.hid.device.enabled=true \
    bluetooth.profile.map.server.enabled=true \
    bluetooth.profile.pbap.server.enabled=true \
    bluetooth.profile.hid.host.enabled=true

# ---------------------------------------------------------------------------
# TB323FU 2026-11-30: 内置能效调优 daemon（不依赖 Magisk 模块）
#
# 「设置 → 系统 → 设备能效」写入 Settings.Global: sm8850_tune_profile / sm8850_tune_therm，
# 本 daemon 以 root 轮询该值并写 cpufreq / kgsl；therm=high 时周期性重写上限，
# 覆盖 thermal-engine 的 43/45℃ 降档，使甜点频率（1.99/2.11GHz）稳定保持。
# ---------------------------------------------------------------------------
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-tuner.sh:$(TARGET_COPY_OUT_SYSTEM)/bin/tb323fu-tuner.sh \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-tuner.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/tb323fu-tuner.rc \
    $(LOCAL_PATH)/tb323fu-defaults/tb323fu-thermal-high.conf:$(TARGET_COPY_OUT_SYSTEM)/etc/tb323fu-thermal-high.conf
