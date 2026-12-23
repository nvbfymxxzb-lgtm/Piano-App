#!/usr/bin/env python3
"""Stand-ins for the programs the installer calls. test_install.py links this file under each program's name.

They answer from state.json in the test's folder. The devicectl JSON has the fields that Apple's docs and published
open-source clients show; it is not a recording from a real iPad.
"""
import datetime
import json
import os
import plistlib
import sys
import time

MINE = "com.example-owner.pianotutor"
TEAM = "AB12CD34EF"
UDID = "00008103-000A11112222333A"


def profile(bundle, team, days_left, days_total=7):
    now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None, microsecond=0)
    end = now + datetime.timedelta(days=days_left, minutes=-1)
    return b"\x30\x82signed" + plistlib.dumps({
        "TeamIdentifier": [team], "Entitlements": {"application-identifier": team + "." + bundle},
        "CreationDate": end - datetime.timedelta(days=days_total), "ExpirationDate": end}) + b"\x00\x01"


def write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(content if isinstance(content, bytes) else content.encode())


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def stub(tool, args):
    world = os.environ["FAKE_WORLD"]
    state = json.loads(read(world + "/state.json"))
    with open(world + "/calls", "a", encoding="utf-8") as f:
        f.write(" ".join([tool] + args) + "\n")

    def turn(key, default):
        """A list in the state is used up one entry per call; its last entry stays."""
        value = state.get(key, default)
        if isinstance(value, list):
            n = int(read(world + "/n-" + key)) if os.path.exists(world + "/n-" + key) else 0
            write(world + "/n-" + key, str(n + 1))
            return value[min(n, len(value) - 1)]
        return value

    def answer(key, default=""):
        """[exit code, text]"""
        value = state.get(key) or [0, default]
        code, text = value if isinstance(value[1], str) else turn(key, None)
        print(text)
        return code

    def option(name):
        return args[args.index(name) + 1]

    if tool == "curl":
        if state.get("curl"):
            return state["curl"]
        with open(state.get("archive", world + "/app.tar.gz"), "rb") as f:
            write(option("-o"), f.read())
    elif tool == "uname":
        print("Darwin")
    elif tool == "xcode-select":
        print(state.get("xcode-select", world + "/Applications/Xcode.app/Contents/Developer"))
    elif tool == "defaults":
        accounts = state.get("accounts", {"me": [TEAM]})
        teams = {a: [{"teamID": t, "teamName": "Sam Sample (Personal Team)", "isFreeProvisioningTeam": True} for t in ts]
                 for a, ts in turn("teams", accounts).items()}
        sys.stdout.flush()
        sys.stdout.buffer.write(plistlib.dumps({
            "DVTDeveloperAccountManagerAppleIDLists": {"IDE.Identifiers.Prod": [{"identifier": a} for a in accounts]},
            "IDEProvisioningTeamByIdentifier": teams, "SomeDate": datetime.datetime(2026, 1, 1)}))
    elif tool == "xcodegen":
        write(world + "/project.yml", read("project.yml"))
        return answer("xcodegen")
    elif tool == "brew":
        os.symlink(os.path.abspath(__file__), world + "/bin/xcodegen")
    elif tool == "xcodebuild":
        if args == ["-checkFirstLaunchStatus"]:
            return turn("first-launch", 0)
        if args == ["-version"]:
            return answer("version", "Xcode 26.1\nBuild version 17B55")
        cache = os.environ["HOME"] + "/Library/Developer/Xcode/UserData/Provisioning Profiles"
        write(world + "/profiles-during-build", "\n".join(sorted(os.listdir(cache))) if os.path.isdir(cache) else "")
        if state.get("build-hangs"):
            write(world + "/building", "")
            time.sleep(60)
        code = answer("build")
        if code == 0:
            app = option("-derivedDataPath") + "/Build/Products/Debug-iphoneos/PianoTutor.app"
            bundle = state.get("built-id", MINE)
            write(app + "/Info.plist", plistlib.dumps({"CFBundleIdentifier": bundle}))
            write(app + "/embedded.mobileprovision", profile(bundle, TEAM, state.get("days", 7)))
        return code
    elif tool == "xcrun":
        assert args[0] == "devicectl", args
        what = " ".join(args[1:4])
        if what.startswith("list devices"):
            result = {"devices": turn("devices", [[ipad()]])}
        elif what == "device info lockState":
            result = {"passcodeRequired": turn("locked", False)}
        elif what == "device info apps":
            if state.get("apps") == "fails":
                return 1
            result = {"apps": [{"bundleIdentifier": b, "name": n} for b, n in state.get("apps", [[MINE, "Piano Tutor"]])]}
        elif what == "device install app":
            assert os.path.isdir(args[-1]), args
            return answer("install")
        elif what == "device process launch":
            return answer("launch")
        elif what.startswith("manage pair"):
            return 0
        else:
            raise AssertionError(args)
        write(option("--json-output"), json.dumps({"info": {"jsonVersion": 3}, "result": result}))
    return 0


def ipad(udid=UDID, name="Sam's iPad", **changes):
    d = {"identifier": "0F0F0F0F-1111-2222-3333-444444444444",
         "hardwareProperties": {"udid": udid, "deviceType": "iPad", "platform": "iOS", "reality": "physical"},
         "deviceProperties": {"name": name, "developerModeStatus": "enabled"},
         "connectionProperties": {"pairingState": "paired", "tunnelState": "connected", "transportType": "wired"}}
    for part in d.values():
        if isinstance(part, dict):
            part.update({k: v for k, v in changes.items() if k in part})
    return d


if __name__ == "__main__":
    sys.exit(stub(os.path.basename(sys.argv[0]), sys.argv[1:]))
