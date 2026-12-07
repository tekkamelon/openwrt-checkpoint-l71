# 公開手順

**結論**: 公開対象を再検証し、対応ソースを準備してから、`develop`のPRを`main`へマージします。その後、署名付きのDraft / Pre-releaseを作り、全assetを検証してから公開します。対応ソースが未準備の間は、ビルド手順のリポジトリだけを公開し、バイナリReleaseは公開しません。

| 手順 | 作業 |
| :--- | :--- |
| 1〜3 | 成果物の再ビルドと検証 |
| 4 | 対応ソースとライセンスの確認 |
| 5 | 公開対象の最終確認 |
| 6 | GitHubリポジトリとPR |
| 7〜9 | 署名、Draft Release、検証 |
| 10 | 公開と公開後確認 |

## 準備

```sh
export WORK=/path/to/openwrt-checkpoint-l71
export OWNER_REPO=owner/openwrt-checkpoint-l71
export TAG=snapshot-2e24477
export VERIFY="$WORK/release-download-check"
cd "$WORK"
```

必要なもの：

- Git、GitHub CLI `gh`
- GitHubへの認証済みの`gh auth login`
- Dockerによる再ビルド環境
- バイナリに署名する場合はminisign

## 1. 公開範囲を確認する

リポジトリへコミットするのは、以下のテキストファイルだけです。

```text
.gitattributes
.gitignore
Dockerfile
LICENSE
NOTICE.md
PUBLISHING.md
README.md
RELEASE_NOTES.md
SOURCE.md
build.sh
config.seed
feeds.conf
```

`release/`にはGitHub Releasesへアップロードするバイナリを置き、`.gitignore`でGit管理から外します。ビルドログ、シリアルログ、実験用ネットワーク設定、その他の作業記録は含めません。

期待するRelease asset：

- initramfsイメージ
- squashfs-sysupgradeイメージ
- manifest
- `profiles.json`
- `config.buildinfo`、`feeds.buildinfo`、`version.buildinfo`
- ImageBuilderとSDK
- 上記すべてを対象にした`sha256sums`

## 2. クリーンな環境で再ビルドする

公開用の`build.sh`や`Dockerfile`を変更した場合は、既存イメージをそのまま流用せず、READMEの手順で再ビルドします。

```sh
cd "$WORK"
# 既存のビルドキャッシュを引き継がない、未使用のボリューム名を指定する。
export SRC_VOLUME=l71-release-src
export CCACHE_VOLUME=l71-release-ccache

docker build \
  --build-arg UID="$(id -u)" \
  --build-arg GID="$(id -g)" \
  -t l71-openwrt-build:1 -f Dockerfile .

docker volume create "$SRC_VOLUME"
docker volume create "$CCACHE_VOLUME"

docker run -d --name l71-build \
  -v "$SRC_VOLUME:/home/builder/openwrt" \
  -v "$CCACHE_VOLUME:/home/builder/.ccache" \
  -v "$WORK:/out" \
  l71-openwrt-build:1 sleep infinity

docker exec -d l71-build /bin/sh /out/build.sh
```

同名ボリュームが既にある場合は、別の未使用名へ変更します。以前のボリュームを削除する必要はありません。

ログを確認し、`=== build done`で終わること、エラーで停止していないことを確認します。

```sh
tail -40 "$WORK/build.log"
```

以前の`images/`または`release/`がある場合は、上書きや削除をせず、衝突しない名前へ移動してから作業します。

## 3. Release assetを作り直して検証する

新しい`images/`を使ってassetを更新する場合は、まず以前の`release/`を別名へ移動し、新しい空きディレクトリを作ります。

```sh
cd "$WORK"
mv release release.before-publication
mkdir release
cp images/*.buildinfo release/
cp images/*.bin release/
cp images/*.manifest release/
cp images/profiles.json release/
cp images/*.tar.zst release/
```

全assetのハッシュを新規作成し、独立して再検証します。

```sh
cd "$WORK/release"
sha256sum ./*.buildinfo ./*.bin ./*.manifest ./profiles.json ./*.tar.zst > sha256sums
sha256sum -c sha256sums
file *-initramfs-kernel.bin
file *-squashfs-sysupgrade.bin
```

期待値：

- 全ファイルが`OK`
- initramfsがU-Boot legacy uImage / ARM / Linux
- sysupgradeがPOSIX tar archive
- `profiles.json`の`git_commit`が固定コミットと一致
- `supported_devices`が`checkpoint,l-71`
- manifestに`luci`、`luci-ssl`、`firewall4`、`uboot-envtools`がある

可能であれば、同じReleaseのinitramfsとsysupgradeを使って実機導入を確認します。確認した機種、ソースSHA、起動、各ポート、sysupgrade、未確認項目をRelease Notesへ簡潔に記録します。未実施の項目を「検証済み」と書かないでください。

## 4. 対応ソースとライセンスを準備する

バイナリを公開する前に、少なくとも以下を保存し、配布場所を決めます。

- OpenWrt本体の固定コミット
- `feeds.conf`に記録した全feedsの固定コミット
- ビルドに使用したパッケージの上流ソースアーカイブ（`dl/`相当）
- `Dockerfile`、`build.sh`、`config.seed`、`feeds.conf`
- 再ビルド手順
- 各ソフトウェアの著作権表示とライセンス

確実な方法は、ビルドに必要なソースを含むアーカイブを作成し、バイナリと同じRelease、またはReleaseから明示的に辿れる場所で提供することです。PRブランチへのリンクだけでは、将来のforce-pushで対応ソースを失う可能性があります。

GitHubが自動生成する`Source code (zip)`には、このリポジトリのファイルだけが含まれます。OpenWrt本体、feeds、各パッケージのソースを含まないため、ファーム全体の対応ソース提供の代わりにはしません。

