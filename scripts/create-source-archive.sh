#!/bin/sh
# OpenWrtの対応ソースを秘密鍵を除いて保存
set -eu

source_dir="${SOURCE_DIR:-/home/builder/openwrt}"
build_files_dir="${BUILD_FILES_DIR:-/out}"
images_dir="${IMAGES_DIR:-${build_files_dir}/images}"
output_dir="${OUTPUT_DIR:-${build_files_dir}/release}"
release_id="${RELEASE_ID:?RELEASE_ID must be set (for example snapshot-2e24477-r2)}"
metadata_tmp=""
archive_tmp=""
list_file=""
root_contents=""

cleanup() {
    if [ -n "${archive_tmp}" ]; then
        rm -f "${archive_tmp}"
    fi
    if [ -n "${metadata_tmp}" ] && [ -d "${metadata_tmp}" ]; then
        rm -f "${metadata_tmp}/release-build-files/"*
        rm -f "${list_file}" "${root_contents}"
        rmdir "${metadata_tmp}/release-build-files" "${metadata_tmp}" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

case "${release_id}" in
    *[!A-Za-z0-9._-]*)
        printf 'ERROR: RELEASE_ID contains unsupported characters\n' >&2
        exit 1
        ;;
esac

archive="${output_dir}/openwrt-l71-corresponding-source-${release_id}.tar.zst"
mkdir -p "${output_dir}"
if [ -e "${archive}" ]; then
    printf 'ERROR: archive already exists: %s\n' "${archive}" >&2
    exit 1
fi

# 必須ソースの確認
for path in \
    target/linux/alpine/image/al21200.mk \
    .config \
    feeds.conf \
    dl
do
    if [ ! -e "${source_dir}/${path}" ]; then
        printf 'ERROR: required source path is missing: %s\n' "${source_dir}/${path}" >&2
        exit 1
    fi
done

metadata_tmp=$(mktemp -d "${TMPDIR:-/tmp}/l71-source-metadata.XXXXXX")
metadata_dir="${metadata_tmp}/release-build-files"
list_file="${metadata_tmp}/archive-files.txt"
root_contents="${metadata_tmp}/root-contents.txt"
archive_tmp=$(mktemp "${output_dir}/.source-archive.XXXXXX")

# 以前の同梱物との重複を防止
if [ -e "${source_dir}/release-build-files" ]; then
    printf 'ERROR: move aside stale %s before archiving\n' "${source_dir}/release-build-files" >&2
    exit 1
fi
mkdir "${metadata_dir}"

# 再現に必要なビルド情報の収集
for file in build.sh Dockerfile config.seed config.full feeds.conf README.md SOURCE.md NOTICE.md LICENSE; do
    cp "${build_files_dir}/${file}" "${metadata_dir}/${file}"
done
for file in config.buildinfo feeds.buildinfo version.buildinfo profiles.json; do
    cp "${images_dir}/${file}" "${metadata_dir}/${file}"
done

# 実際に使用したコミットの記録
{
    printf 'OpenWrt: '
    git -C "${source_dir}" rev-parse HEAD
    for feed in packages luci routing telephony video; do
        printf '%s: ' "${feed}"
        git -C "${source_dir}/feeds/${feed}" rev-parse HEAD
    done
} > "${metadata_dir}/SOURCE_VERSIONS.txt"

# ツリー直下の生成鍵・バックアップ・ログだけを除外
if ! tar --zstd \
    --exclude-vcs \
    --ignore-case \
    --no-wildcards-match-slash \
    --exclude='./build_dir' \
    --exclude='./staging_dir' \
    --exclude='./bin' \
    --exclude='./tmp' \
    --exclude='./logs' \
    --exclude='./*.pem*' \
    --exclude='./*.key*' \
    --exclude='./key-build*' \
    --exclude='./*.log*' \
    -C "${source_dir}" \
    -cf "${archive_tmp}" \
    . -C "${metadata_tmp}" ./release-build-files
then
    printf 'ERROR: source archive creation failed\n' >&2
    exit 1
fi

zstd -t "${archive_tmp}"
tar --zstd -tf "${archive_tmp}" > "${list_file}"

# 必須内容の確認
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
        printf 'ERROR: required archive entry is missing: %s\n' "${path}" >&2
        exit 1
    fi
done

# ツリー直下の鍵・ログ名を大小文字とバックアップ suffix まで拒否
if grep -E -i '^\./([^/]+\.(pem|key|log)([.~_-][^/]*)?|key-build[^/]*)$' "${list_file}"
then
    printf 'ERROR: generated key, key backup, or local log found in source archive\n' >&2
    exit 1
fi

# ファイル名を変更したPEM私有鍵を内容から検出
if ! tar --zstd --extract --to-stdout --file="${archive_tmp}" \
    --no-recursion --no-wildcards-match-slash --wildcards './*' > "${root_contents}"
then
    printf 'ERROR: failed to inspect top-level archive files\n' >&2
    exit 1
fi
if grep -E -i -- '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' "${root_contents}" >/dev/null
then
    printf 'ERROR: PEM private key content found in top-level source files\n' >&2
    exit 1
fi

# 全ゲート通過後にのみ正式なasset名へ移動
chmod 0644 "${archive_tmp}"
mv "${archive_tmp}" "${archive}"
archive_tmp=""

printf 'source archive verification: OK\n'
sha256sum "${archive}"
