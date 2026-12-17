#!/bin/bash
# Polybar: pulseaudio-control output + battery of the default sink if it is a Bluetooth device.
# Re-prints on every volume event and every 30s (battery changes slowly).

battery_suffix() {
    local sink mac bat
    sink=$(pactl get-default-sink 2>/dev/null)
    [[ $sink =~ ^bluez_output\.([0-9A-F_]{17}) ]] || return
    mac=${BASH_REMATCH[1]//_/:}
    bat=$(bluetoothctl info "$mac" 2>/dev/null | awk -F'[()]' '/Battery Percentage/ {print $2; exit}')
    [ -z "$bat" ] && return
    if [ "$bat" -le 20 ]; then
        printf '   %%{F#FF6B6B}%s%%%%{F-}' "$bat"
    else
        printf '   %s%%' "$bat"
    fi
}

coproc PC { pulseaudio-control --icons-volume " , " --icon-muted " " --node-nicknames-from "device.description" --node-nickname "alsa_output.pci-0000_00_1b.0.analog-stereo:  Speakers" --node-nickname "alsa_output.usb-Kingston_HyperX_Virtual_Surround_Sound_00000000-00.analog-stereo:  Headphones" listen; }

last=""
while true; do
    if read -r -t 30 line <&"${PC[0]}"; then
        last=$line
    elif [ $? -le 128 ]; then
        exit 0   # pulseaudio-control exited (EOF) — polybar restarts tail scripts
    fi
    echo "$last$(battery_suffix)"
done
