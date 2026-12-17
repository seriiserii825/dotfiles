#!/bin/bash
# Polybar: connected Bluetooth devices with battery level.
# Prints an empty line when no device is connected — polybar then hides the module.

out=""
# The device playing audio already shows its battery in the volume module (volume-battery.sh).
sink_mac=""
[[ $(pactl get-default-sink 2>/dev/null) =~ ^bluez_output\.([0-9A-F_]{17}) ]] && sink_mac=${BASH_REMATCH[1]//_/:}
while read -r _ mac _; do
    [ -z "$mac" ] && continue
    [ "$mac" = "$sink_mac" ] && continue
    info=$(bluetoothctl info "$mac")
    name=$(awk -F': ' '/^\s*Alias:/ {print $2; exit}' <<<"$info")
    battery=$(awk -F'[()]' '/Battery Percentage/ {print $2; exit}' <<<"$info")

    entry="$name"
    if [ -n "$battery" ]; then
        if [ "$battery" -le 20 ]; then
            entry="$entry %{F#FF6B6B}${battery}%%{F-}"
        else
            entry="$entry ${battery}%"
        fi
    fi
    out="${out:+$out, }$entry"
done < <(bluetoothctl devices Connected 2>/dev/null)

# Always print a line: with no output at all polybar keeps the previous text,
# an empty line is what actually hides the module.
if [ -n "$out" ]; then echo " $out"; else echo; fi
exit 0
