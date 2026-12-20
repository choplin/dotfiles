#!/usr/bin/env bash
# Control the volume of whichever music app is in use: YouTube Music or
# Amazon Music, both installed as Chrome apps.
#
# Usage: control.sh up|down|mute
#
# Target choice: the only running app; if both run, the one that is playing
# according to media-control; otherwise YouTube Music.
#
# Amazon Music needs the Volume Keys for Amazon Music extension
# (github.com/choplin/volume-keys-for-amazon-music) with its default shortcuts.

set -euo pipefail

# Stream Deck runs scripts with a minimal PATH.
export PATH="$HOME/.nix-profile/bin:/opt/homebrew/bin:$PATH"

readonly YTM_APP="YouTube Music"
readonly YTM_BUNDLE_ID="com.google.Chrome.app.cinhimbnkkaeohfgghhklpknlkffjgod"
readonly AMZ_APP="Amazon Prime Music"
readonly AMZ_BUNDLE_ID="com.google.Chrome.app.dojpeppajphepagdhclblkkjnoaeamee"

action="${1:?usage: control.sh up|down|mute}"

is_running() {
  pgrep -qf "Chrome Apps.localized/$1.app/"
}

# Print the bundle id of the app that is playing, if media-control reports one.
playing_bundle_id() {
  media-control get 2>/dev/null |
    jq -r 'select(.playing == true) | .bundleIdentifier // .parentApplicationBundleIdentifier // empty' 2>/dev/null ||
    true
}

choose_app() {
  local ytm=false amz=false
  is_running "$YTM_APP" && ytm=true
  is_running "$AMZ_APP" && amz=true

  if [[ $ytm == true && $amz == false ]]; then echo "$YTM_APP"; return; fi
  if [[ $amz == true && $ytm == false ]]; then echo "$AMZ_APP"; return; fi
  if [[ $ytm == false && $amz == false ]]; then return 1; fi

  case "$(playing_bundle_id)" in
    "$AMZ_BUNDLE_ID") echo "$AMZ_APP" ;;
    *) echo "$YTM_APP" ;;
  esac
}

keys_for() {
  local app=$1
  case "$app:$action" in
    "$YTM_APP:up") echo "<c:=>" ;;
    "$YTM_APP:down") echo "<c:->" ;;
    "$YTM_APP:mute") echo "<c:m>" ;;
    "$AMZ_APP:up") echo "<c:up:option,shift>" ;;
    "$AMZ_APP:down") echo "<c:down:option,shift>" ;;
    "$AMZ_APP:mute") echo "<c:m:option,shift>" ;;
    *)
      echo "unknown action: $action" >&2
      return 1
      ;;
  esac
}

if ! app="$(choose_app)"; then
  echo "neither $YTM_APP nor $AMZ_APP is running" >&2
  exit 1
fi
keys="$(keys_for "$app")"
echo "sending $keys to $app" >&2
sendkeys send -a "$app" --targeted --no-activate --initial-delay 0 -c "$keys"
