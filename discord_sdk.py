"""Brew 0.9 · put Discord Rich Presence into the iPhone build when the Discord Social SDK is available.

  python3 discord_sdk.py fetch <folder>   unpack the SDK download (a GitHub release called "discord-sdk") into Vendor/
  python3 discord_sdk.py apply <spec>     add the SDK, the Discord sign-in link and the Application ID to project.yml / BrewRelease.yml

Needs Vendor/discord_partner_sdk.xcframework and DISCORD_APP_ID.txt (your Discord Application ID, only digits).
Without either, nothing changes: Brew builds as before and Settings says Discord isn't in this build."""
import pathlib, re, shutil, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent
SDK = ROOT / "Vendor" / "discord_partner_sdk.xcframework"


def fetch(folder):
    folder = pathlib.Path(folder)
    work = folder / "unpacked"
    work.mkdir(parents=True, exist_ok=True)
    # Unzip everything (the download may hold more zips inside), keeping framework symlinks intact.
    for _ in range(3):
        for z in list(folder.rglob("*.zip")):
            if z.with_suffix("").exists():
                continue
            out = z.with_suffix("")
            subprocess.run(["unzip", "-q", "-o", str(z), "-d", str(out)], check=True)
    found = [p for p in folder.rglob("discord_partner_sdk.xcframework") if p.is_dir()]
    if not found:
        print("::warning::The discord-sdk release has no discord_partner_sdk.xcframework inside. Building without Discord.")
        return
    SDK.parent.mkdir(exist_ok=True)
    if SDK.exists():
        shutil.rmtree(SDK)
    shutil.copytree(found[0], SDK, symlinks=True)
    print("Discord SDK ready:", found[0].relative_to(folder))


def app_id():
    f = ROOT / "DISCORD_APP_ID.txt"
    if not f.exists():
        return ""
    for line in f.read_text().splitlines():
        digits = re.sub(r"\D", "", line)
        if 15 <= len(digits) <= 22:
            return digits
    return ""


def apply(spec):
    spec = pathlib.Path(spec)
    app = app_id()
    if not SDK.is_dir() or not app:
        missing = "the SDK (a GitHub release named discord-sdk)" if not SDK.is_dir() else "your Application ID in DISCORD_APP_ID.txt"
        print(f"::notice::Building without Discord: missing {missing}.")
        return
    text = spec.read_text()
    head, sep, tail = text.partition("  BrewWidgets:\n")   # the Brew app target comes first

    def put(anchor, extra, after=True):
        nonlocal head
        if head.count(anchor) != 1:
            raise SystemExit(f"discord_sdk.py: can't find {anchor.strip()!r} in {spec}")
        head = head.replace(anchor, anchor + extra if after else extra + anchor)

    put("        UIBackgroundModes: [audio]\n",
        f'        BrewDiscordAppID: "{app}"\n'
        "        LSApplicationQueriesSchemes: [discord]\n"
        "        NSMicrophoneUsageDescription: \"Brew never records you. Discord's sign-in kit includes voice chat, which Brew doesn't use.\"\n")
    put("            CFBundleURLSchemes: [cukeesbrew]\n",
        "          - CFBundleURLName: com.cukees.brew.discord\n"
        f"            CFBundleURLSchemes: [discord-{app}]\n")
    dep = "      - framework: Vendor/discord_partner_sdk.xcframework\n        embed: true\n"
    if "    dependencies:\n" in head:
        put("    dependencies:\n", dep)
    else:
        put("    sources: [Sources, Shared]\n", "    dependencies:\n" + dep)
    spec.write_text(head + sep + tail)
    print(f"Discord Rich Presence is in this build (Application ID {app}).")


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("fetch", "apply"):
        raise SystemExit(__doc__)
    fetch(sys.argv[2]) if sys.argv[1] == "fetch" else apply(sys.argv[2])
