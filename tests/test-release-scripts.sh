#!/bin/sh
# 配布物検査スクリプトの回帰テスト
set -eu

repo_dir=$(cd "$(dirname "${0}")/.." && pwd)
test_root=$(mktemp -d "${TMPDIR:-/tmp}/l71-release-test.XXXXXX")
source_dir="${test_root}/source"
build_files_dir="${test_root}/out"
images_dir="${build_files_dir}/images"
output_dir="${build_files_dir}/release"
minisign_bin="${MINISIGN_TEST_BIN:-minisign}"

printf 'test workspace: %s\n' "${test_root}"

# 模擬OpenWrtツリーの準備
mkdir -p "${source_dir}/target/linux/alpine/image"
mkdir -p "${source_dir}/dl"
mkdir -p "${source_dir}/package/boot/example/src/keys"
mkdir -p "${source_dir}/package/foo/testdata"
printf 'target\n' > "${source_dir}/target/linux/alpine/image/al21200.mk"
printf 'config\n' > "${source_dir}/.config"
printf 'feeds\n' > "${source_dir}/feeds.conf"
printf 'source archive\n' > "${source_dir}/dl/example.tar.gz"
printf '%s\n' \
    '-----BEGIN EC PRIVATE KEY-----' \
    'upstream test fixture' \
    '-----END EC PRIVATE KEY-----' \
    > "${source_dir}/package/boot/example/src/keys/test.pem"
printf 'upstream usign fixture\n' > "${source_dir}/package/foo/testdata/key-build.pub"

# 除外すべき生成鍵・バックアップ・ログの準備
printf 'generated private key fixture\n' > "${source_dir}/private-key.pem"
printf 'generated public key fixture\n' > "${source_dir}/public-key.pem"
printf 'generated uppercase key fixture\n' > "${source_dir}/PRIVATE-KEY.PEM"
printf 'rotated private key fixture\n' > "${source_dir}/private-key.pem.old"
printf 'generated usign private key fixture\n' > "${source_dir}/key-build"
printf 'generated usign public key fixture\n' > "${source_dir}/key-build.pub"
printf 'generated build log fixture\n' > "${source_dir}/build.log"
printf 'rotated build log fixture\n' > "${source_dir}/build.log.1"
printf 'rotated log fixture\n' > "${source_dir}/l71-serial.log~"

# 版の記録に使うGit履歴の準備
git -C "${source_dir}" init -q
git -C "${source_dir}" config user.name Test
git -C "${source_dir}" config user.email test@example.invalid
git -C "${source_dir}" add .
git -C "${source_dir}" commit -qm fixture

for feed in packages luci routing telephony video; do
    feed_dir="${source_dir}/feeds/${feed}"
    mkdir -p "${feed_dir}"
    printf '%s\n' "${feed}" > "${feed_dir}/Makefile"
    git -C "${feed_dir}" init -q
    git -C "${feed_dir}" config user.name Test
    git -C "${feed_dir}" config user.email test@example.invalid
    git -C "${feed_dir}" add .
    git -C "${feed_dir}" commit -qm fixture
done

# アーカイブへ同梱するビルド情報の準備
mkdir -p "${images_dir}" "${output_dir}"
for file in build.sh Dockerfile config.seed config.full feeds.conf README.md SOURCE.md NOTICE.md LICENSE; do
    printf '%s\n' "${file}" > "${build_files_dir}/${file}"
done
for file in config.buildinfo feeds.buildinfo version.buildinfo; do
    printf '%s\n' "${file}" > "${images_dir}/${file}"
done
printf '%s\n' '{"supported_devices":["checkpoint,l-71"]}' > "${images_dir}/profiles.json"

# ソースアーカイブ作成と秘密鍵除外の確認
SOURCE_DIR="${source_dir}" \
BUILD_FILES_DIR="${build_files_dir}" \
IMAGES_DIR="${images_dir}" \
OUTPUT_DIR="${output_dir}" \
RELEASE_ID=test-release \
    "${repo_dir}/scripts/create-source-archive.sh"

