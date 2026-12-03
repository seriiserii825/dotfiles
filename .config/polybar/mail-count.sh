#!/bin/bash
# Polybar mail widget backed by mailnag (D-Bus).
#   - mailnag works, no unread mail  -> prints nothing (module hidden)
#   - mailnag works, N unread        -> " N" on dark red
#   - mailnag not running            -> "mailnag off" on bright red (left click starts it)
#
#   mail-count.sh          # print widget text
#   mail-count.sh check    # restart mailnag (full re-sync of all accounts), show result in a notification
#   mail-count.sh click    # start mailnag if it is down, otherwise focus/open aerc
#   mail-count.sh list     # notification: unread mails grouped by account

SERVICE=(mailnag.MailnagService /mailnag/MailnagService mailnag.MailnagService)

mailnag_running() { pgrep -x mailnag >/dev/null; }

case "${1:-}" in
  check)
    # CheckForMails only polls non-IDLE accounts, and IDLE accounts don't notice mail being
    # marked read in another client (aerc) until imap_idle_timeout — so the count can be stale.
    # Restart mailnag instead: on startup it does a full check of *all* accounts.
    nid=$(notify-send -p -t 0 -a mailnag "Mail" "Checking mail…")
    pkill -x mailnag
    for _ in $(seq 20); do pgrep -x mailnag >/dev/null || break; sleep 0.25; done
    i3-msg -q 'exec --no-startup-id mailnag'
    for _ in $(seq 40); do
      busctl --user call "${SERVICE[@]}" GetMailCount >/dev/null 2>&1 && break
      sleep 0.5
    done
    # D-Bus comes up before the startup check finishes; CheckForMails takes the same lock,
    # so this call returns only after the startup check of all accounts is done.
    sleep 1
    if busctl --user --timeout=120 call "${SERVICE[@]}" CheckForMails >/dev/null 2>&1; then
      count=$(busctl --user call "${SERVICE[@]}" GetMailCount 2>/dev/null | awk '{print $2}')
      if [ "${count:-0}" -gt 0 ]; then msg="Unread: $count"; else msg="No unread mail"; fi
      notify-send -r "$nid" -t 3000 -a mailnag "Mail" "$msg"
    else
      notify-send -r "$nid" -t 5000 -u critical -a mailnag "Mail" "mailnag is not responding"
    fi
    exit 0
    ;;
  list)
    # Which unread mails mailnag sees, grouped by account (for the "4 — but where?" case).
    json=$(busctl --user --json=short call "${SERVICE[@]}" GetMails 2>/dev/null) || {
      notify-send -t 5000 -u critical -a mailnag "Mail" "mailnag is not responding"
      exit 0
    }
    body=$(jq -r '
      .data[0]
      | map({acc: .account_name.data,
             from: (if (.sender_name.data // "") != "" then .sender_name.data else .sender_addr.data end),
             subj: .subject.data,
             t: (.datetime.data | localtime | strftime("%d.%m %H:%M"))})
      | group_by(.acc)
      | map("<b>\(.[0].acc) (\(length))</b>\n" + (map("  \(.t)  \(.from): \(.subj)") | join("\n")))
      | join("\n\n")' <<<"$json" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/&lt;\(\/\?b\)&gt;/<\1>/g')
    notify-send -t 15000 -a mailnag "Unread mail" "${body:-No unread mail}"
    exit 0
    ;;
  click)
    if busctl --user call "${SERVICE[@]}" GetMailCount >/dev/null 2>&1; then
      # Focus the aerc window if there is one, otherwise open a new one.
      # (Check the window, not the process: a stray aerc without a window would block opening.)
      i3-msg -q '[title="^aerc$"] focus' 2>/dev/null ||
        i3-msg -q 'exec --no-startup-id alacritty -T aerc -e aerc'
    else
      pkill -x mailnag
      i3-msg -q 'exec --no-startup-id mailnag'
    fi
    exit 0
    ;;
esac

if out=$(busctl --user call "${SERVICE[@]}" GetMailCount 2>/dev/null); then
  count=$(awk '{print $2}' <<<"$out")
  if [ -n "$count" ] && [ "$count" -gt 0 ]; then
    printf '%%{B#A54242}%%{F#fff}%%{u#FC1D1D}%%{+u}   %s  %%{-u}%%{F-}%%{B-}\n' "$count"
  else
    echo ""
  fi
elif mailnag_running; then
  # Process exists but D-Bus service not registered yet (e.g. just starting) — don't flash red.
  echo ""
else
  printf '%%{B#FC1D1D}%%{F#fff}%%{u#FFFFFF}%%{+u}   mailnag off — click to start  %%{-u}%%{F-}%%{B-}\n'
fi
