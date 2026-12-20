#!/bin/bash
# Only use the disposable audio session on a fresh CI runner.
set -uo pipefail
cd "$(dirname "$0")/audio-routing" || exit 1
source ./session.sh "${1:?expected pw or pa}" || exit 1
set -e

app=com.fxsound.linux
flatpak run "$app" > /tmp/flatpak-app.log 2>&1 &
launcher=$!
trap 'cat /tmp/flatpak-app.log; flatpak kill "$app" 2>/dev/null || true' EXIT

for _ in {1..150}; do
    kill -0 "$launcher"
    if [ "$(pactl get-default-sink)" = fxsound_sink ]; then break; fi
    sleep 0.2
done
pactl list short sinks
test "$(pactl get-default-sink)" = fxsound_sink
# Allow the initial null-sink buffer to drain before recording.
sleep 5
./probe.sh hw_speakers --json | tee /tmp/flatpak-probe.json
python3 -c 'import json; assert json.load(open("/tmp/flatpak-probe.json"))["n_arrivals"] == 1'

# Signal the application itself so its normal shutdown handler runs.
pid=$(flatpak ps --columns=application,child-pid | awk -v app="$app" '$1 == app {print $2}')
kill -TERM "${pid:?missing Flatpak child PID}"
wait "$launcher"
test "$(pactl get-default-sink)" = hw_speakers
if pactl list short sinks | awk '{print $2}' | grep -qx fxsound_sink; then
    echo "FXSound left its virtual sink behind" >&2
    exit 1
fi
