#!/system/bin/sh
# TB323FU: apply the 1.0x default animation rate exactly once per install.
# The user can change the three scales later; this hook never overrides a changed value.
[ "$(getprop persist.tb323fu.animstock)" = "1" ] && exit 0
settings put global window_animation_scale 1.0
settings put global transition_animation_scale 1.0
settings put global animator_duration_scale 1.0
settings put system window_animation_scale 1.0
settings put system transition_animation_scale 1.0
setprop persist.tb323fu.animstock 1
log -t TB323FU "animation scales set to 1.0 (one-shot default)"