`RELEASE_NOTES.md`に対応ソースの取得先を追記します。**この手順が完了しない場合は、バイナリReleaseを公開しないでください。** リポジトリのビルド手順だけの公開と、バイナリの配布は分けて判断します。

## 5. 秘匿情報と公開対象を最終確認する

```sh
cd "$WORK"
grep -RInI \
  --exclude-dir='release*' \
  --exclude-dir=.git \
  -E '(BEGIN [A-Z ]*[P]RIVATE KEY|[a]pi[_-]?key|[a]ccess[_-]?token|192\.168\.(10|99)\.)' \
  . || true

grep -RInI \
  --exclude-dir='release*' \
  --exclude-dir=.git \
  -E '([/]mnt/|[/]media/|[/]srv/)' \
  . || true
```

一致した内容を機械的に消すのではなく、公開に必要な値かを個別に確認します。READMEの`owner/openwrt-checkpoint-l71`などの例は、実際の公開先と公開者の表記へ置き換えます。

Releaseのファイル名を確認し、ログや作業用アーカイブが混入していないことを確認します。

## 6. GitHubリポジトリとPRを作る

新規リポジトリとして公開する例です。実装作業は`develop`、公開の確定は`main`へのPRで行います。

```sh
cd "$WORK"
git init -b main
git commit --allow-empty -m "chore: initialize repository"
git switch -c develop
git add .
git status --short
git commit -m "feat: add L-71 build and release documentation"

gh repo create "$OWNER_REPO" \
  --public \
  --description "Unofficial OpenWrt build for Check Point L-71"

git remote add origin "https://github.com/$OWNER_REPO.git"
git push -u origin main develop
gh repo edit "$OWNER_REPO" --default-branch main

gh pr create \
  --repo "$OWNER_REPO" \
  --base main \
  --head develop \
  --title "Add L-71 build and release documentation" \
  --body "Add the pinned Docker build, installation guide, source revisions, and publication checklist."
```

PRでは、少なくとも以下を確認してからマージします。

- ビルド手順が別環境でも実行できる
- 配布対象外のログや設定が履歴に残っていない
- READMEの対象機種がL-71であり、L-71Wと混同していない
- `SOURCE.md`のコミットが`profiles.json`と一致する
- 対応ソースの提供先がRelease Notesから分かる

マージ後、公開対象の`main`へタグを付けます。

```sh
cd "$WORK"
git switch main
git pull --ff-only origin main
git tag -a "$TAG" -m "Unofficial L-71 snapshot build"
git push origin "$TAG"
```

## 7. チェックサムへ署名する

minisignを使う例です。秘密鍵はリポジトリやReleaseへ含めません。

```sh
export MINISIGN_PUB=/path/to/minisign.pub
cd "$WORK/release"
minisign -Sm sha256sums
cp "$MINISIGN_PUB" minisign.pub
minisign -Vm sha256sums -p minisign.pub
sha256sum -c sha256sums
```

署名を省略する場合でも`sha256sums`は必須です。ただし、チェックサムだけでは配布者の認証にはならないため、署名を推奨します。

## 8. Draft / Pre-releaseを作る

対応ソースの取得先と実機検証結果を`RELEASE_NOTES.md`へ記入してから実行します。

```sh
cd "$WORK"
gh release create "$TAG" \
  --repo "$OWNER_REPO" \
  --draft \
  --prerelease \
  --title "Unofficial OpenWrt SNAPSHOT for Check Point L-71" \
  --notes-file RELEASE_NOTES.md

gh release upload "$TAG" \
  --repo "$OWNER_REPO" \
  release/*
```

対応ソースのアーカイブを同じReleaseで提供する場合は、**Draft作成前に**`release/`へ加え、手順3と同じ方法で`sha256sums`を再生成して署名します。既にassetをアップロードした後で差し替える場合は、`gh release upload --clobber`でDraftへ再アップロードし、手順9をやり直します。

リポジトリ設定で**Immutable releases**を有効にします。Draftの間に全assetを添付し、公開後のタグ移動やasset差し替えを防ぎます。

## 9. Draftのassetを検証する

```sh
cd "$WORK"
gh release view "$TAG" \
  --repo "$OWNER_REPO" \
  --json tagName,isDraft,isPrerelease,assets

mkdir "$VERIFY"
gh release download "$TAG" --repo "$OWNER_REPO" --dir "$VERIFY"
cd "$VERIFY"
minisign -Vm sha256sums -p minisign.pub
sha256sum -c sha256sums
```

以下を満たさない場合は公開せず、Draftを修正します。

- 必要なassetがすべて存在する
- 余計なログや作業ファイルが存在しない
- 署名とハッシュが通る
- initramfsとsysupgradeが同じソース版である
- 対応ソースを実際にダウンロードできる

## 10. 公開し、公開後の状態を確認する

GitHubのReleaseページでDraftを公開します。Pre-release指定は維持します。

公開後に読み戻して確認します。

```sh
cd "$WORK"
gh release view "$TAG" \
  --repo "$OWNER_REPO" \
  --json tagName,isDraft,isPrerelease,assets,url

gh release verify "$TAG" --repo "$OWNER_REPO"
gh release verify-asset "$TAG" \
  "$VERIFY/openwrt-alpine-al21200-checkpoint_l-71-squashfs-sysupgrade.bin" \
  --repo "$OWNER_REPO"
```

`gh release verify`はImmutable releaseであること、`verify-asset`はローカルファイルがRelease assetと一致することの確認です。最後に、公開ページの案内どおりに初回導入ファイルを取得できることを確認します。

上流PRがマージされ公式targetが提供された後は、公式イメージへの移行手順をREADMEに記載し、この非公式Releaseを新規利用の既定から外します。
