#!/bin/bash
# Builds the signed apt and dnf repositories of Dovy.
#
#   scripts/build-repos.sh PACKAGES_DIR SITE_DIR
#
# PACKAGES_DIR holds the .deb and .rpm files of the releases to publish
# (dovy_VERSION_ARCH.deb, dovy-VERSION-1.ARCH.rpm). SITE_DIR is written as
# the root of the site, served at https://nassimus26.github.io/dovy-packages/:
#
#   dovy.gpg, dovy.asc     the signing key (binary for apt, armored for rpm)
#   apt/                   dists/stable/main/binary-{amd64,arm64}, pool/
#   rpm/                   the packages, repodata/ and dovy.repo
#
# The key is the secret key in GNUPGHOME whose fingerprint is in
# SIGNING_KEY. Needs apt-ftparchive (apt-utils), rpm, rpmsign and
# createrepo_c.
set -euo pipefail
[ $# -eq 2 ] || { echo "usage: $0 PACKAGES_DIR SITE_DIR" >&2; exit 2; }
in="$(cd "$1" && pwd)"
out="$2"
: "${SIGNING_KEY:?SIGNING_KEY must be the fingerprint of the signing key}"
here="$(cd "$(dirname "$0")" && pwd)"
url="https://nassimus26.github.io/dovy-packages"

shopt -s nullglob
debs=("$in"/*.deb)
rpms=("$in"/*.rpm)
[ ${#debs[@]} -gt 0 ] || { echo "no .deb in $in" >&2; exit 1; }
[ ${#rpms[@]} -gt 0 ] || { echo "no .rpm in $in" >&2; exit 1; }

mkdir -p "$out"
gpg --batch --yes --export "$SIGNING_KEY" > "$out/dovy.gpg"
gpg --batch --yes --armor --export "$SIGNING_KEY" > "$out/dovy.asc"

# apt ---------------------------------------------------------------------
apt="$out/apt"
rm -rf "$apt"
mkdir -p "$apt/pool/main/d/dovy"
cp "${debs[@]}" "$apt/pool/main/d/dovy/"
(
    cd "$apt"
    for arch in amd64 arm64; do
        d="dists/stable/main/binary-$arch"
        mkdir -p "$d"
        apt-ftparchive --arch "$arch" packages pool > "$d/Packages"
        gzip -9nk "$d/Packages"
        xz -9k "$d/Packages"
        printf 'Archive: stable\nComponent: main\nOrigin: Dovy\nLabel: Dovy\nArchitecture: %s\n' "$arch" > "$d/Release"
    done
    apt-ftparchive \
        -o APT::FTPArchive::Release::Origin=Dovy \
        -o APT::FTPArchive::Release::Label=Dovy \
        -o APT::FTPArchive::Release::Suite=stable \
        -o APT::FTPArchive::Release::Codename=stable \
        -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
        -o APT::FTPArchive::Release::Components=main \
        -o APT::FTPArchive::Release::Description="Dovy programming language" \
        release dists/stable > dists/stable/Release.tmp
    mv dists/stable/Release.tmp dists/stable/Release
    gpg --batch --yes --local-user "$SIGNING_KEY" --digest-algo SHA512 --clearsign -o dists/stable/InRelease dists/stable/Release
    gpg --batch --yes --local-user "$SIGNING_KEY" --digest-algo SHA512 --armor --detach-sign -o dists/stable/Release.gpg dists/stable/Release
)
cat > "$apt/dovy.sources" <<SOURCES
Types: deb
URIs: $url/apt
Suites: stable
Components: main
Signed-By: /etc/apt/keyrings/dovy.gpg
SOURCES

# rpm ---------------------------------------------------------------------
rpm="$out/rpm"
rm -rf "$rpm"
mkdir -p "$rpm"
cp "${rpms[@]}" "$rpm/"
rpmsign --define "_gpg_name $SIGNING_KEY" --define "_gpg_digest_algo sha256" --addsign "$rpm"/*.rpm >/dev/null
createrepo_c --quiet --general-compress-type=gz "$rpm"
gpg --batch --yes --local-user "$SIGNING_KEY" --armor --detach-sign -o "$rpm/repodata/repomd.xml.asc" "$rpm/repodata/repomd.xml"
cat > "$rpm/dovy.repo" <<REPO
[dovy]
name=Dovy
baseurl=$url/rpm
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=$url/dovy.asc
REPO

# Check what was written: the signatures verify and every package is listed.
gpgv --keyring "$out/dovy.gpg" "$apt/dists/stable/InRelease" 2>/dev/null
gpgv --keyring "$out/dovy.gpg" "$apt/dists/stable/Release.gpg" "$apt/dists/stable/Release" 2>/dev/null
gpgv --keyring "$out/dovy.gpg" "$rpm/repodata/repomd.xml.asc" "$rpm/repodata/repomd.xml" 2>/dev/null
for f in "${debs[@]}"; do
    grep -q "pool/main/d/dovy/$(basename "$f")" "$apt"/dists/stable/main/binary-*/Packages || { echo "$(basename "$f") missing from Packages" >&2; exit 1; }
done
echo "apt: ${#debs[@]} packages, rpm: ${#rpms[@]} packages, signed by $SIGNING_KEY"
