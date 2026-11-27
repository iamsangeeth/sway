#!/usr/bin/env sh
# Cycle the default output through Pebble V3, USB docking stereo and any Bluetooth sink.
# Uses wpctl (WirePlumber); WirePlumber moves existing streams to the new default.

set -eu

command -v wpctl >/dev/null 2>&1 || { echo 'audio-output-switch: wpctl is required' >&2; exit 1; }

# Candidate sinks: "id<TAB>description", in wpctl order. Skips HDMI/DP and "Built-in".
sinks=$(wpctl status | awk '
    /^Audio/ { a = 1; next }
    /^Video/ { a = 0 }
    a && /Sinks:/ { s = 1; next }
    a && /Sources:|Filters:|Streams:/ { s = 0 }
    s && match($0, /[0-9]+\. /) {
        line = substr($0, RSTART)
        id = line; sub(/\..*/, "", id)
        desc = line; sub(/^[0-9]+\. /, "", desc); sub(/ *\[vol.*/, "", desc)
        print id "\t" desc
    }' | grep -E 'Pebble|USB3\.0 5K|WH-1000|bluez' || true)

[ -n "$sinks" ] || { echo 'audio-output-switch: no candidate sinks' >&2; exit 1; }

current=$(wpctl status | awk '/Sinks:/ { s = 1; next } /Sources:/ { s = 0 } s && /\*/ { if (match($0, /[0-9]+\./)) { print substr($0, RSTART, RLENGTH - 1); exit } }')

# Pick the entry after the current one (wrap to first).
target=$(printf '%s\n' "$sinks" | awk -F'\t' -v cur="$current" '
    { id[NR] = $1; d[NR] = $2; if ($1 == cur) c = NR }
    END { n = (c % NR) + 1; print id[n] "\t" d[n] }')

target_id=${target%%	*}
label=${target#*	}

if [ "${1-}" = '--check' ]; then
    printf 'current=%s\ntarget=%s (%s)\n' "$current" "$target_id" "$label"
    exit 0
fi

wpctl set-default "$target_id"

if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 1800 'Audio output' "$label" 2>/dev/null || true
fi
printf '%s\n' "$label"