archive="${output_dir}/openwrt-l71-corresponding-source-test-release.tar.zst"
test -f "${archive}"
zstd -t "${archive}"
tar --zstd -tf "${archive}" > "${test_root}/archive-files.txt"

if grep -E -i '^\./([^/]+\.(pem|key|log)([.~_-][^/]*)?|key-build[^/]*)$' "${test_root}/archive-files.txt"; then
    printf '%s\n' 'FAIL: generated keys, backups, or logs entered the archive' >&2
    exit 1
fi
grep -F './package/boot/example/src/keys/test.pem' "${test_root}/archive-files.txt" >/dev/null
grep -F './package/foo/testdata/key-build.pub' "${test_root}/archive-files.txt" >/dev/null
grep -F './dl/example.tar.gz' "${test_root}/archive-files.txt" >/dev/null
grep -F './release-build-files/SOURCE_VERSIONS.txt' "${test_root}/archive-files.txt" >/dev/null
printf '%s\n' 'source archive key exclusion: OK'

# 名前に依存しない私有鍵は作成失敗となり、不合格物を残さないこと
printf '%s\n' \
    '-----BEGIN PRIVATE KEY-----' \
    'renamed private key fixture' \
    '-----END PRIVATE KEY-----' \
    > "${source_dir}/opaque.bin"
if SOURCE_DIR="${source_dir}" \
    BUILD_FILES_DIR="${build_files_dir}" \
    IMAGES_DIR="${images_dir}" \
    OUTPUT_DIR="${output_dir}" \
    RELEASE_ID=private-content \
    "${repo_dir}/scripts/create-source-archive.sh" >/dev/null 2>&1
then
    printf '%s\n' 'FAIL: renamed private key entered the source archive' >&2
    exit 1
fi
rejected_archive="${output_dir}/openwrt-l71-corresponding-source-private-content.tar.zst"
test ! -e "${rejected_archive}"
for leftover in "${output_dir}"/.source-archive.*; do
    if [ -e "${leftover}" ]; then
        printf 'FAIL: rejected temporary archive remains: %s\n' "${leftover}" >&2
        exit 1
    fi
done
rm -f "${source_dir}/opaque.bin"
printf '%s\n' 'private key content rejection and cleanup: OK'

# 完全な配布assetの準備
cd "${output_dir}"
cp "${images_dir}/config.buildinfo" "${images_dir}/feeds.buildinfo" .
cp "${images_dir}/version.buildinfo" "${images_dir}/profiles.json" .
printf 'manifest\n' > openwrt-alpine-al21200-checkpoint_l-71.manifest
printf 'imagebuilder fixture\n' | zstd -q -c > openwrt-imagebuilder-alpine-al21200.Linux-x86_64.tar.zst
printf 'sdk fixture\n' | zstd -q -c > openwrt-sdk-alpine-al21200_gcc-15.3.0_musl_eabi.Linux-x86_64.tar.zst
printf 'public key fingerprint fixture\n' > apk-public-key.sha256
cp "${repo_dir}/scripts/verify-release.sh" verify-release.sh

initramfs=openwrt-alpine-al21200-checkpoint_l-71-initramfs-kernel.bin
sysupgrade=openwrt-alpine-al21200-checkpoint_l-71-squashfs-sysupgrade.bin
python3 - "${initramfs}" <<'PY'
import struct
import sys
import zlib

payload = b"kernel fixture\n"
common = (0x27051956, 0, 0, len(payload), 0x8000, 0x8000,
          zlib.crc32(payload) & 0xffffffff, 5, 2, 2, 0, b"test")
header = struct.pack(">7I4B32s", *common)
header_crc = zlib.crc32(header) & 0xffffffff
header = struct.pack(">7I4B32s", common[0], header_crc, *common[2:])
with open(sys.argv[1], "wb") as image:
    image.write(header + payload)
