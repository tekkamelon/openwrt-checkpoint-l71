#!/bin/sh
# ビルド時の漏洩鍵チェックの単体テスト
set -eu

repo_dir=$(cd "$(dirname "${0}")/.." && pwd)
test_root=$(mktemp -d "${TMPDIR:-/tmp}/l71-key-guard-test.XXXXXX")
known_compromised_hash=14cf709ada9d0a4b7ee4850e35a76491e13ca3e70293144cf7b7d4bed32dca74

# 本番スクリプトの漏洩値が固定代入であることを確認
production_hash=$(awk -F= '/^COMPROMISED_APK_PUBLIC_SHA256=/{print $2}' "${repo_dir}/build.sh")
if [ "${production_hash}" != "${known_compromised_hash}" ]; then
    printf '%s\n' 'FAIL: production compromised-key digest is not fixed to the disclosed value' >&2
    exit 1
fi

# テスト側だけ比較値を変更できるようにして、実EC鍵で拒否条件を検証
COMPROMISED_APK_PUBLIC_SHA256="${known_compromised_hash}"
export COMPROMISED_APK_PUBLIC_SHA256

# build.sh内の実関数を読み込み
awk '/^check_apk_key\(\)/,/^}/' "${repo_dir}/build.sh" > "${test_root}/key-guard.sh"
# shellcheck source=/dev/null
. "${test_root}/key-guard.sh"

# 実際のEC鍵ペアの生成
make_key_pair() {
    pair_dir="${1}"
    mkdir "${pair_dir}"
    openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 \
        -out "${pair_dir}/private-key.pem" 2>/dev/null
    openssl pkey -in "${pair_dir}/private-key.pem" -pubout \
        -out "${pair_dir}/public-key.pem" 2>/dev/null
}

# 鍵が無いクリーンなツリーは通ること
mkdir "${test_root}/clean"
(
    cd "${test_root}/clean"
    check_apk_key
)

# 実公開鍵のSHA-256を漏洩値へ設定した一致ペアは拒否されること
make_key_pair "${test_root}/compromised"
compromised_line=$(sha256sum "${test_root}/compromised/public-key.pem")
COMPROMISED_APK_PUBLIC_SHA256="${compromised_line%% *}"
if (
    cd "${test_root}/compromised"
    check_apk_key
); then
    printf '%s\n' 'FAIL: compromised key pair was accepted' >&2
    exit 1
fi
COMPROMISED_APK_PUBLIC_SHA256="${known_compromised_hash}"

# 漏洩鍵と異なる一致ペアは通ること
make_key_pair "${test_root}/fresh"
(
    cd "${test_root}/fresh"
    check_apk_key
)

# 私有鍵と公開鍵が不一致のペアは拒否されること
make_key_pair "${test_root}/mismatch"
make_key_pair "${test_root}/other"
cp "${test_root}/other/public-key.pem" "${test_root}/mismatch/public-key.pem"
if (
    cd "${test_root}/mismatch"
    check_apk_key
); then
    printf '%s\n' 'FAIL: mismatched key pair was accepted' >&2
    exit 1
fi

# 片方だけの鍵は拒否されること
mkdir "${test_root}/incomplete"
cp "${test_root}/fresh/public-key.pem" "${test_root}/incomplete/public-key.pem"
if (
    cd "${test_root}/incomplete"
    check_apk_key
); then
    printf '%s\n' 'FAIL: incomplete key pair was accepted' >&2
    exit 1
fi

# 公開鍵のハッシュ計算失敗は拒否されること
make_key_pair "${test_root}/unreadable"
chmod 000 "${test_root}/unreadable/public-key.pem"
if (
    cd "${test_root}/unreadable"
    check_apk_key
); then
    printf '%s\n' 'FAIL: public key hashing failure was accepted' >&2
    exit 1
fi
chmod 600 "${test_root}/unreadable/public-key.pem"

printf '%s\n' 'build key guard tests: OK'
