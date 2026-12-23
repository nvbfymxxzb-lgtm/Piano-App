#!/bin/bash
# Builds Piano Tutor from the download this file is in, and puts it on the connected iPad.
# Started by "Install Piano Tutor.command", which downloads the newest version first; not meant to be run by hand.
#
# Kept on this Mac only, in ~/Library/PianoTutorInstaller: settings (the app's ID, the Apple team, the iPad),
# the download and the log. Nothing here uninstalls an app, or sends anything except to Apple through Xcode.
#
# bash 3.2 (macOS) rules: no mapfile, no associative arrays, "${name}" with braces beside other text, plain ASCII.

STATE="${HOME:?}/Library/PianoTutorInstaller"
SOURCE="$STATE/source"
BUILD="$STATE/build"
WORK="$STATE/work"
LOG="$STATE/last-install.log"
SETTINGS="$STATE/settings"
ANSWERS="$STATE/settings.unfinished"
ASIDE="$STATE/profiles-aside"
APPS="${PIANO_TEST_APPLICATIONS:-/Applications}"
LAUNCHER="Install Piano Tutor.command"

bundle=""; team=""; ipad=""
ipad_name="iPad"; team_name=""
dots=""; ended=no; touched=no
app=""; days=unknown; until_day=""

# ---- Talking to the owner

say() { printf '%s\n' "$@"; }

tidy() {
  [ -n "$dots" ] && kill "$dots" 2>/dev/null
  dots=""
  [ -d "$ASIDE" ] && info put_back "$ASIDE"
  rm -rf "${STATE:?}/running"
}

on_exit() {
  tidy
  if [ "$ended" = no ]; then
    say "" "The installer was stopped before it finished."
    reassure
    say "Double-click the file again to start over."
  fi
}
trap on_exit EXIT
trap 'exit 130' INT TERM HUP

reassure() {
  if [ "$touched" = no ]; then
    say "The app on your iPad was not touched."
  else
    say "Your practice progress stays on the iPad. Never delete the app there: that is what would erase it."
  fi
}

# stop LINE...: say what to do next, and keep the window open to be read.
stop() {
  say "" "---------------- Not finished ----------------" "$@" ""
  reassure
  say "----------------------------------------------"
  printf 'Press Return to end. '
  read -r _
  ended=yes
  exit 1
}

# For problems this script does not know: a copy of the log without the owner's details.
stop_with_report() {
  if info report "$LOG" "$STATE/problem-report.txt" "$bundle" "$team" "$ipad" "$ipad_name" "$team_name"; then
    open -R "$STATE/problem-report.txt" 2>/dev/null
    stop "$@" "" "If it happens again, ask Claude and attach the file problem-report.txt (a Finder window shows it)." \
      "Your name, Apple ID, team and iPad numbers are taken out of it. Have a quick look before you share it."
  fi
  stop "$@"
}

# answer: read one line into $reply; q, or no keyboard at all, ends the run.
answer() {
  read -r reply || stop "The window could not read the keyboard. Double-click the file again."
  case "$reply" in q|Q) stop "Stopped, as you asked. Double-click the file again whenever you like." ;; esac
}

# check_again LINE...: something for the owner to do, then Return. Typing q stops.
check_again() {
  say "" "$@" ""
  printf 'Press Return when that is done (or type q and Return to stop). '
  answer
  say ""
}

yes_no() {
  while true; do
    printf '%s Type y or n, then Return: ' "$1"
    answer
    case "$reply" in y|Y|yes|Yes|YES) return 0 ;; n|N|no|No|NO) return 1 ;; esac
  done
}

# choose COUNT: a number from 1 to COUNT into $reply.
choose() {
  while true; do
    printf 'Type a number from 1 to %s, then Return: ' "$1"
    answer
    case "$reply" in ''|*[!0-9]*|????*) continue ;; esac
    [ "$reply" -ge 1 ] && [ "$reply" -le "$1" ] && return
  done
}

info() { python3 -B "$SOURCE/tools/install/apple_info.py" "$@" 2>> "$LOG"; }

# line N FILE: one line of a list. part N LINE: one tab-separated field of it.
line() { sed -n "${1}p" "$2"; }
part() { printf '%s\n' "$2" | cut -f "$1"; }
count() { awk 'END { print NR }' "$1"; }

