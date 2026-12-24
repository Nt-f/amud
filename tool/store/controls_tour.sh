#!/bin/bash
# controls_tour.sh DEVICE OUTDIR [NAMES...]: opens Amud's screens on a booted
# simulator, taps through their menus, sheets and dialogs (tour/*.yaml, run by
# Maestro) and saves screenshots, to see the iOS controls as they really are:
# no test on another system draws UIKit's. Needs a build made with
#   flutter build ios --simulator --debug --dart-define=AMUD_STORE_SCENES=true
# installed on DEVICE, and maestro on the PATH. A label that isn't found is
# passed over, so look at every picture.
dev=$1; mkdir -p "$2"; out=$(cd "$2" && pwd); shift 2
here="$(cd "$(dirname "$0")" && pwd)"
prefs="$(xcrun simctl get_app_container "$dev" page.amud group.page.amud)/Library/Preferences/group.page.amud"
cd "$out" || exit 1
failed=0
for f in "$here"/tour/*.yaml; do
  name=$(basename "$f" .yaml)
  if [ $# -gt 0 ] && [[ ! " $* " == *" $name "* ]]; then continue; fi
  xcrun simctl terminate "$dev" page.amud 2>/dev/null
  sleep 1
  xcrun simctl spawn "$dev" defaults write "$prefs" amudPendingRoute -string "$(sed -n '1s/^# url: //p' "$f")"
  xcrun simctl launch "$dev" page.amud >/dev/null
  # A debug build starts slowly.
  sleep 35
  maestro --device "$dev" test "$f" || { echo "::warning::$name stopped early"; failed=$((failed + 1)); }
done
ls "$out"
echo "$failed flow(s) stopped early"
