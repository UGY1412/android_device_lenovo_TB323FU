# preinstall/ — 可选预装应用（不随仓库分发）

本目录**故意不含任何 APK**。

`Via.apk`（2.6 MB）与 `GameHub.apk`（75 MB）是从联想原厂固件提取的**专有应用**，仓库不
分发它们（版权与再分发边界见 `docs/COMPLIANCE.md`）。设备树本身在没有它们的情况下可以
正常构建；`device.mk` 只保留一行 `-include $(LOCAL_PATH)/preinstall/local.mk`。

## 需要预装时怎么做

1. 从你自己的原厂固件（或设备 `/product/app/`）取出两个 APK，放到本目录：

   ```bash
   ls preinstall/
   # Via.apk  GameHub.apk
   ```

2. 新建 `preinstall/local.mk`（本目录已提供 `local.mk.example`，复制改名即可）：

   ```make
   PRODUCT_PACKAGES += \
       TB323FU_Via \
       TB323FU_GameHub
   ```

3. 把下面两个 `android_app_import` 片段追加到**上一级** `Android.bp` 的
   `soong_namespace {}` 之后。GameHub 需要重签与解压 JNI 库，所以用 `certificate: "platform"`；
   Via 是预签名包，保留 `presigned: true`。

   ```blueprint
   android_app_import {
       name: "TB323FU_Via",
       apk: "preinstall/Via.apk",
       presigned: true,
       preprocessed: true,
       product_specific: true,
       dex_preopt: {
           enabled: false,
       },
   }

   android_app_import {
       name: "TB323FU_GameHub",
       apk: "preinstall/GameHub.apk",
       certificate: "platform",
       product_specific: true,
       dex_preopt: {
           enabled: false,
       },
   }
   ```

4. `preinstall/*.apk` 与 `preinstall/local.mk` 已在 `.gitignore` 中忽略，避免误提交专有文件
   或本地构建开关。构建后它们会进入 `/product/app/`，用户可在设置里卸载（与原厂行为一致）。

## 已验证的事实（来自本项目 2026-11-22 真机）

- 两个应用都以 `product_specific` 装进 `/product/app`；
- GameHub 的 JNI `.so` 是压缩存储，必须让 Soong 重签并解压，不能 `presigned: true` 直接塞入；
- 卸载后不影响系统更新与开机。
