#!/bin/bash
# Downloads the .deb and .rpm files of the newest releases of nassimus26/dovy
# and checks them against each release's SHA256SUMS.
#
#   scripts/fetch-packages.sh OUTDIR [TAG]
#
# Keeps the KEEP newest published releases (default 3) that carry Linux
# packages, so `apt install dovy=VERSION` can go back a few versions. With
# TAG, the newest kept release is TAG. Prints the newest tag on stdout, or
# nothing when no release has Linux packages yet.
# Needs gh (GH_TOKEN) and jq.
set -euo pipefail
[ $# -ge 1 ] || { echo "usage: $0 OUTDIR [TAG]" >&2; exit 2; }
out="$1" wanted="${2:-}" keep="${KEEP:-3}"
mkdir -p "$out"

releases="$(gh api 'repos/nassimus26/dovy/releases?per_page=50' --jq '
  [ .[] | select(.draft == false and .prerelease == false)
        | select([.assets[].name | test("^dovy_.*\\.deb$")] | any)
        | .tag_name ] | .[]')"
if [ -n "$wanted" ]; then
    releases="$(printf '%s\n' "$releases" | sed -n "/^$(printf '%s' "$wanted" | sed 's/[.]/\\./g')\$/,\$p")"
    [ -n "$releases" ] || { echo "$wanted is not a published release with Linux packages" >&2; exit 1; }
fi
releases="$(printf '%s\n' "$releases" | head -n "$keep")"
if [ -z "$releases" ]; then
    echo "no published release carries Linux packages yet" >&2
    exit 0
fi

for tag in $releases; do
    dir="$(mktemp -d)"
    gh release download "$tag" --repo nassimus26/dovy --dir "$dir" \
        --pattern 'dovy_*.deb' --pattern 'dovy-*.rpm' --pattern SHA256SUMS >&2
    n_deb=$(ls "$dir"/*.deb | wc -l) n_rpm=$(ls "$dir"/*.rpm | wc -l)
    if [ "$n_deb" -ne 2 ] || [ "$n_rpm" -ne 2 ]; then
        echo "$tag has $n_deb .deb and $n_rpm .rpm files, expected 2 of each (are its builds still running?)" >&2
        exit 1
    fi
    for f in "$dir"/*.deb "$dir"/*.rpm; do
        grep -q " \*\?$(basename "$f")\$" "$dir/SHA256SUMS" || { echo "$tag: SHA256SUMS does not list $(basename "$f")" >&2; exit 1; }
    done
    (cd "$dir" && sha256sum -c --ignore-missing --quiet SHA256SUMS) >&2
    mv "$dir"/*.deb "$dir"/*.rpm "$out/"
    rm -rf "$dir"
    echo "$tag: packages checked" >&2
done
printf '%s\n' "$releases" | head -n 1
