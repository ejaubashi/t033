#!/usr/bin/env python3
"""Validate the checked-in Xcode project and extension wiring without an Apple SDK."""
from pathlib import Path
import json
import plistlib
import re
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
TOKENS = re.compile(r'\s+|//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|[{}()=;,]|[^{}\s()=;,]+', re.S)


class OpenStepReader:
    def __init__(self, content):
        self.tokens = [token for token in TOKENS.findall(content)
                       if not token.isspace() and not token.startswith(("//", "/*"))]
        self.position = 0

    def take(self, expected=None):
        token = self.tokens[self.position]
        self.position += 1
        if expected is not None and token != expected:
            raise ValueError(f"Expected {expected}, received {token}")
        return token

    def value(self):
        token = self.take()
        if token == "{":
            result = {}
            while self.tokens[self.position] != "}":
                key = self.value()
                self.take("=")
                if key in result:
                    raise ValueError(f"Duplicate project key {key}")
                result[key] = self.value()
                self.take(";")
            self.take("}")
            return result
        if token == "(":
            result = []
            while self.tokens[self.position] != ")":
                result.append(self.value())
                if self.tokens[self.position] == ",":
                    self.take(",")
            self.take(")")
            return result
        return json.loads(token) if token.startswith('"') else token


def load_project():
    reader = OpenStepReader((ROOT / "Layer.xcodeproj/project.pbxproj").read_text())
    project = reader.value()
    if reader.position != len(reader.tokens):
        raise ValueError("Unexpected trailing project tokens")
    return project


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_plist(path):
    with path.open("rb") as stream:
        return plistlib.load(stream)


def main():
    project = load_project()
    objects = project["objects"]
    root = objects[project["rootObject"]]
    paths = {}

    def walk(group_id, parent):
        group = objects[group_id]
        directory = parent / group.get("path", "")
        for child_id in group["children"]:
            child = objects[child_id]
            if child["isa"] == "PBXGroup":
                walk(child_id, directory)
            elif child["isa"] == "PBXFileReference" and child["sourceTree"] != "BUILT_PRODUCTS_DIR":
                path = directory / child["path"]
                require(path.is_file(), f"Missing project file {path.relative_to(ROOT)}")
                paths[child_id] = path

    walk(root["mainGroup"], ROOT)
    targets = {objects[key]["name"]: objects[key] for key in root["targets"]}
    require(set(targets) == {"LAYER", "LayerShareExtension"}, "Expected app and Share Extension targets")
    for name, directory in [("LAYER", "LayerIOS"), ("LayerShareExtension", "LayerShareExtension")]:
        target = targets[name]
        source_phases = [objects[key] for key in target["buildPhases"] if objects[key]["isa"] == "PBXSourcesBuildPhase"]
        members = {paths[objects[key]["fileRef"]] for phase in source_phases for key in phase["files"]}
        actual_sources = set((ROOT / "Apps" / directory).glob("*.swift"))
        require(members == actual_sources, f"Source membership mismatch in {name}")
        privacy = read_plist(ROOT / "Apps" / directory / "PrivacyInfo.xcprivacy")
        require(privacy["NSPrivacyTracking"] is False, "Unexpected tracking declaration")
        resource_phases = [objects[key] for key in target["buildPhases"] if objects[key]["isa"] == "PBXResourcesBuildPhase"]
        resources = {paths[objects[key]["fileRef"]].name for phase in resource_phases for key in phase["files"]}
        require("PrivacyInfo.xcprivacy" in resources, f"Privacy manifest is absent from {name}")
        entitlements = read_plist(ROOT / "Apps" / directory / f"{directory}.entitlements")
        info = read_plist(ROOT / "Apps" / directory / "Info.plist")
        require(entitlements["com.apple.security.application-groups"] == [info["AppGroupIdentifier"]],
                f"App Group mismatch in {name}")
        require(info["AppGroupIdentifier"] == "$(LAYER_APP_GROUP_IDENTIFIER)", "Inconsistent App Group configuration")
        for key in target["packageProductDependencies"]:
            product = objects[key]
            package = objects[product["package"]]
            require((ROOT / package["relativePath"] / "Package.swift").is_file(), "Local package missing")

    app_info = read_plist(ROOT / "Apps/LayerIOS/Info.plist")
    require(bool(app_info["NSCalendarsWriteOnlyAccessUsageDescription"]), "Calendar permission explanation missing")
    share_info = read_plist(ROOT / "Apps/LayerShareExtension/Info.plist")
    extension = share_info["NSExtension"]
    require(extension["NSExtensionPointIdentifier"] == "com.apple.share-services", "Incorrect extension point")
    rules = extension["NSExtensionAttributes"]["NSExtensionActivationRule"]
    require(rules == {"NSExtensionActivationSupportsText": True, "NSExtensionActivationSupportsWebURLWithMaxCount": 1},
            "Share activation must be limited to text and one URL")
    app = targets["LAYER"]
    embedded = [objects[key] for key in app["buildPhases"] if objects[key]["isa"] == "PBXCopyFilesBuildPhase"]
    require(len(embedded) == 1 and embedded[0]["dstSubfolderSpec"] == "13", "Embedded extension phase missing")
    embedded_product = objects[embedded[0]["files"][0]]["fileRef"]
    require(embedded_product == targets["LayerShareExtension"]["productReference"], "Wrong extension embedded")
    dependency = objects[app["dependencies"][0]]["target"]
    require(objects[dependency]["name"] == "LayerShareExtension", "Extension target dependency missing")
    scheme = ET.parse(ROOT / "Layer.xcodeproj/xcshareddata/xcschemes/LAYER.xcscheme")
    for buildable in scheme.iter("BuildableReference"):
        require(objects[buildable.attrib["BlueprintIdentifier"]]["name"] == "LAYER", "Scheme target missing")
    print(f"Project checks passed. {len(paths)} files, two targets, shared package, App Group and embedded extension verified structurally.")


if __name__ == "__main__":
    main()
