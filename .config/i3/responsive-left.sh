#!/usr/bin/env bash
# Float the focused window so its client area is exactly <width> px wide, full height,
# docked to the left edge of the monitor it's on (focused workspace's rect = output minus the bar).
# Usage: responsive-left.sh [width]   (default 375)
width=${1:-375}

read -r x y h < <(i3-msg -t get_workspaces |
    jq -r '.[] | select(.focused) | .rect | "\(.x) \(.y) \(.height)"')

i3-msg -q "floating enable, resize set width ${width} px height ${h} px"

# i3 sizes the frame (with borders); add the border width so the window itself is exactly $width
extra=$(i3-msg -t get_tree | jq '.. | objects | select(.focused == true) | .rect.width - .window_rect.width')

i3-msg -q "resize set width $((width + ${extra:-0})) px height ${h} px, move absolute position ${x} px ${y} px"