start_dots() {
  ( while sleep 5 > /dev/null 2>&1; do printf '.'; done ) &
  dots=$!
}
stop_dots() {
  kill "$dots" 2>/dev/null
  wait "$dots" 2>/dev/null
  dots=""
  say ""
}

valid_id() {
  printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$' && [ "$1" != "com.yourname.pianotutor" ]
}
valid_team() { printf '%s\n' "$1" | grep -Eq '^[A-Z0-9]{10}$'; }

# ---- Settings: read as text, never run

read_settings() {
  bundle=$(sed -n 's/^bundle=//p' "$1" | head -1)
  team=$(sed -n 's/^team=//p' "$1" | head -1)
  ipad=$(sed -n 's/^ipad=//p' "$1" | head -1)
  valid_id "$bundle" && valid_team "$team" && [ -n "$ipad" ] && return 0
  bundle=""; team=""; ipad=""
  return 1
}

write_settings() {
  printf 'bundle=%s\nteam=%s\nipad=%s\n' "$bundle" "$team" "$ipad" > "$1.new" && mv "$1.new" "$1"
}

# ---- The Mac

find_xcode() {
  local now xcode
  now=$(xcode-select -p 2>/dev/null)
  case "$now" in
    */Contents/Developer) [ -d "$now" ] && return 0 ;;
  esac
  # Xcode is there but the Mac is set to the small command line tools: use Xcode for this run only.
  for xcode in "$APPS/Xcode.app" "$APPS"/Xcode*.app; do
    if [ -d "$xcode/Contents/Developer" ]; then
      export DEVELOPER_DIR="$xcode/Contents/Developer"
      return 0
    fi
  done
  return 1
}

check_xcode() {
  local version
  find_xcode || stop "Xcode is not on this Mac (or not in the Applications folder)." \
    "1. Open the App Store, search for Xcode, and install it. It is large and can take an hour or more." \
    "2. Open Xcode once, agree to its terms, and let it finish installing." \
    "3. Double-click this file again."
  if ! xcodebuild -checkFirstLaunchStatus >> "$LOG" 2>&1 || ! xcodebuild -version >> "$LOG" 2>&1; then
    open -a Xcode 2>/dev/null
    check_again "Xcode has not been set up since it was installed or updated." \
      "1. Open Xcode (it may be opening now)." \
      "2. Agree to its terms, and type your Mac password if it asks." \
      "3. If it offers platforms to download, tick iOS. Wait until its welcome window shows."
  fi
  version=$(xcodebuild -version 2>> "$LOG") ||
    stop "Xcode is still not ready." "Open Xcode, finish whatever it asks for, then double-click this file again."
  version=$(printf '%s\n' "$version" | sed -n 's/^Xcode \([0-9][0-9]*\).*/\1/p' | head -1)
  if [ -n "$version" ] && [ "$version" -lt 16 ]; then
    stop "This Xcode is too old: version 16 or newer is needed." \
      "1. Open the App Store, click Updates, and update Xcode." "2. Open Xcode once, then double-click this file again."
  fi
  python3 -c 'import plistlib' >> "$LOG" 2>&1 || stop "Xcode's own tools did not start." \
    "Open Xcode, finish whatever it asks for, then double-click this file again."
}

check_xcodegen() {
  command -v xcodegen > /dev/null 2>&1 && return
  if ! command -v brew > /dev/null 2>&1; then
    stop "A small free helper, XcodeGen, is missing, and so is Homebrew, which installs it." \
      "1. In Safari, open https://brew.sh" \
      "2. Copy the line under \"Install Homebrew\"." \
      "3. Open the Terminal app, paste the line and press Return. It asks for your Mac password;" \
      "   nothing shows while you type it. Wait until it says the installation was successful." \
      "4. Double-click this file again. It installs XcodeGen itself."
  fi
  say "Installing XcodeGen, a small helper (only this once)..."
  brew install xcodegen < /dev/null 2>&1 | tee -a "$LOG"
  command -v xcodegen > /dev/null 2>&1 ||
    stop_with_report "XcodeGen could not be installed." "1. Check that the Mac has internet." "2. Double-click this file again."
}

# ---- The iPad

