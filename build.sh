#!/bin/sh
# Build an unofficial OpenWrt image for Check Point L-71 inside Docker.
set -eu

OUT=/out
SHA=${SHA:-2e24477a80ae9781f0137de0ff6a5dece9d50ce6}
REPO=${REPO:-https://github.com/sanderpqr/openwrt.git}
BRANCH=${BRANCH:-checkpoint-l71}
JOBS=${JOBS:-4}

cd /home/builder/openwrt

exec > "$OUT/build.log" 2>&1
echo "=== build start $(date -Iseconds) ==="
echo "SHA=$SHA  JOBS=$JOBS  BRANCH=$BRANCH"
echo "REPO=$REPO"
echo "HOST=$(uname -a)"
echo

# Keep an earlier output directory untouched. Move it aside before rebuilding.
if [ -e "$OUT/images" ]; then
    echo "ERROR: $OUT/images already exists; move it aside before building." >&2
    exit 1
fi

# Fetch the branch, then check out the recorded commit. If the branch has
# moved and the commit is no longer reachable, use a preserved source mirror.
if [ ! -d .git ]; then
    git init -q
    git remote add origin "$REPO"
fi
if ! git cat-file -e "$SHA^{commit}" 2>/dev/null; then
    echo "--- fetching $BRANCH ---"
    git fetch -q --depth 1 origin "$BRANCH"
fi
if ! git cat-file -e "$SHA^{commit}" 2>/dev/null; then
    echo "ERROR: requested commit $SHA is not available from $REPO." >&2
    echo "Preserve the commit in a mirror and set REPO/BRANCH accordingly." >&2
    exit 1
fi
git checkout -q -f "$SHA"
echo "--- source ---"
git log -1 --format='HEAD=%H%nDATE=%cI%nSUBJECT=%s'
test -f target/linux/alpine/image/al21200.mk
echo

# Pin every feed to the revision recorded for the release.
echo "--- feeds update -a ---"
cp "$OUT/feeds.conf" feeds.conf
./scripts/feeds update -a
echo "--- feeds install -a ---"
./scripts/feeds install -a
echo

cp "$OUT/config.seed" .config
make defconfig
cp .config "$OUT/config.full"

# Kconfig silently drops unknown symbols; fail before starting a long build.
MISSING=
for sym in \
    CONFIG_TARGET_alpine=y \
    CONFIG_TARGET_alpine_al21200=y \
    CONFIG_TARGET_alpine_al21200_DEVICE_checkpoint_l-71=y \
    CONFIG_TARGET_ROOTFS_INITRAMFS=y \
    CONFIG_TARGET_ROOTFS_SQUASHFS=y \
    CONFIG_PACKAGE_luci=y \
    CONFIG_PACKAGE_luci-ssl=y \
    CONFIG_SDK=y \
    CONFIG_IB=y
do
    if ! grep -qx "$sym" .config; then
        echo "MISSING in .config: $sym"
        MISSING=1
    fi
done
if [ -n "$MISSING" ]; then
    grep -E '^CONFIG_(TARGET_|SDK|IB|PACKAGE_luci)' .config || true
    exit 1
fi
echo "--- effective config (TARGET/SDK/IB/LuCI) ---"
grep -E '^CONFIG_(TARGET_|SDK|IB|PACKAGE_luci)' .config
echo

echo "=== make -j$JOBS ==="
make -j"$JOBS"
echo

echo "=== collect artifacts ==="
mkdir -p "$OUT/images"
BIN=bin/targets/alpine/al21200
test -d "$BIN"
cp -R "$BIN/." "$OUT/images/"

test -f "$OUT/images/profiles.json"
grep -F "\"git_commit\":\"$SHA\"" "$OUT/images/profiles.json" >/dev/null

echo "--- images/ ---"
ls -lh "$OUT/images/"
echo "--- sha256 verify ---"
(
    cd "$OUT/images"
    sha256sum -c sha256sums
)
echo "--- uImage / sysupgrade types ---"
for f in "$OUT/images"/*checkpoint_l-71*.bin; do
    [ -f "$f" ] || continue
    printf '%s : ' "$(basename "$f")"
    file -b "$f"
done
echo
echo "=== build done $(date -Iseconds) ==="
