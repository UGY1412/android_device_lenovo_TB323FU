#!/system/bin/sh
# TB323FU 内置能效调优 daemon（ROM 自带，不需要 Magisk 模块）
#
# 读 Settings.Global:
#   sm8850_tune_profile : daily | powersave | perf
#   sm8850_tune_therm   : stock | high
#
# 档位（用户 2026-11-30 指定）：
#   daily      完全不干预（2A 出厂语义）：不写任何频率节点，thermal-engine 原厂规则照常
#              只在「从别的档切回」时恢复一次出厂值，之后不再周期性写
#   powersave  天花板钉在甜点 1996800/2112000，GPU 上限档 6（646MHz）
#   perf       地板提到甜点 1996800/2112000，天花板给满血 3628800/4608000
#
# 温控两档：
#   stock  原厂 /vendor/etc/thermal-engine_cpu_0.conf（35/43/45/47/49℃）
#   high   bind mount /system/etc/tb323fu-thermal-high.conf 到该路径，
#          阈值改为 35/52/56/60/64℃，52℃ 才落到甜点 1996800
#
# 关键实测（2026-12-01）：
#   · 一旦 cooling device 被 thermal-engine 置位，内核会把 scaling_min/max 都夹到
#     该档位，周期性重写 scaling_* 无法对抗（写进去立刻被夹回）。
#     所以本 daemon 不做「反压制」；真正的办法是换 thermal 阈值（high 档）。
#   · umount /vendor/etc/thermal-engine_cpu_0.conf 前必须先 stop thermal-engine，
#     否则 EBUSY。

LOG=/data/system/tb323fu_tuner.log
POL0=/sys/devices/system/cpu/cpufreq/policy0
POL6=/sys/devices/system/cpu/cpufreq/policy6
GPU=/sys/class/kgsl/kgsl-3d0
TGT=/vendor/etc/thermal-engine_cpu_0.conf
SRC=/system/etc/tb323fu-thermal-high.conf

MAX0=3628800; MAX6=4608000
MIN0=384000;  MIN6=768000
SWEET0=1996800; SWEET6=2112000
GPU_PS=6

log() { echo "[$(date '+%m-%d %H:%M:%S')] $*" >> "$LOG" 2>/dev/null; }
rd() { [ -f "$1" ] && cat "$1" 2>/dev/null; }
wr() { echo "$2" > "$1" 2>/dev/null; }
cur() { settings get global "$1" 2>/dev/null; }

apply_profile() {
  case "$1" in
  daily)
    # 恢复出厂：不设地板（内核默认 384000/768000），天花板给满血
    wr $POL0/scaling_min_freq $MIN0
    wr $POL6/scaling_min_freq $MIN6
    wr $POL0/scaling_max_freq $MAX0
    wr $POL6/scaling_max_freq $MAX6
    wr $GPU/max_pwrlevel 0
    ;;
  powersave)
    wr $POL0/scaling_min_freq $MIN0
    wr $POL6/scaling_min_freq $MIN6
    wr $POL0/scaling_max_freq $SWEET0
    wr $POL6/scaling_max_freq $SWEET6
    wr $GPU/max_pwrlevel $GPU_PS
    ;;
  perf)
    wr $POL0/scaling_min_freq $SWEET0
    wr $POL6/scaling_min_freq $SWEET6
    wr $POL0/scaling_max_freq $MAX0
    wr $POL6/scaling_max_freq $MAX6
    wr $GPU/max_pwrlevel 0
    ;;
  *)
    log "未知档位 $1"; return 1 ;;
  esac
  log "档位 -> $1 (min $(rd $POL0/scaling_min_freq)/$(rd $POL6/scaling_min_freq) max $(rd $POL0/scaling_max_freq)/$(rd $POL6/scaling_max_freq) gpu_max $(rd $GPU/max_pwrlevel))"
}

te_stop()  { stop thermal-engine 2>/dev/null;  sleep 3; }
te_start() { start thermal-engine 2>/dev/null; sleep 2; }

mounted() { grep -q "thermal-engine_cpu_0" /proc/mounts 2>/dev/null; }

apply_therm() {
  case "$1" in
  stock)
    if mounted; then
      te_stop
      n=0
      while [ $n -lt 4 ]; do
        umount "$TGT" 2>/dev/null && break
        n=$((n + 1))
        sleep 2
      done
      te_start
      if mounted; then
        log "温控 -> stock 失败：仍挂着"
      else
        log "温控 -> stock（已恢复原厂配置）"
      fi
    else
      log "温控 -> stock（已是原厂配置）"
    fi
    ;;
  high)
    if mounted; then
      log "温控 -> high（已挂载）"
      return 0
    fi
    [ -f "$SRC" ] || { log "缺少 $SRC"; return 1; }
    chmod 644 "$SRC" 2>/dev/null
    if mount --bind "$SRC" "$TGT" 2>/dev/null; then
      te_stop; te_start
      log "温控 -> high（35/52/56/60/64℃）"
    else
      log "温控 -> high 失败（bind mount 被拒）"
      return 1
    fi
    ;;
  *)
    log "未知温控 $1"; return 1 ;;
  esac
}

i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 180 ]; do
  sleep 1
  i=$((i + 1))
done
sleep 4

P=$(cur sm8850_tune_profile); [ -n "$P" ] || P=daily
T=$(cur sm8850_tune_therm);   [ -n "$T" ] || T=stock
apply_therm "$T"
apply_profile "$P"
log "启动应用 profile=$P therm=$T"

LAST_P=$P
LAST_T=$T
while true; do
  P=$(cur sm8850_tune_profile); [ -n "$P" ] || P=daily
  T=$(cur sm8850_tune_therm);   [ -n "$T" ] || T=stock
  if [ "$P" != "$LAST_P" ]; then
    apply_profile "$P"
    LAST_P=$P
  fi
  if [ "$T" != "$LAST_T" ]; then
    apply_therm "$T"
    apply_profile "$P"
    LAST_T=$T
  fi
  sleep 2
done
