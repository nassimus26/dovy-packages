#!/usr/bin/env python3
"""Writes the Scoop, winget and Nix manifests of a Dovy release.

    scripts/render-manifests.py TAG SHA256SUMS RELEASE_DATE

TAG is the release tag (v0.1.1), SHA256SUMS that release's checksum file,
RELEASE_DATE its publication date (YYYY-MM-DD). Writes bucket/dovy.json
(this repository is the Scoop bucket) and
winget/manifests/n/NassimMoualek/Dovy/VERSION/*.yaml, the layout of
microsoft/winget-pkgs, and nix/sources.json, which flake.nix reads. Fails if a Windows archive is missing from the
checksums, so a release whose builds are still running is not published.
"""
import json
import pathlib
import re
import sys

REPO = "https://github.com/nassimus26/dovy"
ID = "NassimMoualek.Dovy"
SHORT = "Compiler, build tool and language server for the Dovy programming language"
LONG = (
    "Dovy is a statically typed, compiled language that reads like Python or Kotlin "
    "and runs at native speed. The dovy command creates, checks, runs, tests and builds "
    "Dovy projects, and serves editors (dovy lsp, dovy dap). It carries the standard "
    "library and the runtime; building native programs uses the platform's linker "
    "(Visual Studio Build Tools or LLVM on Windows)."
)
WINGET_SCHEMA = "1.9.0"


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit("usage: render-manifests.py TAG SHA256SUMS RELEASE_DATE")
    tag, sums_path, date = sys.argv[1:]
    if not re.fullmatch(r"v\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?", tag):
        sys.exit(f"tag must look like v0.1.1, got {tag}")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", date):
        sys.exit(f"date must be YYYY-MM-DD, got {date}")
    version = tag[1:]
    sums = {}
    for line in pathlib.Path(sums_path).read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and re.fullmatch(r"[0-9a-f]{64}", parts[0]):
            sums[parts[1].lstrip("*")] = parts[0]
    base = f"{REPO}/releases/download/{tag}"
    arches = {"64bit": ("windows-x64", "x64"), "arm64": ("windows-arm64", "arm64")}
    for target, _ in arches.values():
        if f"dovy-{target}.zip" not in sums:
            sys.exit(f"{sums_path} has no checksum for dovy-{target}.zip")

    scoop = {
        "version": version,
        "description": SHORT,
        "homepage": "https://dovy.cc",
        "license": "MIT|Apache-2.0",
        "notes": "dovy build links programs with the Visual Studio Build Tools (Desktop development with C++) or LLVM.",
        "architecture": {
            key: {
                "url": f"{base}/dovy-{target}.zip",
                "hash": sums[f"dovy-{target}.zip"],
                "extract_dir": f"dovy-{target}",
            }
            for key, (target, _) in arches.items()
        },
        "bin": "dovy.exe",
        "checkver": {"github": REPO},
        "autoupdate": {
            "architecture": {
                key: {
                    "url": f"{REPO}/releases/download/v$version/dovy-{target}.zip",
                    "extract_dir": f"dovy-{target}",
                }
                for key, (target, _) in arches.items()
            },
            "hash": {"url": "$baseurl/SHA256SUMS"},
        },
    }
    pathlib.Path("bucket").mkdir(exist_ok=True)
    pathlib.Path("bucket/dovy.json").write_text(json.dumps(scoop, indent=4) + "\n")

    out = pathlib.Path("winget/manifests/n/NassimMoualek/Dovy") / version
    out.mkdir(parents=True, exist_ok=True)
    head = f"# yaml-language-server: $schema=https://aka.ms/winget-manifest.{{kind}}.{WINGET_SCHEMA}.schema.json\n\n"
    common = f"PackageIdentifier: {ID}\nPackageVersion: {version}\n"
    (out / f"{ID}.yaml").write_text(
        head.format(kind="version") + common
        + f"DefaultLocale: en-US\nManifestType: version\nManifestVersion: {WINGET_SCHEMA}\n"
    )
    installers = "".join(
        f"""- Architecture: {arch}
  InstallerUrl: {base}/dovy-{target}.zip
  InstallerSha256: {sums[f"dovy-{target}.zip"].upper()}
  NestedInstallerFiles:
  - RelativeFilePath: dovy-{target}\\dovy.exe
    PortableCommandAlias: dovy
"""
        for target, arch in arches.values()
    )
    (out / f"{ID}.installer.yaml").write_text(
        head.format(kind="installer") + common
        + "InstallerType: zip\nNestedInstallerType: portable\n"
        + "MinimumOSVersion: 10.0.17763.0\n"
        + f"ReleaseDate: {date}\nInstallers:\n{installers}"
        + f"ManifestType: installer\nManifestVersion: {WINGET_SCHEMA}\n"
    )
    (out / f"{ID}.locale.en-US.yaml").write_text(
        head.format(kind="defaultLocale") + common
        + f"""PackageLocale: en-US
Publisher: Nassim MOUALEK
PublisherUrl: https://github.com/nassimus26
PublisherSupportUrl: {REPO}/issues
Author: Nassim MOUALEK
PackageName: Dovy
PackageUrl: https://dovy.cc
License: MIT OR Apache-2.0
LicenseUrl: {REPO}/blob/main/LICENSE-MIT
ShortDescription: {SHORT}
Description: {LONG}
Moniker: dovy
Tags:
- compiler
- programming-language
- dovy
- language-server
ReleaseNotesUrl: {REPO}/releases/tag/{tag}
Documentations:
- DocumentLabel: Getting started
  DocumentUrl: https://dovy.cc/docs/01-getting-started.html
ManifestType: defaultLocale
ManifestVersion: {WINGET_SCHEMA}
"""
    )
    nix_systems = {
        "x86_64-linux": "linux-x64",
        "aarch64-linux": "linux-arm64",
        "x86_64-darwin": "macos-x64",
        "aarch64-darwin": "macos-arm64",
    }
    for target in nix_systems.values():
        if f"dovy-{target}.tar.gz" not in sums:
            sys.exit(f"{sums_path} has no checksum for dovy-{target}.tar.gz")
    nix = {
        "version": version,
        "systems": {
            system: {
                "url": f"{base}/dovy-{target}.tar.gz",
                "sha256": sums[f"dovy-{target}.tar.gz"],
                "dir": f"dovy-{target}",
            }
            for system, target in nix_systems.items()
        },
    }
    pathlib.Path("nix").mkdir(exist_ok=True)
    pathlib.Path("nix/sources.json").write_text(json.dumps(nix, indent=2) + "\n")
    print(f"bucket/dovy.json, nix/sources.json and {out} at {version}")


if __name__ == "__main__":
    main()