list_ipads() {
  rm -f "${WORK:?}/devices.json"
  xcrun devicectl list devices --timeout 10 --json-output "$WORK/devices.json" >> "$LOG" 2>&1
  info devices "$WORK/devices.json" > "$WORK/ipads" ||
    stop_with_report "Xcode could not look for the iPad." \
      "1. Unplug the iPad and plug it in again." "2. Restart the Mac." "3. Double-click this file again."
}

# Sets ipad and ipad_name to an iPad that is connected now.
find_ipad() {
  local n one known
  while true; do
    list_ipads
    awk -F '\t' '$5 == "yes"' "$WORK/ipads" > "$WORK/here"
    one=$(awk -F '\t' -v want="$ipad" '$1 == want' "$WORK/here")
    if [ -n "$one" ]; then
      ipad_name=$(part 2 "$one")
      return
    fi
    n=$(count "$WORK/here")
    [ "$n" -gt 0 ] && break
    known=$(cut -f 2 "$WORK/ipads" | head -1)
    [ -n "$known" ] && known=" (this Mac knows \"$known\", but it is not connected)"
    check_again "No iPad found$known." \
      "1. Connect the iPad to the Mac with its cable." \
      "2. Unlock the iPad and leave it on its Home Screen." \
      "3. If the iPad asks \"Trust This Computer?\", tap Trust and type the iPad's passcode." \
      "4. If the Mac asks whether to allow the accessory to connect, click Allow."
  done
  if [ -n "$ipad" ]; then
    say "The iPad used last time is not connected, but another one is."
  fi
  if [ "$n" -eq 1 ]; then
    one=$(line 1 "$WORK/here")
    if [ -n "$ipad" ] && ! yes_no "Put Piano Tutor on \"$(part 2 "$one")\" instead?"; then
      stop "Connect the iPad you want to use, then double-click this file again."
    fi
  else
    say "More than one iPad is connected. Which one gets Piano Tutor?"
    awk -F '\t' '{ print "  " NR ". " $2 }' "$WORK/here"
    choose "$n"
    one=$(line "$reply" "$WORK/here")
  fi
  ipad=$(part 1 "$one")
  ipad_name=$(part 2 "$one")
}

is_locked() {
  rm -f "${WORK:?}/lock.json"
  xcrun devicectl device info lockState --device "$ipad" --json-output "$WORK/lock.json" >> "$LOG" 2>&1
  [ "$(info locked "$WORK/lock.json")" = yes ]
}

# A wrong report from Apple's tools must not shut the owner out: after three tries, go on and let Xcode decide.
ready_ipad() {
  local tries=0 one
  while true; do
    find_ipad
    one=$(awk -F '\t' -v want="$ipad" '$1 == want' "$WORK/here")
    tries=$((tries + 1))
    [ "$tries" -gt 3 ] && return
    if [ "$(part 3 "$one")" = no ]; then
      say "Asking the iPad to trust this Mac. Look at the iPad now..."
      xcrun devicectl manage pair --device "$ipad" >> "$LOG" 2>&1
      check_again "The iPad does not trust this Mac yet." \
        "1. Unlock the iPad." \
        "2. When it asks \"Trust This Computer?\", tap Trust and type the iPad's passcode." \
        "3. If it does not ask, unplug the cable and plug it in again."
    elif [ "$(part 4 "$one")" = off ]; then
      check_again "Developer Mode is off on the iPad. It has to be on for apps that come from your own Mac." \
        "1. On the iPad: Settings, then Privacy & Security, then Developer Mode (near the bottom). Turn it on." \
        "2. Tap Restart." \
        "3. After the restart, unlock the iPad, tap Enable, and type the passcode."
    elif is_locked; then
      check_again "The iPad is locked." "Unlock it and leave it on its Home Screen."
    else
      return
    fi
  done
}

# ---- Which app: the ID that holds the owner's practice progress

list_apps() {
  rm -f "${WORK:?}/apps.json"
  : > "$WORK/apps"
  xcrun devicectl device info apps --device "$ipad" --json-output "$WORK/apps.json" >> "$LOG" 2>&1 &&
    info apps "$WORK/apps.json" > "$WORK/apps"
}

find_earlier() {
  say "" "Looking for your earlier copy of the app on this Mac. If the Mac asks whether Terminal may look in a" \
    "folder (Downloads, Desktop, Documents), click Allow."
  info earlier "$HOME" > "$WORK/earlier-all"
  grep -v '^!' "$WORK/earlier-all" > "$WORK/earlier"
}

