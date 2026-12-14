"""Build the per-target Release signing configuration on a temporary macOS runner."""
import datetime
import hashlib
import pathlib
import plistlib
import re
import sys

def load_profile(root, stem, bundle):
    p = plistlib.loads((root / (stem+'.plist')).read_bytes())
    team, uuid = p["TeamIdentifier"][0], p["UUID"]
    if not re.fullmatch("[A-Z0-9]{10}", team) or not re.fullmatch("[A-Fa-f0-9-]{36}", uuid):
        raise ValueError("Invalid Apple team or profile identifier")
    rights = p["Entitlements"]
    if rights["application-identifier"].split(".",1)[-1] != bundle:
        raise ValueError(f"Expected an App Store Connect profile for {bundle}")
    if rights.get("get-task-allow") or p.get("ProvisionsAllDevices") or "ProvisionedDevices" in p or not rights.get("beta-reports-active"):
        raise ValueError(f"{bundle} needs an App Store Connect distribution profile")
    if p["ExpirationDate"] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None):
        raise ValueError(f"Expired profile for {bundle}")
    return team,uuid,{hashlib.sha1(c).hexdigest().upper() for c in p["DeveloperCertificates"]}

def prepare(root,with_widgets):
    project = pathlib.Path("project.yml").read_text()
    bundle = "com.cukees.brew"
    team,uuid,prints = load_profile(root,"profile",bundle)
    ids = {bundle:uuid}
    if with_widgets:
        widget = bundle + ".widgets"
        widget_team, uid, available = load_profile(root,"widget",widget)
        if widget_team != team:
            raise ValueError("Both profiles must belong to the same team")
        prints &= available
        ids[widget] = uid
    else:
        project = project[:project.index("    dependencies:")] + project[project.index("\nschemes:"):]
    if not prints:
        raise ValueError("Choose the same Apple Distribution certificate for both profiles")
    for app,profile in ids.items():
        key = "        PRODUCT_BUNDLE_IDENTIFIER: "+app+"\n"
        if project.count(key) != 1:
            raise ValueError(f"Missing project target for {app}")
        project = project.replace(key,key+f'        PROVISIONING_PROFILE_SPECIFIER: "{profile}"\n')
    (root/"team").write_text(team)
    (root/"uuids").write_text("".join(value+"\n" for value in ids.values()))
    (root/"fingerprints").write_text("".join(value+"\n" for value in prints))
    options = dict(method="app-store-connect",destination="export",teamID=team,signingStyle="manual",
        signingCertificate="Apple Distribution",provisioningProfiles=ids,manageAppVersionAndBuildNumber=False,
        testFlightInternalTestingOnly=True)
    (root/"ExportOptions.plist").write_bytes(plistlib.dumps(options))
    pathlib.Path("BrewRelease.yml").write_text(project)

if __name__ == "__main__":
    prepare(pathlib.Path(sys.argv[1]),sys.argv[2] == "true")
