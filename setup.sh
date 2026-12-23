#!/bin/bash
# Creates PianoTutor.xcodeproj and opens it in Xcode, for working on the app. Run on your Mac from this folder:  ./setup.sh
# To just put the app on the iPad, double-click "Install Piano Tutor.command" instead (README.md).
set -e
cd "$(dirname "$0")"

# The app needs a unique bundle identifier before Xcode can sign it for your iPad.
current=$(awk '/PRODUCT_BUNDLE_IDENTIFIER:/ {print $2}' project.yml)
if [ "$current" = "com.yourname.pianotutor" ]; then
  echo "The app needs a unique identifier, written like a reversed web address."
  echo "If Piano Tutor is already on your iPad, use the same one as before: another one makes a second, empty app."
  used=$(sed -n 's/^bundle=//p' "$HOME/Library/PianoTutorInstaller/settings" 2>/dev/null | head -1)
  if [ -n "$used" ]; then
    echo "The one-click installer on this Mac uses: $used"
  else
    echo "Otherwise use something only you would use, for example com.$(whoami | tr -cd '[:alnum:]').pianotutor"
  fi
  while true; do
    read -r -p "Bundle identifier: " id
    if [[ "$id" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] && [ "$id" != "com.yourname.pianotutor" ]; then break; fi
    echo "That doesn't look right. Use letters, numbers, dots and dashes, for example com.myname.pianotutor"
  done
  prefix="${id%.*}"
  perl -pi -e "s/PRODUCT_BUNDLE_IDENTIFIER: com\.yourname\.pianotutor/PRODUCT_BUNDLE_IDENTIFIER: $id/; s/bundleIdPrefix: com\.yourname/bundleIdPrefix: $prefix/" project.yml
  echo "Saved $id in this folder's project.yml. It is yours alone: keep it on this Mac and never commit it (AGENTS.md rule 7)."
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "Installing XcodeGen with Homebrew…"
    brew install xcodegen
  else
    echo "XcodeGen is needed. Install Homebrew from https://brew.sh, then run this script again."
    exit 1
  fi
fi
xcodegen generate
echo "Running the core tests…"
(cd PianoCore && swift test 2>&1 | grep -E "Executed [0-9]+ tests|error:" | tail -3) || echo "Some core tests failed: see the output above."
open PianoTutor.xcodeproj
echo
echo "Next, in Xcode: select the PianoTutor target, open Signing & Capabilities, choose your Apple ID as the Team,"
echo "plug in the iPad, pick it as the destination at the top, and press Run (⌘R)."
