#!/usr/bin/env bash
# Starts Quickshell; the autostart (hypr/conf/autostart.lua) and `lyne reload`
# both run this, so the shell always starts the same way.
#
# * 2 jemalloc arenas: by default every new worker thread gets an arena that
#   keeps its memory after the thread ends (~70 MB more RSS, same CPU).
# * Howdy: its PAM module passes openlog() a pointer into itself and is
#   unloaded after pam_end, so the next PAM log in the same process can crash
#   it, which would leave a locked session stuck. With face unlock on
#   (lock.howdy in state.json) and its PAM service (lock.pamService, default
#   "lyne-howdy") using pam_howdy.so, the module is preloaded so it is never
#   unloaded. Only for this process: apps the shell starts unset it.
#
# LYNE_PAM_DIR and LYNE_PAM_MODULES (folders, space separated) replace
# /etc/pam.d and the module folders in tests.

STATE="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/state.json"

service=""
if [[ -r "$STATE" ]] && command -v jq >/dev/null; then
    if [[ "$(jq -r '.lock.howdy == true' "$STATE" 2>/dev/null)" == true ]]; then
        service="$(jq -r '.lock.pamService // "lyne-howdy" | strings' "$STATE" 2>/dev/null)"
    fi
fi
pam_dir="${LYNE_PAM_DIR:-/etc/pam.d}"
[[ -n "$service" && "$service" != */* && -f "$pam_dir/$service" ]] || service=""

# Started from the shell (Settings' restart button), LD_PRELOAD is the old
# shell's: its pam_howdy.so goes, whether face unlock stays on or not
preload=""
IFS=: read -ra inherited <<<"${LD_PRELOAD:-}"
for lib in "${inherited[@]}"; do
    [[ -n "$lib" && "$lib" != */pam_howdy.so ]] && preload="${preload:+$preload:}$lib"
done
if [[ -n "$preload" ]]; then export LD_PRELOAD="$preload"; else unset LD_PRELOAD; fi

howdy=""
for dir in ${LYNE_PAM_MODULES:-/usr/lib64/security /usr/lib/security}; do
    [[ -r "$dir/pam_howdy.so" ]] && { howdy="$dir/pam_howdy.so"; break; }
done

if [[ -n "$howdy" && -n "$service" ]] && grep -Eq '^[[:space:]]*auth[[:space:]].*pam_howdy\.so' "$pam_dir/$service" 2>/dev/null; then
    export LD_PRELOAD="$howdy${LD_PRELOAD:+:$LD_PRELOAD}"
fi

export MALLOC_CONF=narenas:2
exec quickshell "$@"
