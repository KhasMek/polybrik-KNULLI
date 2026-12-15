#!/bin/bash
# PolyBrik launcher for KNULLI on the TrimUI Brick. Copy this file and the folder "polybrik" next to
# it into roms/ports on the SD card. KNULLI runs it as: /bin/bash /userdata/roms/ports/PolyBrik.sh
# Self-contained: no PortMaster. It leaves the CPU governor to KNULLI's own POWER MODE option.
#
# Your files (projects, samples, patches, settings) live in the data folder, never in "polybrik":
#   /userdata/saves/polybrik    when /userdata/saves is writable (KNULLI creates it)
#   polybrik/data               otherwise
# Logs of the last runs are in the data folder under Logs/.
#
# Settings (environment variables):
#   POLYBRIK_AUDIO_PERIOD  PipeWire period for the app's stream in frames: 256, 512 (default) or 1024
#   POLYBRIK_AUDIO_CMD   the player command the app streams raw 44100 Hz stereo int16 to
#   POLYBRIK_ARGS        extra arguments for tracker-sdl
# Switches (empty files in the data folder): no-scale (screen 1:1), nearest-scale (stretch
# without smoothing), audio-period-256 or
# audio-period-1024 (less delay or fewer clicks than the default 512), generic-r4 and log-input (debugging).
# A file extra-args in the data folder: its first line is used as POLYBRIK_ARGS when that is not set (testing).

APP=polybrik
KEEP_LOGS=8
child=""

log() { echo "launcher: $*"; }

# Device state at start: the device has no console, so the log is the only record.
device_state() {
    log "kernel: $(uname -r)"
    log "firmware: $(cat /usr/share/knulli/knulli.version 2>/dev/null)"
    log "governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)"
    log "free: $(df -h "$DATA" 2>/dev/null | tail -1)"
    log "sink: $(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | grep -m1 'node.name' | tr -d ' *')"
}

# Factory content shipped in the app folder (content/), applied once per content version:
# sample packs under content/Samples/ belong to the app and are replaced whole, and so are the
# firmware's own files in System (synth plugins, fonts, texts). Everything else (patches, themes,
# licence files) is copied only where no file of that name exists.
DEFAULT_FONT="Brick Hack Big"