second_app_warning() {
  say "" "This matters: the iPad keeps your practice progress under the app's ID. With a different ID you would get a" \
    "second, empty Piano Tutor beside the real one."
}

choose_id() {
  local listed=no n one
  list_apps && listed=yes
  awk -F '\t' '$3 == "piano"' "$WORK/apps" > "$WORK/piano"
  n=$(count "$WORK/piano")
  if [ "$n" -eq 1 ]; then
    bundle=$(cut -f 1 "$WORK/piano")
    say "" "Piano Tutor is already on this iPad. Its ID is:" "    $bundle"
    yes_no "Update this one, so that your practice progress stays?" && return
    stop "Nothing was installed. If you expected another ID, ask Claude before going on."
  fi

  find_earlier
  # The apps on the iPad first, then what earlier downloads on this Mac used.
  awk -F '\t' '{ print $1 "\ton the iPad, called " $2 }' "$WORK/piano" > "$WORK/ids"
  if [ "$n" -eq 0 ]; then
    if [ "$listed" = yes ]; then
      say "" "The iPad does not list an app called Piano Tutor."
    else
      say "" "The iPad could not say which apps it has."
    fi
    if ! yes_no "Look at the iPad: is Piano Tutor on it now?"; then
      new_id
      return
    fi
    awk -F '\t' '{ print $1 "\ton the iPad, called " $2 }' "$WORK/apps" > "$WORK/ids"
  fi
  while IFS= read -r one; do
    cut -f 1 "$WORK/ids" | grep -Fqx "$(part 1 "$one")" ||
      printf '%s\tused on this Mac: %s\n' "$(part 1 "$one")" "$(part 3 "$one")" >> "$WORK/ids"
  done < "$WORK/earlier"

  second_app_warning
  n=$(count "$WORK/ids")
  if [ "$n" -gt 0 ]; then
    say "" "Which ID does the app with your progress have?"
    awk -F '\t' '{ print "  " NR ". " $1 "   (" $2 ")" }' "$WORK/ids"
    say "  $((n + 1)). None of these, or I am not sure"
    choose $((n + 1))
    if [ "$reply" -le "$n" ]; then
      bundle=$(part 1 "$(line "$reply" "$WORK/ids")")
      return
    fi
  fi
  say "" "The ID is in Xcode: open the Piano Tutor project you used before, click PianoTutor at the top left, then" \
    "Signing & Capabilities, and read \"Bundle Identifier\"."
  while true; do
    printf 'Type that ID, then Return (or q to stop and ask Claude): '
    answer
    valid_id "$reply" && break
    say "That does not look right. It is letters, numbers, dots and dashes, like com.something.pianotutor"
  done
  bundle=$reply
  yes_no "Use $bundle ?" || stop "Nothing was installed."
}

# Only when the owner says that the app is not on the iPad.
new_id() {
  local one
  one=$(line 1 "$WORK/earlier")
  if [ -n "$one" ]; then
    bundle=$(part 1 "$one")
    say "" "This Mac used this ID for the app before:" "    $bundle"
    yes_no "Use it again?" && return
  fi
  bundle="com.piano-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n').pianotutor"
  say "" "The app needs an ID that nobody else uses. This one will do, and you never have to remember it:" "    $bundle"
  yes_no "Install Piano Tutor as a new app with this ID?" || stop "Nothing was installed."
}

# Every later run: the app on the iPad must still be the one in the settings.
check_same_app() {
  local other
  list_apps || return
  awk -F '\t' '$3 == "piano"' "$WORK/apps" > "$WORK/piano"
  [ -s "$WORK/piano" ] || return
  cut -f 1 "$WORK/piano" | grep -Fqx "$bundle" && return
  say "" "The Piano Tutor on this iPad has another ID than last time (last time: $bundle)."
  if [ "$(count "$WORK/piano")" -gt 1 ]; then
    choose_id
    return
  fi
  other=$(cut -f 1 "$WORK/piano")
  second_app_warning
  yes_no "Update the one on the iPad ($other)?" || stop "Nothing was installed. Ask Claude before going on."
  bundle=$other
}

# ---- Which team: the Apple ID that signs the app

