#!/usr/bin/env python3
"""Reads what Apple's tools say, for install.sh. Runs on the Mac with Xcode's own Python (3.9).

Output is one item per line, fields separated by tabs, "-" for a field that is empty.
Only devicectl's JSON files are read, never its screen text, which Apple says can change. Fields not in Apple's
documentation are read forgivingly: one that is missing gives "unknown", and install.sh then carries on.
"""
import datetime
import glob
import json
import os
import plistlib
import re
import shutil
import sys

PLACEHOLDER = "com.yourname.pianotutor"
BUNDLE_ID = re.compile(r"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$")
TEAM_ID = re.compile(r"^[A-Z0-9]{10}$")


def row(*fields):
    print("\t".join(re.sub(r"[\x00-\x1f\x7f]", " ", str(f)).strip() or "-" for f in fields))


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def usable_id(text):
    return bool(text) and bool(BUNDLE_ID.match(text)) and text.lower() != PLACEHOLDER


# ---- devicectl

def field(device, old, new, name):
    """A device's field: in the older place, else the newer one (Xcode 27 has both)."""
    value = (device.get(old) or {}).get(name)
    if value is None:
        value = ((device.get("properties") or {}).get(new) or {}).get(name)
    return value


def devices(path):
    """udid, name, paired (yes/no/unknown), Developer Mode (on/off/unknown), here (yes/no) for each iPad."""
    for d in load(path)["result"]["devices"]:
        udid = field(d, "hardwareProperties", "hardware", "udid")
        kind = " ".join(str(field(d, "hardwareProperties", "hardware", k) or "")
                        for k in ("deviceType", "productType", "marketingName"))
        if not udid or "iPad" not in kind or field(d, "hardwareProperties", "hardware", "reality") == "simulated":
            continue
        pairing = field(d, "connectionProperties", "connection", "pairingState")
        mode = field(d, "deviceProperties", "state", "developerModeStatus")
        tunnel = field(d, "connectionProperties", "connection", "tunnelState")
        name = (field(d, "deviceProperties", "state", "name") or field(d, "deviceProperties", "software", "name")
                or field(d, "hardwareProperties", "hardware", "marketingName") or "iPad")
        row(udid, name,
            {None: "unknown", "paired": "yes"}.get(pairing, "no"),
            {"enabled": "on", "disabled": "off"}.get(mode, "unknown"),
            "no" if tunnel == "unavailable" else "yes")


def apps(path):
    """bundle ID, name, and whether it looks like Piano Tutor, for each app installed from a Mac."""
    for a in load(path)["result"]["apps"]:
        bundle = a.get("bundleIdentifier") or ""
        name = a.get("name") or ""
        if usable_id(bundle):
            piano = "pianotutor" in bundle.lower() or name.lower().replace(" ", "") == "pianotutor"
            row(bundle, name, "piano" if piano else "other")


def locked(path):
    value = (load(path).get("result") or {}).get("passcodeRequired")
    print({True: "yes", False: "no"}.get(value, "unknown") if isinstance(value, bool) else "unknown")


# ---- Xcode's teams

def teams(*paths):
    """team ID, name, and free or paid, for each Apple ID signed in to Xcode.

    From Xcode's preferences, which Apple does not document. Xcode can keep the teams of an Apple ID that was signed
    out, so teams of accounts it no longer lists are left out, when that list can be read.
    """
    accounts, found = set(), {}

    def collect(value):
        if isinstance(value, dict):
            if isinstance(value.get("identifier"), str):
                accounts.add(value["identifier"])
            for v in value.values():
                collect(v)
        elif isinstance(value, list):
            for v in value:
                collect(v)

    settings = []
    for path in paths:
        try:
            with open(path, "rb") as f:
                settings.append(plistlib.load(f))
        except Exception:
            continue
    for s in settings:
        collect(s.get("DVTDeveloperAccountManagerAppleIDLists"))
    for key in ("IDEProvisioningTeamByIdentifier", "IDEProvisioningTeams"):
        for s in settings:
            by_account = s.get(key)
            if not isinstance(by_account, dict):
                continue
            known = accounts & set(by_account)
            for account, entries in by_account.items():
                if known and account not in known:
                    continue
                for t in entries if isinstance(entries, list) else []:
                    if isinstance(t, dict) and TEAM_ID.match(str(t.get("teamID"))):
                        found.setdefault(t["teamID"], t)
        if found:
            break
    for team, t in found.items():
        row(team, t.get("teamName") or "Apple ID", "free" if t.get("isFreeProvisioningTeam") else "paid")


