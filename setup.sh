#!/bin/bash
# Creates PianoTutor.xcodeproj and opens it in Xcode. Run on your Mac from this folder:  ./setup.sh
set -e
cd "$(dirname "$0")"

# The app needs a unique bundle identifier before Xcode can sign it for your iPad.
current=$(awk '/PRODUCT_BUNDLE_IDENTIFIER:/ {print $2}' project.yml)
if [ "$current" = "com.yourname.pianotutor" ]; then
  echo "The app needs a unique identifier, written like a reversed web address."
  echo "Use something only you would use, for example com.$(whoami | tr -cd '[:alnum:]').pianotutor"
  while true; do
    read -r -p "Bundle identifier: " id
    if [[ "$id" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] && [ "$id" != "com.yourname.pianotutor" ]; then break; fi
    echo "That doesn't look right. Use letters, numbers, dots and dashes, for example com.myname.pianotutor"
  done
  prefix="${id%.*}"
  perl -pi -e "s/PRODUCT_BUNDLE_IDENTIFIER: com\.yourname\.pianotutor/PRODUCT_BUNDLE_IDENTIFIER: $id/; s/bundleIdPrefix: com\.yourname/bundleIdPrefix: $prefix/" project.yml
  echo "Saved $id in project.yml. Commit that change so the cloud build uses it too."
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