list_teams() {
  defaults export com.apple.dt.Xcode - > "$WORK/xcode.plist" 2>> "$LOG"
  defaults export com.apple.dt.xcodebuild - > "$WORK/xcodebuild.plist" 2>> "$LOG"
  info teams "$WORK/xcode.plist" "$WORK/xcodebuild.plist" > "$WORK/teams"
}

choose_team() {
  local before n one tries=0
  [ -f "$WORK/earlier" ] || find_earlier
  before=$(awk -F '\t' -v id="$bundle" '$1 == id && $2 != "-" { print $2; exit }' "$WORK/earlier")
  list_teams
  while [ ! -s "$WORK/teams" ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 2 ]; then
      if [ -n "$before" ]; then
        team=$before
        say "Xcode does not show an Apple ID here. Trying the team used for the app before."
        return
      fi
      say "Xcode still shows no team. If you know your Team ID (10 letters and numbers), you can type it."
      printf 'Team ID, or q to stop: '
      answer
      if valid_team "$reply"; then team=$reply; return; fi
    fi
    open -a Xcode 2>/dev/null
    check_again "Xcode has no Apple ID signed in." \
      "1. In Xcode, open the Xcode menu at the top left, then Settings, then Accounts (or Apple Accounts)." \
      "2. Click +, choose Apple ID or Apple Account, and sign in with the one you used before for this app." \
      "3. Click the account and check that a team is listed, such as \"Your Name (Personal Team)\"."
    list_teams
  done
  if [ -n "$before" ]; then
    one=$(awk -F '\t' -v id="$before" '$1 == id' "$WORK/teams")
    if [ -n "$one" ]; then
      team=$before
      team_name=$(part 2 "$one")
      return
    fi
    say "" "The app was made with an Apple team that is not signed in to Xcode now. The iPad accepts an update only from" \
      "the same team. If you know which Apple ID it was, type q, sign in with it in Xcode (Settings, Accounts), and" \
      "double-click this file again. Otherwise go on: the worst that happens is that the iPad refuses."
    printf '%s\tThe team used before, not signed in now\t-\n' "$before" >> "$WORK/teams"
  fi
  n=$(count "$WORK/teams")
  reply=1
  if [ "$n" -gt 1 ]; then
    say "" "Which Apple team did you choose for Piano Tutor in Xcode?"
    awk -F '\t' '{ print "  " NR ". " $2 "  (" $1 ($3 == "free" ? ", free" : "") ")" }' "$WORK/teams"
    choose "$n"
  fi
  one=$(line "$reply" "$WORK/teams")
  team=$(part 1 "$one")
  team_name=$(part 2 "$one")
}

# ---- Build and install

# Runs one of Apple's tools with its output in the log, and in $LOG.step for reading what went wrong.
step() {
  local result
  start_dots
  "$@" > "$LOG.step" 2>&1 < /dev/null
  result=$?
  stop_dots
  cat "$LOG.step" >> "$LOG"
  return $result
}

said() { grep -Eiq "$1" "$LOG.step"; }

again="Then double-click this file again."

# Known reasons in the text of Apple's tools. The wording can change or be in another language; what is not
# recognised ends in the general message with the tool's own words.
explain_signing() {
  if said 'maximum App ID limit|maximum number of App IDs'; then
    stop "Apple's limit for a free Apple ID is reached: 10 new app IDs in 7 days." \
      "Wait a few days, then double-click this file again. Do not change the app's ID: that makes it worse."
  elif said 'cannot be registered to your development team|app identifier .* is not available'; then
    stop "The app's ID belongs to another Apple team than the one signed in to Xcode." \
      "1. In Xcode: Settings, then Accounts. Sign in with the Apple ID you used for Piano Tutor before." "2. $again"
  elif said 'license agreement|PLA Update'; then
    stop "Apple has new terms to agree to." \
      "1. In Safari, open https://developer.apple.com/account and sign in with the Apple ID you use in Xcode." \
      "2. Agree to the new terms." "3. $again"
  elif said 'No Accounts?[: ]|No Account for Team|Unable to log in|session has expired|Xcode-Token'; then
    open -a Xcode 2>/dev/null
    stop "Xcode is not signed in with your Apple ID, or the sign-in ran out." \
      "1. In Xcode: Settings, then Accounts. Sign in, or sign in again if it asks." "2. $again"
  elif said 'errSecInternalComponent|User interaction is not allowed|User canceled'; then
    stop "The Mac did not let Xcode use your signing key." \
      "1. Double-click this file again." \
      "2. When the Mac asks for your password (\"codesign wants to use a key\"), type your Mac password and click Always Allow."
  fi
}

