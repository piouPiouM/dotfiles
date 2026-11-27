#!/bin/sh
# Rate the current YouTube Music song, then confirm the new rating with a Noctalia OSD.
# Usage: ytm-rate.sh like|dislike
# Needs the YouTube Music "API Server" plugin on port 26538, with no authorization.
set -u

api=http://127.0.0.1:26538/api/v1
action=$1
icon=thumb-up
[ "$action" = dislike ] && icon=thumb-down

state() { curl -sf "$api/like-state" | sed -n 's/.*"state":"\([A-Z]*\)".*/\1/p'; }

before=$(state)
if ! curl -sf -o /dev/null -X POST "$api/$action"; then
  noctalia msg osd-show music-off "YouTube Music unreachable"
  exit 1
fi

# Like and dislike are toggles, and the app applies them asynchronously:
# wait up to 1 s for the rating to change before reading it back.
after=$before
for _ in 1 2 3 4 5 6 7 8 9 10; do
  sleep 0.1
  after=$(state)
  [ "$after" != "$before" ] && break
done

case $after in
  LIKE) noctalia msg osd-show thumb-up-filled "Liked" ;;
  DISLIKE) noctalia msg osd-show thumb-down-filled "Disliked" ;;
  *) noctalia msg osd-show "$icon-off" "Rating removed" ;;
esac