install_content() {
    [ -d "$APP_DIR/content" ] || return 0
    local want have rel f
    want="$(cat "$APP_DIR/content.version" 2>/dev/null)"
    have="$(cat "$DATA/.factory-content" 2>/dev/null)"
    [ "$want" != "$have" ] || return 0
    log "installing factory content $want"
    for d in "$APP_DIR"/content/Samples/*/; do
        [ -d "$d" ] || continue
        rel="Samples/$(basename "$d")"
        rm -rf "${DATA:?}/$rel"
        mkdir -p "$DATA/Samples"
        cp -R "$APP_DIR/content/$rel" "$DATA/$rel"
    done
    (cd "$APP_DIR/content" && find . -type f ! -path './Samples/*') | while IFS= read -r f; do
        case "$f" in
            ./System/Synths/*.psyn|./System/Fonts/*|./System/Text/*|./System/version.txt|./System/info.txt) ;;
            *) [ ! -e "$DATA/$f" ] || continue ;;
        esac
        mkdir -p "$DATA/$(dirname "$f")"; cp "$APP_DIR/content/$f" "$DATA/$f"
    done
    cp "$APP_DIR/content.version" "$DATA/.factory-content"
}

# Firmware 1.0.0 kept synth patches in Patches/<engine>; 1.1.0 reads System/Synths/Patches/<engine>
# and does not look in the old place. Copied once, never over an existing file; the old folder stays.
copy_old_patches() {
    [ -d "$DATA/Patches" ] && [ ! -e "$DATA/.patches-copied" ] || return 0
    local f n=0
    while IFS= read -r f; do
        [ -e "$DATA/System/Synths/Patches/$f" ] && continue
        mkdir -p "$DATA/System/Synths/Patches/$(dirname "$f")"
        cp "$DATA/Patches/$f" "$DATA/System/Synths/Patches/$f" && n=$((n + 1))
    done < <(cd "$DATA/Patches" && find . -type f -name '*.patch')
    log "copied $n patches from Patches to System/Synths/Patches"
    : > "$DATA/.patches-copied"
}

cleanup() {
    rm -f "$PAUSE"
    [ -z "$child" ] || kill -TERM "$child" 2>/dev/null
}

forward() { [ -z "$child" ] || kill -TERM "$child" 2>/dev/null; }

main() {
    APP_DIR="$(cd "$(dirname "$0")" && pwd)/$APP"
    if [ -d /userdata/saves ] && [ -w /userdata/saves ]; then
        DATA=/userdata/saves/$APP
    else
        DATA="$APP_DIR/data"
    fi
    mkdir -p "$DATA/Logs" || exit 1

    # Logs are numbered by a run counter: the clock is not reliable without a network.
    local run=0
    [ -f "$DATA/Logs/run-counter" ] && read -r run < "$DATA/Logs/run-counter"
    case "$run" in ''|*[!0-9]*) run=0 ;; esac
    run=$((10#$run + 1))
    echo "$run" > "$DATA/Logs/run-counter"
    local logfile
    printf -v logfile '%s/Logs/run-%06d.log' "$DATA" "$run"
    exec >>"$logfile" 2>&1
    local old
    for old in "$DATA"/Logs/run-??????.log; do
        [ -e "$old" ] || continue
        local n="${old##*/run-}"; n="${n%.log}"
        [ $((10#$n)) -le $((run - KEEP_LOGS)) ] && rm -f "$old"
    done

    # Where KNULLI's PipeWire keeps its socket; wpctl and the app's audio player both need it.
    export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/var/run}"
    log "run $run, app folder $APP_DIR, data folder $DATA"
    device_state
    [ -x "$APP_DIR/tracker-sdl" ] || { log "PROBLEM: $APP_DIR/tracker-sdl is missing or not executable"; exit 1; }
    install_content
    copy_old_patches
    # Once per data folder: start with the bold font made for the Brick's small screen. The app
    # takes it only while "Display font" is still Original, so a choice made in Config is kept.
    if [ ! -e "$DATA/.default-font-set" ] && [ -f "$DATA/System/Fonts/$DEFAULT_FONT.ptfont" ]; then
        export POLYBRIK_DEFAULT_FONT="$DEFAULT_FONT"
        : > "$DATA/.default-font-set"
        log "default font: $DEFAULT_FONT"
    fi

    # KNULLI dims the screen and mutes audio after 5 idle minutes unless a *.pause file exists.
    PAUSE=/var/run/battery-saver/$APP.pause
    trap cleanup EXIT
    trap forward TERM INT HUP
    mkdir -p /var/run/battery-saver 2>/dev/null && : > "$PAUSE"

    # The app is a static 32-bit program and cannot load PipeWire's ALSA plugin, so it streams to
    # PipeWire's own player.
    # pw-cat reads one PipeWire period at a time, so the app's pipe holds that period plus two
    # firmware blocks of reserve. A smaller period is less delay and more risk of clicks.
    local period="${POLYBRIK_AUDIO_PERIOD:-512}"
    case "$period" in 256|512|1024) ;; *) log "POLYBRIK_AUDIO_PERIOD=$period is not 256, 512 or 1024: using 512"; period=512 ;; esac
    [ -e "$DATA/audio-period-256" ] && period=256
    [ -e "$DATA/audio-period-1024" ] && period=1024
    local audio="${POLYBRIK_AUDIO_CMD:-exec pw-cat -p --raw --rate 44100 --format s16 --channels 2 --latency $period -}"
    local args=(--sd "$DATA" --fullscreen --device brick-knulli --audio-cmd "$audio" --audio-pipe-frames $((period + 256)))
    [ -e "$DATA/generic-r4" ] && args+=(--generic-r4)
    [ -e "$DATA/no-scale" ] && args+=(--no-scale)
    [ -e "$DATA/nearest-scale" ] && args+=(--nearest)   # the stretch without smoothing, as before
    [ -e "$DATA/log-input" ] && args+=(--log-input)   # every raw button event goes to the log
    # A launch from the Ports list carries no environment of ours, so a test can leave its arguments
    # in the first line of the file extra-args instead.
    if [ -z "${POLYBRIK_ARGS:-}" ] && [ -f "$DATA/extra-args" ]; then
        POLYBRIK_ARGS="$(head -n 1 "$DATA/extra-args")"
        log "extra-args: $POLYBRIK_ARGS"
    fi

    local rc
    while :; do
        # shellcheck disable=SC2086
        "$APP_DIR/tracker-sdl" "${args[@]}" $POLYBRIK_ARGS &
        child=$!
        # wait returns early when a forwarded signal arrives; wait again for the real exit status.
        wait "$child"; rc=$?
        while kill -0 "$child" 2>/dev/null; do wait "$child"; rc=$?; done
        child=""
        log "exit code $rc"
        [ "$rc" = 42 ] || break   # 42: the firmware asked to restart itself
    done
    exit "$rc"
}

main "$@"