PY
tar -cf "${sysupgrade}" -C "${source_dir}" .config

# チェックサムと署名のユーティリティ
write_checksums() {
    checksum_tmp="${test_root}/sha256sums.next"
    : > "${checksum_tmp}"
    for file in ./* ./.[!.]* ./..?*; do
        [ -f "${file}" ] || continue
        case "${file#./}" in
            sha256sums|sha256sums.minisig|minisign.pub)
                continue
                ;;
        esac
        sha256sum "${file}" >> "${checksum_tmp}"
    done
    mv "${checksum_tmp}" sha256sums
}

sign_checksums() {
    "${minisign_bin}" -S -W \
        -s "${test_root}/test-minisign.key" \
        -m sha256sums \
        -x sha256sums.minisig
}

expect_rejection() {
    rejection_label="${1}"
    if MINISIGN_BIN="${minisign_bin}" "${repo_dir}/scripts/verify-release.sh" \
        > "${test_root}/verify-last.log" 2>&1
    then
        printf 'FAIL: %s was accepted\n' "${rejection_label}" >&2
        exit 1
    fi
    printf '%s: rejection OK\n' "${rejection_label}"
}

# 片方を欠いたチェックサムは拒否されること
sha256sum "${initramfs}" > sha256sums
expect_rejection 'incomplete checksum coverage'

# 完全な配布物の署名と検証
write_checksums
"${minisign_bin}" -G -W \
    -p "${test_root}/test-minisign.pub" \
    -s "${test_root}/test-minisign.key"
sign_checksums
cp "${test_root}/test-minisign.pub" minisign.pub
MINISIGN_BIN="${minisign_bin}" "${repo_dir}/scripts/verify-release.sh"

# ドットファイルの未収録も拒否されること
printf 'hidden asset\n' > .hidden-asset
expect_rejection 'unlisted dotfile asset'
write_checksums
sign_checksums
MINISIGN_BIN="${minisign_bin}" "${repo_dir}/scripts/verify-release.sh"

# 必須assetが無ければ、整合した署名とハッシュでも拒否されること
mv "${archive}" "${test_root}/saved-source.tar.zst"
write_checksums
sign_checksums
expect_rejection 'missing corresponding source'
mv "${test_root}/saved-source.tar.zst" "${archive}"
write_checksums
sign_checksums

mv profiles.json "${test_root}/saved-profiles.json"
write_checksums
sign_checksums
expect_rejection 'missing profiles.json'
mv "${test_root}/saved-profiles.json" profiles.json
write_checksums
sign_checksums

mv "${initramfs}" "${test_root}/saved-initramfs.bin"
write_checksums
sign_checksums
expect_rejection 'missing initramfs image'
mv "${test_root}/saved-initramfs.bin" "${initramfs}"
write_checksums
sign_checksums

# 署名・ハッシュ済みでも秘密鍵やログのassetは拒否されること
printf '%s\n' \
    '-----BEGIN PRIVATE KEY-----' \
    'secret asset fixture' \
    '-----END PRIVATE KEY-----' \
    > private-key.pem.old
write_checksums
sign_checksums
expect_rejection 'checksummed private key backup asset'
rm -f private-key.pem.old

printf '%s\n' \
    '-----BEGIN PRIVATE KEY-----' \
    'renamed secret asset fixture' \
    '-----END PRIVATE KEY-----' \
    > opaque.bin
write_checksums
sign_checksums
expect_rejection 'renamed private key asset'
rm -f opaque.bin

printf 'rotated log asset\n' > build.log.1
write_checksums
sign_checksums
expect_rejection 'rotated log asset'
rm -f build.log.1

# 最終状態は全検査を通ること
write_checksums
sign_checksums
MINISIGN_BIN="${minisign_bin}" "${repo_dir}/scripts/verify-release.sh"
printf '%s\n' 'all release script tests: OK'
