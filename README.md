# Dovy packages

Package repositories for the `dovy` command of [Dovy](https://dovy.cc), built from the [releases of nassimus26/dovy](https://github.com/nassimus26/dovy/releases):

| Where | Install |
|---|---|
| Debian, Ubuntu (apt, signed) | see below |
| Fedora, RHEL (dnf, signed) | see below |
| Windows (Scoop) | `scoop bucket add dovy https://github.com/nassimus26/dovy-packages` then `scoop install dovy` |
| Windows (winget) | `winget install NassimMoualek.Dovy` (once [winget-pkgs](https://github.com/microsoft/winget-pkgs) has merged it) |
| macOS, Linux (Nix) | `nix profile install github:nassimus26/dovy-packages` (flake.nix, the release's binaries) |
| macOS, Linux (Homebrew) | `brew install nassimus26/dovy/dovy` ([tap](https://github.com/nassimus26/homebrew-dovy)) |

The Linux packages need glibc 2.35 or newer: Ubuntu 22.04, Debian 12, Fedora 36, RHEL 10 and later.

## apt

```sh
curl -fsSL https://dovy.cc/apt.sh | sudo sh      # adds the key and the repository
sudo apt install dovy
```

or by hand:

```sh
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://nassimus26.github.io/dovy-packages/dovy.gpg | sudo tee /etc/apt/keyrings/dovy.gpg >/dev/null
curl -fsSL https://nassimus26.github.io/dovy-packages/apt/dovy.sources | sudo tee /etc/apt/sources.list.d/dovy.sources >/dev/null
sudo apt update && sudo apt install dovy
```

## dnf

```sh
sudo curl -fsSL -o /etc/yum.repos.d/dovy.repo https://nassimus26.github.io/dovy-packages/rpm/dovy.repo
sudo dnf install dovy
```

## How it works

The release workflow of nassimus26/dovy attaches `dovy_VERSION_{amd64,arm64}.deb` and `dovy-VERSION-1.{x86_64,aarch64}.rpm` to each release. The **Publish** workflow here (`.github/workflows/publish.yml`):

1. downloads the packages of the three newest releases and checks them against each release's `SHA256SUMS` (`scripts/fetch-packages.sh`);
2. builds the apt repository (`apt/`, `InRelease` and `Release.gpg` signed) and the dnf repository (`rpm/`, packages and `repomd.xml` signed) with `scripts/build-repos.sh`, and deploys them to GitHub Pages;
3. writes `bucket/dovy.json` (Scoop) and `winget/manifests/...` (winget) with `scripts/render-manifests.py` and commits them;
4. installs `dovy` from the published repositories on Ubuntu 22.04 and 24.04 (x86-64 and Arm), Debian 12 and Fedora, and runs a program;
5. with a `WINGET_TOKEN` secret, opens the pull request of the new version on microsoft/winget-pkgs.

It runs when nassimus26/dovy publishes a release (with that repository's `PACKAGES_TOKEN`), every hour otherwise, and by hand from the Actions tab.

**Signing key.** The `GPG_PRIVATE_KEY` secret holds the armored RSA 4096 key that signs both repositories; its public half is served as [dovy.gpg](https://nassimus26.github.io/dovy-packages/dovy.gpg) and [dovy.asc](https://nassimus26.github.io/dovy-packages/dovy.asc). If it is ever replaced, users must fetch the new public key again.

## Licence

The scripts and workflows are MIT or Apache 2.0, like Dovy.
