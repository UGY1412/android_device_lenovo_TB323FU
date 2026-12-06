#!/system/bin/sh
# TB323FU uifix3 (2026-11-23): 震动兜底。
# 背景：`persist.vendor.disable.vibrator` 是联想/QTI 私有属性，QTI 开环震动 HAL
# (vendor.qti.hardware.vibratorOL.impl.so) 在服务启动时读取它决定是否驱动马达；
# 一旦被置 true，整机触感全无，且 persists 到 /data/property 跨刷机保留。
# LineageOS 的振动开关走 Settings（Global/System），不使用这个私有属性，
# 因此这里只做「纠正为 false」，不提供开启入口。
# 必须挂在 post-fs-data（HAL 启动之前）执行，boot_completed 之后改已无效。
cur="$(getprop persist.vendor.disable.vibrator)"
if [ "$cur" = "true" ]; then
  setprop persist.vendor.disable.vibrator false
  log -t TB323FU "vibrator: persist.vendor.disable.vibrator true -> false (HAL needs this before start)"
fi
if [ "$(getprop persist.vendor.vibrate.pkg)" != "" ]; then
  setprop persist.vendor.vibrate.pkg ""
fi