# ---- Signed apps and their 7-day permission (the provisioning profile)

def read_profile(path):
    """A profile is a signed file with a property list inside."""
    try:
        with open(path, "rb") as f:
            data = f.read()
        return plistlib.loads(data[data.index(b"<?xml"):data.index(b"</plist>") + len(b"</plist>")])
    except Exception:
        return None


def app_facts(app):
    try:
        with open(os.path.join(app, "Info.plist"), "rb") as f:
            bundle = plistlib.load(f).get("CFBundleIdentifier") or ""
    except Exception:
        bundle = ""
    profile = read_profile(os.path.join(app, "embedded.mobileprovision")) or {}
    team = (profile.get("TeamIdentifier") or [""])[0]
    return bundle, team, profile.get("ExpirationDate")


def built(app):
    """bundle ID, team, whole days left, and the end date in words, of the app just built."""
    bundle, team, end = app_facts(app)
    if not isinstance(end, datetime.datetime):
        return row(bundle, team, "unknown", "")
    now = datetime.datetime.now(datetime.timezone.utc)
    end = end.replace(tzinfo=datetime.timezone.utc)
    local = end.astimezone()
    row(bundle, team, (end - now).days, local.strftime("%A ") + str(local.day) + local.strftime(" %B at %H:%M"))


def set_aside(bundle, team, aside, home):
    """Move this app's current 7-day profiles out of Xcode's cache, so that Xcode asks Apple for a fresh one.

    Without this Xcode keeps using the old one while it has days left, and a refresh on day 5 would last only two
    more days. Profiles of other apps, and a paid membership's year-long ones, stay where they are.
    """
    names = {}
    for folder in ("Library/Developer/Xcode/UserData/Provisioning Profiles", "Library/MobileDevice/Provisioning Profiles"):
        for path in glob.glob(os.path.join(glob.escape(os.path.join(home, folder)), "*.mobileprovision")):
            p = read_profile(path)
            if not p or (p.get("Entitlements") or {}).get("application-identifier") != team + "." + bundle:
                continue
            made, end = p.get("CreationDate"), p.get("ExpirationDate")
            if not made or not end or end - made > datetime.timedelta(days=8):
                continue
            os.makedirs(aside, exist_ok=True)
            name = "%d.mobileprovision" % len(names)
            # The list is written first: a run cut off here can still put everything back.
            names[name] = path
            with open(os.path.join(aside, "list.json"), "w", encoding="utf-8") as f:
                json.dump(names, f)
            shutil.move(path, os.path.join(aside, name))


def put_back(aside):
    try:
        names = load(os.path.join(aside, "list.json"))
    except (OSError, ValueError):
        names = {}
    for name, path in names.items():
        kept = os.path.join(aside, name)
        if os.path.exists(kept) and not os.path.exists(path):
            os.makedirs(os.path.dirname(path), exist_ok=True)
            shutil.move(kept, path)
    shutil.rmtree(aside, ignore_errors=True)


# ---- The bundle ID and team used before