explain_general() {
  if said 'No space left on device'; then
    stop "The Mac's disk is full." "Free some space. $again"
  elif said 'Internet connection appears to be offline|NSURLErrorDomain|network connection was lost'; then
    stop "The Mac could not reach Apple." "Check that a web page opens in Safari. $again"
  fi
}

explain_build() {
  explain_signing
  explain_general
  if said 'iOS [0-9.]+ is not installed|platform.* is not installed|download and install the platform'; then
    open -a Xcode 2>/dev/null
    stop "Xcode is missing its iOS part." \
      "1. In Xcode: Settings, then Components (or Platforms). Click Get beside iOS and wait for it." "2. $again"
  elif said 'Developer Mode disabled'; then
    stop "Developer Mode is off on the iPad." \
      "1. On the iPad: Settings, then Privacy & Security, then Developer Mode. Turn it on and tap Restart." \
      "2. After the restart, unlock the iPad, tap Enable, and type the passcode." "3. $again"
  elif said 'Unable to find a (device|destination)|Timed out waiting for all destinations|device (is|was) (locked|not available)'; then
    stop "Xcode could not reach the iPad." "1. Unplug the iPad, plug it in again, and unlock it." \
      "2. Wait a minute: after an iPad or Xcode update, Xcode first has to get to know the iPad again." "3. $again"
  fi
  say "" "What Xcode said:"
  grep 'error:' "$LOG.step" | sort -u | tail -5
  stop_with_report "The app could not be built. This is probably not something you did." "Try once more. $again"
}

build_app() {
  local result facts
  # From nothing each time, so an old or half-finished build is never installed.
  rm -rf "${BUILD:?}"
  info prepare "$SOURCE/project.yml" "$bundle" "$team" ||
    stop_with_report "The newest version of the app has changed in a way this installer does not know." "Ask Claude to look at tools/install."
  (cd "$SOURCE" && xcodegen generate) >> "$LOG" 2>&1 ||
    stop_with_report "The Xcode project could not be made." "Double-click this file again later. If it fails again, ask Claude."

  say "" "Building the app. This takes several minutes, and a dot appears every few seconds." \
    "If the Mac asks to use a key in your keychain, type your Mac password and click Always Allow."
  # Without this, Xcode can reuse a 7-day permission that is half used up.
  info set_aside "$bundle" "$team" "$ASIDE" "$HOME"
  step xcodebuild -project "$SOURCE/PianoTutor.xcodeproj" -scheme PianoTutor -configuration Debug \
    -destination "id=$ipad" -derivedDataPath "$BUILD" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
  result=$?
  app="$BUILD/Build/Products/Debug-iphoneos/PianoTutor.app"
  if [ $result -ne 0 ] || [ ! -d "$app" ]; then
    explain_build
  fi
  # Built and signed: the fresh permission replaces the old one.
  rm -rf "${ASIDE:?}"

  facts=$(info built "$app")
  if [ "$(part 1 "$facts")" != "$bundle" ]; then
    stop_with_report "The built app does not have the ID it should have, so it was not installed." "Ask Claude to look at tools/install."
  fi
  days=$(part 3 "$facts")
  until_day=$(part 4 "$facts")
}

install_app() {
  local tries=0
  while true; do
    ready_ipad
    say "" "Putting it on \"$ipad_name\". Keep the iPad connected and unlocked. If the app is open, it closes..."
    touched=yes
    step xcrun devicectl device install app --device "$ipad" "$app" && return
    if said 'MismatchedApplicationIdentifier|does not match the installed application|application-identifier entitlement'; then
      stop "The iPad refused the update, because the app on it was made with another Apple team." \
        "Do not delete the app: your practice progress is in it." \
        "1. In Xcode: Settings, then Accounts. Sign in with the Apple ID you used for Piano Tutor before." \
        "2. $again" "If you do not know which one that was, ask Claude."
    elif said 'maximum number of (installed )?apps'; then
      stop "A free Apple ID allows three apps of your own on one iPad, and there are three already." \
        "Delete one of the OTHER apps you put there from a Mac, never Piano Tutor. $again"
    fi
    explain_general
    tail -3 "$LOG.step"
    tries=$((tries + 1))
    [ "$tries" -lt 3 ] || stop_with_report "The app could not be put on the iPad." \
      "1. Restart the iPad, connect it and unlock it." "2. $again"
    check_again "The app did not get onto the iPad. Often the cable or a locked screen is the reason." \
      "Unplug the iPad, plug it in again, and unlock it."
  done
}

