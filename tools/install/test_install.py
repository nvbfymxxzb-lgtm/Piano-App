"""Runs the real one-click installer against stand-ins for Apple's tools, Homebrew and the network.

    python3 -B -m unittest tools/install/test_install.py

The stand-ins are in fake_tools.py. Passing here says the installer decides rightly, not that Apple's tools behave
this way. On a Mac this also runs under its bash 3.2.
"""
import json
import os
import signal
import subprocess
import sys
import tarfile
import tempfile
import time
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fake_tools import MINE, TEAM, UDID, ipad, profile, read, write  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
FAKE = os.path.join(HERE, "fake_tools.py")
LAUNCHER = "Install Piano Tutor.command"
OTHER_TEAM = "ZZ99YY88XX"
TOOLS = ["curl", "xcode-select", "xcodebuild", "xcrun", "xcodegen", "brew", "defaults", "open", "caffeinate", "git", "uname"]


# ---- The tests

class Installer(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="piano install ")
        self.addCleanup(folder.cleanup)
        self.world = folder.name
        self.home = self.world + "/home"
        self.kept = self.home + "/Library/PianoTutorInstaller"
        self.cache = self.home + "/Library/Developer/Xcode/UserData/Provisioning Profiles"
        os.makedirs(self.home + "/Desktop")
        os.makedirs(self.world + "/bin")
        os.makedirs(self.world + "/Applications/Xcode.app/Contents/Developer")
        for tool in TOOLS:
            os.symlink(FAKE, self.world + "/bin/" + tool)
        os.symlink(sys.executable, self.world + "/bin/python3")
        with tarfile.open(self.world + "/app.tar.gz", "w:gz") as tar:
            for name in ("project.yml", LAUNCHER, "tools/install"):
                tar.add(os.path.join(REPO, name), "Piano-App-main/" + name)

    def command(self, state):
        write(self.world + "/state.json", json.dumps(state))
        write(self.world + "/calls", "")
        for name in os.listdir(self.world):
            if name.startswith("n-"):
                os.remove(os.path.join(self.world, name))
        env = {"HOME": self.home, "PIANO_TEST_BIN": self.world + "/bin", "FAKE_WORLD": self.world, "PATH": os.environ["PATH"],
               "PIANO_TEST_APPLICATIONS": self.world + "/Applications", "LANG": "en_US.UTF-8", "PYTHONDONTWRITEBYTECODE": "1"}
        return dict(args=["/bin/bash", os.path.join(REPO, LAUNCHER)], env=env, cwd=self.home, text=True,
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

    def run_it(self, typed="", ok=True, **state):
        """typed: one character per answer; a space is a plain Return."""
        state = {k.replace("_", "-"): v for k, v in state.items()}
        lines = typed if isinstance(typed, list) else ["" if c == " " else c for c in typed]
        done = subprocess.run(input="".join(x + "\n" for x in lines), timeout=60, **self.command(state))
        self.out = done.stdout
        self.assertEqual(done.returncode, 0 if ok else 1, self.out)
        self.assertNotIn("syntax error", self.out)
        self.assertNotIn("command not found", self.out)
        self.assertIn("Press Return to end.", self.out)
        self.assertFalse(os.path.exists(self.kept + "/running"), "the lock must go")
        self.assertNotIn("uninstall", self.calls())
        if not ok:
            self.assertIn("Not finished", self.out)
        return self.out

    def calls(self):
        return read(self.world + "/calls")

    def settings(self):
        path = self.kept + "/settings"
        return read(path) if os.path.exists(path) else None

    def save(self, bundle=MINE, team=TEAM, udid=UDID):
        text = "bundle=%s\nteam=%s\nipad=%s\n" % (bundle, team, udid)
        write(self.kept + "/settings", text)
        return text

    def earlier(self, folder="Downloads/Piano-App-main", bundle=MINE, team=TEAM):
        path = os.path.join(self.home, folder)
        write(path + "/project.yml", read(REPO + "/project.yml").replace("com.yourname.pianotutor", bundle))
        if team:
            write(path + "/PianoTutor.xcodeproj/project.pbxproj",
                  "DEVELOPMENT_TEAM = %s;\nPRODUCT_BUNDLE_IDENTIFIER = %s;\n" % (team, bundle))

    def installed(self):
        return "device install app" in self.calls()

    # The two ordinary runs

    def test_first_run_uses_the_id_on_the_ipad(self):
        out = self.run_it("y ")
        self.assertIn(MINE, out)
        self.assertEqual(self.settings(), "bundle=%s\nteam=%s\nipad=%s\n" % (MINE, TEAM, UDID))
        spec = read(self.world + "/project.yml")
        self.assertIn('        PRODUCT_BUNDLE_IDENTIFIER: "%s"\n        DEVELOPMENT_TEAM: "%s"\n' % (MINE, TEAM), spec)
        self.assertNotIn("com.yourname", spec)
        self.assertIn("-allowProvisioningUpdates", self.calls())
        self.assertIn("-destination id=" + UDID, self.calls())
        self.assertIn("It works until", out)
        self.assertNotIn("sooner than", out)
        copy = self.home + "/Desktop/" + LAUNCHER
        self.assertTrue(os.access(copy, os.X_OK))
        self.assertEqual(read(copy), read(os.path.join(REPO, LAUNCHER)))
        self.assertEqual(os.stat(self.kept).st_mode & 0o777, 0o700)
        self.assertFalse(os.path.exists(self.kept + "/build"))

    def test_weekly_refresh_asks_nothing(self):
        before = self.save()
        self.run_it(" ")
        self.assertTrue(self.installed())
        self.assertEqual(self.settings(), before)

    def test_a_thrown_away_desktop_copy_does_not_come_back(self):
        self.save()
        self.run_it(" ")
        os.remove(self.home + "/Desktop/" + LAUNCHER)
        self.run_it(" ")
        self.assertFalse(os.path.exists(self.home + "/Desktop/" + LAUNCHER))

    # The owner's progress: never a second app by accident

    def test_wrong_id_on_ipad_installs_nothing(self):
        self.run_it("n ", ok=False)
        self.assertFalse(self.installed())
        self.assertIsNone(self.settings())

    def test_ipad_cannot_list_apps_id_comes_from_the_earlier_download(self):
        self.earlier()
        out = self.run_it("y1 ", apps="fails")
        self.assertIn("second, empty Piano Tutor", out)
        self.assertIn("bundle=" + MINE, self.settings())

    def test_unsure_about_the_id_can_stop(self):
        self.earlier()
        self.run_it("y2q ", ok=False, apps="fails")
        self.assertFalse(self.installed())

    def test_no_trace_of_the_id_it_is_typed_not_invented(self):
        out = self.run_it(["y", "nonsense", "com.yourname.pianotutor", MINE, "y", ""], apps=[])
        self.assertEqual(out.count("does not look right"), 2)
        self.assertIn("bundle=" + MINE, self.settings())

    def test_a_new_id_only_when_the_owner_says_the_app_is_not_there(self):
        self.run_it("nn ", ok=False, apps=[])
        self.assertIn("com.piano-", self.out)
        self.assertFalse(self.installed())

    def test_two_piano_tutors_owner_chooses(self):
        self.run_it("2 ", apps=[["com.old.pianotutor", "Piano Tutor"], [MINE, "Piano Tutor"]])
        self.assertIn("bundle=" + MINE, self.settings())

    def test_saved_id_differs_from_the_ipads(self):
        before = self.save(bundle="com.wrong.pianotutor")
        self.run_it("n ", ok=False)
        self.assertFalse(self.installed())
        self.assertEqual(self.settings(), before)
        self.run_it("y ")
        self.assertIn("bundle=" + MINE, self.settings())

    def test_a_build_with_another_id_is_not_installed(self):
        self.save()
        self.run_it(" ", ok=False, built_id="com.yourname.pianotutor")
        self.assertFalse(self.installed())

    # Teams

    def test_the_team_used_before_is_taken_without_asking(self):
        self.earlier()
        self.run_it("y ", accounts={"me": [OTHER_TEAM, TEAM]})
        self.assertIn("team=" + TEAM, self.settings())

    def test_several_teams_and_no_trace(self):
        self.run_it("y92 ", accounts={"me": [OTHER_TEAM, TEAM]})
        self.assertIn("team=" + TEAM, self.settings())

    def test_a_signed_out_accounts_team_is_not_offered(self):
        self.run_it("y ", accounts={"me": [TEAM]}, teams={"me": [TEAM], "gone": [OTHER_TEAM]})
        self.assertIn("team=" + TEAM, self.settings())

    def test_no_apple_id_then_signed_in(self):
        # Two calls (Xcode's and xcodebuild's settings) for each look.
        out = self.run_it("y  ", teams=[{}, {}, {"me": [TEAM]}])
        self.assertIn("no Apple ID signed in", out)
        self.assertIn("team=" + TEAM, self.settings())

    # Things in the way

    def refuses(self, words, typed=" ", **state):
        before = self.settings()
        out = self.run_it(typed, ok=False, **state)
        self.assertIn(words, out)
        self.assertEqual(self.settings(), before)
        return out

    def test_no_internet(self):
        write(self.kept + "/source/keep", "last download")
        out = self.refuses("no internet", curl=6)
        self.assertIn("not touched", out)
        self.assertTrue(os.path.exists(self.kept + "/source/keep"))

    def test_github_error(self):
        self.refuses("GitHub", curl=22)

    def test_a_sign_in_page_instead_of_the_download(self):
        write(self.world + "/page.html", "<html>Hotel wifi</html>")
        self.refuses("hotel", archive=self.world + "/page.html")

    def test_no_xcode(self):
        os.rename(self.world + "/Applications/Xcode.app", self.world + "/gone")
        self.refuses("Xcode is not on this Mac", xcode_select="/Library/Developer/CommandLineTools")

    def test_xcode_there_but_not_selected(self):
        self.save()
        self.run_it(" ", xcode_select="/Library/Developer/CommandLineTools")

    def test_xcode_not_opened_yet(self):
        self.save()
        self.assertIn("has not been set up", self.run_it("  ", first_launch=[69, 0]))

    def test_xcode_terms_not_agreed(self):
        self.refuses("still not ready", "  ", version=[69, "You have not agreed to the Xcode license"])

    def test_old_xcode(self):
        self.refuses("too old", version=[0, "Xcode 15.4"])

    def test_no_homebrew(self):
        for tool in ("brew", "xcodegen"):
            os.remove(self.world + "/bin/" + tool)
        self.refuses("https://brew.sh")

    def test_xcodegen_is_installed_with_homebrew(self):
        self.save()
        os.remove(self.world + "/bin/xcodegen")
        self.run_it(" ")
        self.assertIn("brew install xcodegen", self.calls())

    def test_no_ipad_then_connected(self):
        self.save()
        out = self.run_it("  ", devices=[[ipad(tunnelState="unavailable")], [ipad()]])
        self.assertIn("No iPad found (this Mac knows \"Sam's iPad\"", out)

    def test_iphones_and_simulators_are_not_ipads(self):
        self.refuses("No iPad found", "q ", devices=[[ipad(deviceType="iPhone"), ipad(reality="simulated")]])

    def test_ipad_does_not_trust_the_mac(self):
        self.save()
        out = self.run_it("  ", devices=[[ipad(pairingState="unpaired")], [ipad()]])
        self.assertIn("Trust This Computer?", out)
        self.assertIn("manage pair --device " + UDID, self.calls())

    def test_developer_mode_off(self):
        self.save()
        self.assertIn("Developer Mode is off", self.run_it("  ", devices=[[ipad(developerModeStatus="disabled")], [ipad()]]))

    def test_locked_ipad(self):
        self.save()
        self.assertIn("The iPad is locked", self.run_it("  ", locked=[True, False]))

    def test_a_wrong_report_does_not_shut_the_owner_out(self):
        self.save()
        self.run_it("       ", locked=True)
        self.assertTrue(self.installed())

    def test_fields_apple_leaves_out_do_not_block(self):
        self.save()
        self.run_it(" ", devices=[[{"hardwareProperties": {"udid": UDID, "deviceType": "iPad"}}]], locked=None)

    def test_two_ipads(self):
        self.run_it("2y ", devices=[[ipad("00008103-000B", "Old iPad"), ipad()]])
        self.assertIn("ipad=" + UDID, self.settings())

    def test_another_ipad_than_last_time(self):
        self.save()
        self.refuses("Connect the iPad you want", "n ", devices=[[ipad("00008103-000B", "Old iPad")]])

    def test_known_build_failures(self):
        self.save()
        for said, told in {
            # The first two are recorded from Xcode 16.4; the others are from developers' reports.
            "/x/PianoTutor.xcodeproj: error: No Accounts: Add a new account in Accounts settings. (in target 'PianoTutor')": "not signed in with your Apple ID",
            "xcodebuild: error: Unable to find a device matching the provided destination specifier:": "could not reach the iPad",
            "error: Your maximum App ID limit has been reached.": "Do not change the app's ID",
            'error: The app identifier "x" cannot be registered to your development team': "belongs to another Apple team",
            "error: iOS 26.1 is not installed. Please download and install the platform": "missing its iOS part",
            "Command CodeSign failed: errSecInternalComponent": "Always Allow",
            "write: No space left on device": "disk is full",
        }.items():
            with self.subTest(said):
                self.refuses(told, build=[65, said])
                self.assertFalse(self.installed())

    def test_unknown_build_failure_gives_a_report_without_private_details(self):
        self.save()
        out = self.refuses("could not be built", build=[
            65, "/Users/samsample/x.swift:1: error: surprise\n%s %s %s\nApple Development: sam@example.com (%s)" % (MINE, TEAM, UDID, TEAM)])
        self.assertIn("error: surprise", out)
        self.assertIn("not touched", out)
        report = read(self.kept + "/problem-report.txt")
        self.assertIn("surprise", report)
        for private in (MINE, TEAM, UDID, "sam@example.com", "samsample", "Sam's iPad"):
            self.assertNotIn(private, report)

    def test_team_mismatch_never_suggests_deleting_the_app(self):
        self.save()
        self.assertIn("Do not delete the app", self.refuses("another Apple team", install=[1, "MismatchedApplicationIdentifierEntitlement"]))

    def test_install_works_the_second_time(self):
        self.save()
        self.run_it("  ", install=[[1, "connection interrupted"], [0, ""]])

    def test_failed_first_install_offers_the_answers_again(self):
        self.run_it("y   ", ok=False, install=[1, "no idea"])
        self.assertIsNone(self.settings())
        self.assertIn("Never delete the app", self.out)
        self.assertIn("Your answers from last time", self.run_it("y "))
        self.assertIsNotNone(self.settings())

    def test_developer_not_trusted_on_the_ipad(self):
        out = self.run_it("y  ", launch=[[1, "not been explicitly trusted"], [0, ""]])
        self.assertIn("VPN & Device Management", out)
        self.assertIn("Done", out)

    def test_app_that_will_not_open_still_counts_as_installed(self):
        self.save()
        self.assertIn("tap it on the iPad", self.run_it("s ", launch=[1, "no"]))

    # The 7 days

    def put_profiles(self):
        write(self.cache + "/ours.mobileprovision", profile(MINE, TEAM, 2))
        write(self.cache + "/other-app.mobileprovision", profile("com.example.other", TEAM, 2))
        write(self.cache + "/paid.mobileprovision", profile(MINE, TEAM, 200, 365))

    def test_a_half_used_permission_is_renewed(self):
        self.save()
        self.put_profiles()
        self.run_it(" ")
        self.assertEqual(read(self.world + "/profiles-during-build").split(), ["other-app.mobileprovision", "paid.mobileprovision"])
        self.assertFalse(os.path.exists(self.cache + "/ours.mobileprovision"))

    def test_a_failed_build_puts_the_permission_back(self):
        self.save()
        self.put_profiles()
        self.refuses("could not be built", build=[65, "error: x"])
        self.assertEqual(len(os.listdir(self.cache)), 3)

    def test_a_short_permission_is_said_plainly(self):
        self.save()
        self.assertIn("sooner than the usual 7 days", self.run_it(" ", days=2))

    # Cut off half way

    def test_interrupted_run_leaves_everything_and_can_run_again(self):
        before = self.save()
        self.put_profiles()
        run = subprocess.Popen(stdin=subprocess.PIPE, start_new_session=True, **self.command({"build-hangs": True}))
        for _ in range(300):
            if os.path.exists(self.world + "/building"):
                break
            time.sleep(0.1)
        os.killpg(run.pid, signal.SIGINT)
        out, _ = run.communicate(timeout=30)
        self.assertIn("stopped before it finished", out)
        self.assertFalse(self.installed())
        self.assertEqual(self.settings(), before)
        self.assertEqual(len(os.listdir(self.cache)), 3)
        self.assertFalse(os.path.exists(self.kept + "/running"))
        self.run_it(" ")

    def test_a_killed_run_is_cleaned_up_by_the_next(self):
        self.save()
        write(self.kept + "/running/pid", "999999")
        write(self.kept + "/profiles-aside/0.mobileprovision", profile("com.example.other", TEAM, 2))
        write(self.kept + "/profiles-aside/list.json", json.dumps({"0.mobileprovision": self.cache + "/back.mobileprovision"}))
        self.run_it(" ")
        self.assertTrue(os.path.exists(self.cache + "/back.mobileprovision"))

    def test_two_windows(self):
        self.save()
        other = subprocess.Popen(["/bin/bash", "-c", "read -r x", "Piano"], stdin=subprocess.PIPE)
        self.addCleanup(other.communicate)
        write(self.kept + "/running/pid", str(other.pid))
        done = subprocess.run(input="\n", timeout=60, **self.command({}))
        self.assertIn("already running", done.stdout)
        self.assertTrue(os.path.exists(self.kept + "/running/pid"), "the other window's lock must stay")

    def test_damaged_settings_are_asked_for_again(self):
        write(self.kept + "/settings", "bundle=$(touch %s/hacked)\nteam=x\n" % self.world)
        self.run_it("y ")
        self.assertFalse(os.path.exists(self.world + "/hacked"))
        self.assertIn("bundle=" + MINE, self.settings())


class RealOutput(unittest.TestCase):
    """Text recorded from Apple's tools on the cloud Mac (Xcode 16.4, 23 December 2026, no iPad, no Apple ID)."""

    def ask(self, command, content):
        with tempfile.TemporaryDirectory() as folder:
            write(folder + "/x.json", content)
            done = subprocess.run([sys.executable, "-B", HERE + "/apple_info.py", command, folder + "/x.json"],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            return done.returncode, done.stdout

    def test_no_devices(self):
        self.assertEqual(self.ask("devices", """{"info": {"commandType": "devicectl.list.devices", "environment": {},
            "jsonVersion": 3, "outcome": "success", "version": "506.7"}, "result": {"devices": []}}"""), (0, ""))

    def test_an_ipad_that_is_not_there(self):
        failed = """{"error": {"code": 1000, "domain": "com.apple.dt.CoreDeviceError", "userInfo": {"NSLocalizedDescription":
            {"string": "The specified device was not found. (Name: 00008103-000A11112222333A)"}}},
            "info": {"jsonVersion": 3, "outcome": "failed", "version": "506.7"}}"""
        self.assertEqual(self.ask("locked", failed), (0, "unknown\n"))
        self.assertNotEqual(self.ask("apps", failed)[0], 0)


class Repository(unittest.TestCase):
    def test_the_repository_keeps_the_placeholder(self):
        self.assertIn("PRODUCT_BUNDLE_IDENTIFIER: com.yourname.pianotutor\n", read(REPO + "/project.yml"))
        self.assertNotIn("DEVELOPMENT_TEAM", read(REPO + "/project.yml"))

    def test_plain_ascii(self):
        # bash 3.2 can take the bytes of a curly quote or an ellipsis for part of a variable's name.
        for name in (LAUNCHER, "tools/install/install.sh"):
            read(os.path.join(REPO, name)).encode("ascii")