def earlier(home):
    """bundle ID, team, and where it was found, newest first, from earlier downloads and Xcode's earlier builds."""
    found = []

    def add(when, bundle, team, where):
        if usable_id(bundle):
            found.append((when, bundle, team if TEAM_ID.match(team or "") else "-", where))

    def text(path):
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                return f.read()
        except OSError:
            return ""

    def look(folder, depth):
        try:
            names = os.listdir(folder)
        except PermissionError:
            row("!", "-", folder)
            return
        except OSError:
            return
        spec = text(os.path.join(folder, "project.yml")) if "project.yml" in names else ""
        if re.search(r"^name: PianoTutor\s*$", spec, re.M):
            when = os.path.getmtime(os.path.join(folder, "project.yml"))
            project = text(os.path.join(folder, "PianoTutor.xcodeproj", "project.pbxproj"))
            team = re.findall(r'DEVELOPMENT_TEAM = "?([A-Z0-9]{10})"?;', project)
            # What Xcode's own project says comes first: the ID may have been changed in Xcode.
            ids = re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([A-Za-z0-9.-]+)"?;', project)
            ids += re.findall(r'PRODUCT_BUNDLE_IDENTIFIER:\s*"?([A-Za-z0-9.-]+)', spec)
            for bundle in dict.fromkeys(ids):
                add(when, bundle, team[0] if team else "", folder)
            return
        if depth == 0:
            return
        for name in names:
            path = os.path.join(folder, name)
            if not name.startswith(".") and "." not in name[-12:].replace(".xcodeproj", ".") \
                    and name != "node_modules" and os.path.isdir(path) and not os.path.islink(path):
                look(path, depth - 1)

    # Not the photo, music and app folders: no project is there, and macOS would ask permission for each.
    skip = {"Library", "Pictures", "Music", "Movies", "Applications", "Public"}
    for name in sorted(os.listdir(home)):
        path = os.path.join(home, name)
        if name not in skip and not name.startswith(".") and os.path.isdir(path):
            look(path, 3)
    builds = os.path.join(glob.escape(home), "Library/Developer/Xcode/DerivedData/PianoTutor-*/Build/Products/*-iphoneos/PianoTutor.app")
    for app in glob.glob(builds):
        bundle, team, _ = app_facts(app)
        add(os.path.getmtime(app), bundle, team, "Xcode's last build")
    seen = {}
    for when, bundle, team, where in sorted(found, reverse=True):
        if bundle not in seen:
            seen[bundle] = [team, where]
        elif seen[bundle][0] == "-":
            seen[bundle][0] = team
    for bundle, (team, where) in seen.items():
        row(bundle, team, where)


def prepare(spec, bundle, team):
    """Put the owner's ID and team into the downloaded copy of project.yml. That copy is replaced on every run."""
    if not usable_id(bundle) or not TEAM_ID.match(team):
        sys.exit("bad ID or team")
    with open(spec, encoding="utf-8") as f:
        text = f.read()
    line = re.compile(r"^( +)PRODUCT_BUNDLE_IDENTIFIER: " + re.escape(PLACEHOLDER) + r"$", re.M)
    if len(line.findall(text)) != 1 or "DEVELOPMENT_TEAM" in text:
        sys.exit("project.yml is not as expected")
    # Quoted: an ID or team of digits must stay text.
    text = line.sub(lambda m: '%sPRODUCT_BUNDLE_IDENTIFIER: "%s"\n%sDEVELOPMENT_TEAM: "%s"'
                    % (m.group(1), bundle, m.group(1), team), text)
    text = text.replace("bundleIdPrefix: com.yourname", 'bundleIdPrefix: "%s"' % bundle.rsplit(".", 1)[0])
    with open(spec, "w", encoding="utf-8") as f:
        f.write(text)


def report(log, out, *private):
    """A copy of the log without the owner's details, to show to whoever helps."""
    with open(log, encoding="utf-8", errors="replace") as f:
        text = f.read()
    for word in sorted({p for p in private if len(p) > 2}, key=len, reverse=True):
        text = re.sub(re.escape(word), "(hidden)", text, flags=re.I)
    text = re.sub(r"/Users/[^/\s]+", "/Users/(hidden)", text)
    text = re.sub(r"[\w.+-]+@[\w-]+\.[\w.-]+", "(email)", text)
    text = re.sub(r"(Apple Development|iPhone Developer): [^\"\n]*", r"\1: (hidden)", text)
    text = re.sub(r"\b[0-9A-F]{8}-(?:[0-9A-F]{16}|(?:[0-9A-F]{4}-){3}[0-9A-F]{12})\b", "(id)", text, flags=re.I)
    text = re.sub(r"\b[0-9A-F]{40}\b", "(id)", text, flags=re.I)
    with open(out, "w", encoding="utf-8") as f:
        f.write(text)


if __name__ == "__main__":
    commands = {f.__name__: f for f in (devices, apps, locked, teams, built, set_aside, put_back, earlier, prepare, report)}
    commands[sys.argv[1]](*sys.argv[2:])