# The app is on the iPad by now, so nothing here counts as a failed run.
open_app() {
  local tries=0
  while true; do
    step xcrun devicectl device process launch --device "$ipad" "$bundle" && return 0
    tries=$((tries + 1))
    [ "$tries" -lt 3 ] || return 1
    if is_locked; then
      say "" "The app is on the iPad, but the iPad is locked, so it could not be opened. Unlock the iPad."
    else
      say "" "The app is on the iPad, but it did not open. The first time, the iPad has to trust you as its maker:" \
        "1. On the iPad: Settings, then General, then VPN & Device Management." \
        "2. Under Developer App, tap your Apple ID, then Trust, and Trust again. The iPad needs internet for this." \
        "3. If nothing is listed there, just open Piano Tutor on the iPad yourself."
    fi
    printf '\nPress Return to try opening it again (or type s and Return to skip this). '
    read -r reply || return 1
    [ "$reply" = s ] || [ "$reply" = S ] && return 1
  done
}

# A copy on the Desktop for next week. Made here, so macOS does not stop it as a download. One the owner has
# moved or thrown away does not come back.
desktop_copy() {
  local copy="$HOME/Desktop/$LAUNCHER" mark="$STATE/desktop-copy-made"
  if [ -f "$copy" ] || [ ! -f "$mark" ]; then
    {
      cat "$SOURCE/$LAUNCHER" > "$copy.new" && chmod 755 "$copy.new" && mv "$copy.new" "$copy" && : > "$mark"
    } 2>> "$LOG"
  fi
  [ -f "$copy" ]
}

# ---- The run

mkdir -p "$WORK"
date > "$LOG"
command -v caffeinate > /dev/null 2>&1 && caffeinate -i -w $$ &

check_xcode
# Which version this is, for the log: GitHub writes the commit into the download.
gzip -dc "$STATE/download/app.tar.gz" 2>/dev/null | git get-tar-commit-id >> "$LOG" 2>/dev/null
rm -rf "${STATE:?}/download"
# A run that was cut off may have left Xcode's own files aside.
[ -d "$ASIDE" ] && info put_back "$ASIDE"
check_xcodegen
rm -f "${WORK:?}"/*

first=yes
if [ -f "$SETTINGS" ] && read_settings "$SETTINGS"; then
  first=no
elif [ -f "$ANSWERS" ] && read_settings "$ANSWERS"; then
  say "" "Your answers from last time, when the install did not finish:" "    The app's ID: $bundle" "    Apple team:   $team"
  if yes_no "Use them again?"; then first=no; else bundle=""; team=""; ipad=""; fi
fi

say "Looking for the iPad..."
ready_ipad
say "Found \"$ipad_name\"."
if [ "$first" = yes ]; then
  choose_id
  choose_team
else
  check_same_app
fi
say "" "iPad:         $ipad_name" "The app's ID: $bundle" "Apple team:   ${team_name:+$team_name, }$team"
write_settings "$ANSWERS"

build_app
install_app
# Only now, with the app on the iPad, do these answers count for next time.
write_settings "$SETTINGS"
rm -f "$ANSWERS"

opened=yes
open_app || opened=no
rm -rf "${BUILD:?}"

say "" "=================== Done ===================" "The newest Piano Tutor is on \"$ipad_name\"."
[ "$opened" = no ] && say "It did not open by itself: tap it on the iPad. If the iPad says \"Untrusted Developer\", do the steps above."
if [ "$days" = unknown ]; then
  say "With a free Apple ID it works for 7 days. Double-click the file again before then."
else
  say "It works until $until_day. Double-click the file again before then."
  [ "$days" -lt 6 ] && say "(Xcode reused an older permission, so that is sooner than the usual 7 days.)"
fi
desktop_copy && say "For next time, \"$LAUNCHER\" is on your Desktop."
say "============================================"
printf 'Press Return to end. '
read -r _
ended=yes
exit 0
