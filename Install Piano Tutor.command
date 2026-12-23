#!/bin/bash
# Double-click this on the Mac to put the newest Piano Tutor on the iPad, the first time and every week after.
# It downloads the newest version of the app and hands over to tools/install/install.sh in that download, so this
# file itself rarely changes. Everything it keeps is in ~/Library/PianoTutorInstaller on this Mac.
#
# macOS runs this with bash 3.2 and BSD tools. Tests: tools/install/test_install.py

# The tests put their stand-ins in place of Homebrew's folders, so that a tool they leave out is really missing.
if [ -n "${PIANO_TEST_BIN:-}" ]; then
  PATH="$PIANO_TEST_BIN:/usr/bin:/bin:/usr/sbin:/sbin"
else
  PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"
fi
export PATH

URL="https://github.com/nvbfymxxzb-lgtm/Piano-App/archive/refs/heads/main.tar.gz"
STATE="${HOME:?}/Library/PianoTutorInstaller"
LOCK="$STATE/running"
have_lock=no

finish() {
  [ "$have_lock" = yes ] && rm -rf "${LOCK:?}"
}
trap finish EXIT
trap 'exit 130' INT TERM HUP

stop() {
  echo
  echo "---------------- Not finished ----------------"
  printf '%s\n' "$@"
  echo
  echo "The app on your iPad was not touched."
  echo "----------------------------------------------"
  printf 'Press Return to end. '
  read -r _
  exit 1
}

echo
echo "Piano Tutor: install or weekly refresh"
echo "======================================"
echo

if [ "$(uname -s)" != Darwin ] && [ -z "${PIANO_TEST_BIN:-}" ]; then
  stop "This file is for the Mac."
fi

mkdir -p "$STATE" || stop "Could not make the folder $STATE. Is the Mac's disk full?"
chmod 700 "$STATE"  # the settings in it are the owner's own

# One run at a time. A run that was cut off leaves its lock behind; it counts only while that program still runs.
if ! mkdir "$LOCK" 2>/dev/null; then
  other=$(cat "$LOCK/pid" 2>/dev/null)
  if [ -n "$other" ] && ps -p "$other" -o command= 2>/dev/null | grep -q "Piano"; then
    stop "The installer is already running in another window. Carry on in that one."
  fi
  rm -rf "${LOCK:?}"
  mkdir "$LOCK" || stop "Could not write to $STATE. Is the Mac's disk full?"
fi
have_lock=yes
echo $$ > "$LOCK/pid"

echo "Getting the newest version of the app..."
rm -rf "${STATE:?}/download"
mkdir "$STATE/download" || stop "Could not write to $STATE. Is the Mac's disk full?"
curl -fL --progress-bar --connect-timeout 20 --retry 2 --speed-limit 500 --speed-time 60 \
  -o "$STATE/download/app.tar.gz" "$URL"
result=$?
case $result in
  0) ;;
  22) stop "GitHub, where the app is kept, answered with an error." "Wait a few minutes, then double-click this file again." ;;
  23) stop "The download could not be saved. The Mac's disk may be full." "Free some space, then double-click this file again." ;;
  *) stop "The download did not work. The Mac may have no internet." \
       "1. Check that a web page opens in Safari." "2. Double-click this file again." "(curl error $result)" ;;
esac

mkdir "$STATE/download/source"
if ! tar -xzf "$STATE/download/app.tar.gz" -C "$STATE/download/source" --strip-components 1 ||
   [ ! -f "$STATE/download/source/project.yml" ] || [ ! -f "$STATE/download/source/tools/install/install.sh" ]; then
  stop "The download was not complete, or this internet connection needs you to sign in first (hotel, cafe)." \
    "1. Check that a web page opens in Safari." "2. Double-click this file again."
fi

# Only a complete download replaces the last one.
rm -rf "${STATE:?}/source"
mv "$STATE/download/source" "$STATE/source" || stop "Could not write to $STATE. Is the Mac's disk full?"

# The lock goes with this program into the next script, which removes it at its end.
exec /bin/bash "$STATE/source/tools/install/install.sh"
