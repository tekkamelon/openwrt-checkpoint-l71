#!/bin/sh
# 署名・チェックサム・必須asset・ソースアーカイブの一括検査
set -eu

release_dir="${1:-.}"
minisign_bin="${MINISIGN_BIN:-minisign}"
check_tmp=""
list_file=""
root_contents=""

cleanup() {
    if [ -n "${check_tmp}" ] && [ -d "${check_tmp}" ]; then
        rm -f "${check_tmp}/actual" "${check_tmp}/hashed" "${list_file}" "${root_contents}"
        rmdir "${check_tmp}" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

cd "${release_dir}"
if [ ! -f sha256sums ]; then
    printf 'ERROR: sha256sums is missing\n' >&2
    exit 1
fi

check_tmp=$(mktemp -d "${TMPDIR:-/tmp}/l71-release-check.XXXXXX")
list_file="${check_tmp}/source-files.txt"
root_contents="${check_tmp}/root-contents.txt"
: > "${check_tmp}/actual"

# ドットファイルを含むassetを列挙し、秘密鍵とログを拒否
for file in ./* ./.[!.]* ./..?*; do
    [ -f "${file}" ] || continue
    name="${file#./}"
    case "${name}" in
        sha256sums|sha256sums.minisig|minisign.pub)
            continue
            ;;
    esac
    lower_name=$(printf '%s' "${name}" | tr '[:upper:]' '[:lower:]')
    case "${lower_name}" in
        *.pem|*.pem[.~_-]*|*.key|*.key[.~_-]*|*.log|*.log[.~_-]*|key-build*)
            printf 'ERROR: forbidden key or log asset: %s\n' "${name}" >&2
            exit 1
            ;;
    esac
    if grep -E -i -m 1 -- '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' "${file}" >/dev/null 2>&1
    then
        printf 'ERROR: PEM private key content found in asset: %s\n' "${name}" >&2
        exit 1
    fi
    printf '%s\n' "${name}" >> "${check_tmp}/actual"
done
sort -o "${check_tmp}/actual" "${check_tmp}/actual"

awk '{name=$2; sub(/^\*/, "", name); sub(/^\.\//, "", name); print name}' sha256sums |
    sort > "${check_tmp}/hashed"

if uniq -d "${check_tmp}/hashed" | grep .; then
    printf 'ERROR: duplicate entries found in sha256sums\n' >&2
    exit 1
fi
if ! diff -u "${check_tmp}/hashed" "${check_tmp}/actual"; then
    printf 'ERROR: asset list and sha256sums coverage differ\n' >&2
    exit 1
fi

sha256sum -c sha256sums

# 配布者署名を必須として確認
for file in sha256sums.minisig minisign.pub; do
    if [ ! -f "${file}" ]; then
        printf 'ERROR: required signature file is missing: %s\n' "${file}" >&2
        exit 1
    fi
done
"${minisign_bin}" -Vm sha256sums -p minisign.pub

# 必須メタデータの確認
for file in \
    config.buildinfo \
    feeds.buildinfo \
    version.buildinfo \
    profiles.json \
    openwrt-alpine-al21200-checkpoint_l-71.manifest \
    apk-public-key.sha256 \
    verify-release.sh
do
    if [ ! -f "${file}" ]; then
        printf 'ERROR: required release asset is missing: %s\n' "${file}" >&2
        exit 1
    fi
done
grep -F '"supported_devices":["checkpoint,l-71"]' profiles.json >/dev/null

# 対応ソースは厳密に1件とし、鍵混入を再検査
source_count=0
for archive in ./*corresponding-source*.tar.zst; do
    [ -f "${archive}" ] || continue
    source_count=$((source_count + 1))
    zstd -t "${archive}"
    tar --zstd -tf "${archive}" > "${list_file}"
    for path in \
        ./target/linux/alpine/image/al21200.mk \
        ./feeds.conf \
        ./.config \
        ./dl/ \
        ./release-build-files/build.sh \
        ./release-build-files/config.full \
        ./release-build-files/SOURCE_VERSIONS.txt
    do
        if ! grep -F "${path}" "${list_file}" >/dev/null; then
            printf 'ERROR: required source entry is missing from %s: %s\n' "${archive}" "${path}" >&2
            exit 1
        fi
    done
    if grep -E -i '^\./([^/]+\.(pem|key|log)([.~_-][^/]*)?|key-build[^/]*)$' "${list_file}"
    then
        printf 'ERROR: generated key, key backup, or local log found in %s\n' "${archive}" >&2
        exit 1
    fi
    if ! tar --zstd --extract --to-stdout --file="${archive}" \
        --no-recursion --no-wildcards-match-slash --wildcards './*' > "${root_contents}"
    then
        printf 'ERROR: failed to inspect top-level files in %s\n' "${archive}" >&2
        exit 1
    fi
    if grep -E -i -- '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' "${root_contents}" >/dev/null
    then
        printf 'ERROR: PEM private key content found in top-level files in %s\n' "${archive}" >&2
        exit 1
    fi
done
if [ "${source_count}" -ne 1 ]; then
    printf 'ERROR: exactly one corresponding-source archive is required (found %s)\n' "${source_count}" >&2
    exit 1
fi

# イメージとツールアーカイブの必須数・形式を確認
initramfs_count=0
for image in ./*-initramfs-kernel.bin; do
    [ -f "${image}" ] || continue
    initramfs_count=$((initramfs_count + 1))
    file -b "${image}" | grep -F 'u-boot legacy uImage' >/dev/null
done
if [ "${initramfs_count}" -ne 1 ]; then
    printf 'ERROR: exactly one initramfs image is required (found %s)\n' "${initramfs_count}" >&2
    exit 1
fi

sysupgrade_count=0
for image in ./*-squashfs-sysupgrade.bin; do
    [ -f "${image}" ] || continue
    sysupgrade_count=$((sysupgrade_count + 1))
    file -b "${image}" | grep -F 'POSIX tar archive' >/dev/null
done
if [ "${sysupgrade_count}" -ne 1 ]; then
    printf 'ERROR: exactly one sysupgrade image is required (found %s)\n' "${sysupgrade_count}" >&2
    exit 1
fi

imagebuilder_count=0
for archive in ./openwrt-imagebuilder-*.tar.zst; do
    [ -f "${archive}" ] || continue
    imagebuilder_count=$((imagebuilder_count + 1))
    zstd -t "${archive}"
done
if [ "${imagebuilder_count}" -ne 1 ]; then
    printf 'ERROR: exactly one ImageBuilder archive is required (found %s)\n' "${imagebuilder_count}" >&2
    exit 1
fi

sdk_count=0
for archive in ./openwrt-sdk-*.tar.zst; do
    [ -f "${archive}" ] || continue
    sdk_count=$((sdk_count + 1))
    zstd -t "${archive}"
done
if [ "${sdk_count}" -ne 1 ]; then
    printf 'ERROR: exactly one SDK archive is required (found %s)\n' "${sdk_count}" >&2
    exit 1
fi

printf 'release verification: OK (%s hashed assets)\n' "$(wc -l < "${check_tmp}/hashed")"
