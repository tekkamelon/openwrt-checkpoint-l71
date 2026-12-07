# Unofficial OpenWrt for Check Point L-71

Check Point **L-71**（無線なし、Annapurna Labs Alpine AL-21200）向けの非公式OpenWrtビルドです。未マージの上流PRから、initramfsイメージ、sysupgradeイメージ、LuCI、SDK、ImageBuilderを生成します。

> [!WARNING]
> このプロジェクトはOpenWrtプロジェクトおよびCheck Pointによる公式配布物ではありません。NANDとU-Boot環境を変更するため、最悪の場合は機器が起動しなくなります。シリアルコンソールと復旧手段を用意し、バックアップを取ってから作業してください。

> [!CAUTION]
> 旧Release `snapshot-2e24477`の対応ソースアーカイブには、apk署名用秘密鍵が混入していました。当該assetは削除済みです。`snapshot-2e24477-r2`では署名鍵を作り直しています。旧イメージの利用者はr2以降への更新を推奨します。更新までは、出所不明の`.apk`パッケージをインストールしないでください。

## 対象とソース

| 項目 | 値 |
| :--- | :--- |
| 対象機種 | Check Point **L-71**（`checkpoint,l-71`） |
| 対象外 | L-71W、L-72、その他の機種 |
| SoC | Annapurna Labs AL21200、dual-core Cortex-A15 |
| RAM / Flash | 1 GiB DDR3 / 1 GiB NAND |
| 上流実装 | [openwrt/openwrt PR #24057](https://github.com/openwrt/openwrt/pull/24057) |
| ソース | `sanderpqr/openwrt@2e24477a80ae9781f0137de0ff6a5dece9d50ce6` |
| イメージの版 | OpenWrt SNAPSHOT `r0-2e24477` |
| カーネル | Linux 6.18.64 |
| 主な追加物 | LuCI、LuCI over HTTPS、SDK、ImageBuilder |

L-71W用のイメージと、L-71用のイメージは別物です。機種が異なるイメージを強制書き込みしないでください。

## 1. ダウンロードと検証

GitHub Releasesから取得します。検証には`minisign`、`zstd`、`file`が必要です。

```sh
export OWNER_REPO=tekkamelon/openwrt-checkpoint-l71
export TAG=snapshot-2e24477-r2
export WORK="$HOME/l71-openwrt"
mkdir -p "$WORK"
gh release download "$TAG" --repo "$OWNER_REPO" --dir "$WORK/release"
cd "$WORK/release"
sh verify-release.sh
```

`verify-release.sh`は、minisign署名、SHA-256、asset収録漏れ、イメージ形式、対応ソースアーカイブへの生成鍵混入を一括で検査します。

### 配布ファイル

| ファイル | 用途 |
| :--- | :--- |
| `openwrt-alpine-al21200-checkpoint_l-71-initramfs-kernel.bin` | 初回導入時にYMODEMで転送するRAM起動イメージ |
| `openwrt-alpine-al21200-checkpoint_l-71-squashfs-sysupgrade.bin` | NANDへ書き込む本番イメージ |
| `openwrt-alpine-al21200-checkpoint_l-71.manifest` | 焼き込まれたパッケージ一覧 |
| `profiles.json` | 対象機種、カーネル、イメージのメタデータ |
| `config.buildinfo` / `feeds.buildinfo` / `version.buildinfo` | ビルド設定とソース版の記録 |
| `openwrt-imagebuilder-*.tar.zst` | パッケージ構成を変えたイメージを短時間で生成するツール |
| `openwrt-sdk-*.tar.zst` | 追加パッケージをビルドするツール |
| `openwrt-l71-corresponding-source-*.tar.zst` | OpenWrt本体、feeds、パッケージソース、ビルド設定を含む対応ソース |
| `apk-public-key.sha256` | 新しいapk署名用公開鍵のフィンガープリント（秘密鍵ではありません） |
| `verify-release.sh` | 署名、ハッシュ、asset収録漏れ、秘密鍵混入を検査するスクリプト |
| `sha256sums` / `sha256sums.minisig` / `minisign.pub` | 配布ファイルのSHA-256、署名、検証用公開鍵 |

初回導入には、**同じReleaseのinitramfsとsysupgradeの両方**が必要です。異なるReleaseのファイルを混ぜないでください。

## 2. ポートとシリアル

| 筐体ラベル | OpenWrtでのインターフェース |
| :--- | :--- |
| WAN | `eth0`、DHCPクライアント |
| DMZ | `eth2`、独立インターフェース |
| LAN1〜LAN6 | `lan1`〜`lan6`、`br-lan` |

- シリアル設定は **115200 8N1、フロー制御なし**です。
- RJ-45 `CONSOLE`にはCisco互換ロールオーバーケーブルを使用します。ストレートLANケーブルではありません。
- Mini-USBコンソールも使用できます。

## 3. L-71への初回導入

- 実機での導入記録は以下も参照

- [Check Point L-71にOpenWrtを入れたメモ（インストール編） - Development Environment](<https://scrapbox.io/Development-Environment/Check_Point_L-71%E3%81%ABOpenWrt%E3%82%92%E5%85%A5%E3%82%8C%E3%81%9F%E3%83%A1%E3%83%A2(%E3%82%A4%E3%83%B3%E3%82%B9%E3%83%88%E3%83%BC%E3%83%AB%E7%B7%A8)>)

### 3-1. 作業前の注意

- `sysupgrade`はOpenWrtの`kernel`領域と`ubi`領域を上書きします。
- 元の`bootcmd`の記録だけでは、純正ファームへの完全な復旧は保証できません。純正へ戻す可能性がある場合は、純正側で全NANDパーティションと設定のバックアップを検討してください。
- 純正ファームへの復旧手順は、このプロジェクトでは未検証です。
- 書き込み中はLANケーブルを既存ネットワークへ接続しないでください。初期LANアドレス`192.168.1.1/24`とDHCPが既存網と衝突する可能性があります。

### 3-2. PC側の準備

Debian / Ubuntu系での例です。

```sh
sudo apt install -y lrzsz picocom
sudo usermod -aG dialout "$USER"
```

グループ変更は再ログイン後に有効になります。現在のセッションだけで有効にする場合は`newgrp dialout`を実行します。

```sh
export WORK="${WORK:-$HOME/l71-openwrt}"
export DEV=/dev/ttyUSB0
export LOG="$WORK/l71-serial.log"
cp "$WORK/release/openwrt-alpine-al21200-checkpoint_l-71-initramfs-kernel.bin" /tmp/initramfs.bin
```

YMODEMでは長いファイル名を扱えないクライアントがあるため、上記のように短い名前へコピーします。

### 3-3. シリアルを接続する

L-71の電源が**OFF**の状態でケーブルを接続し、PC側の端末を先に起動します。

```sh
picocom --baud 115200 --databits 8 --parity n --stopbits 1 --flow n \
        --send-cmd "sb -vv" \
        --log "$LOG" "$DEV"
```

直後に何も表示されなくても問題ありません。このセッションは導入完了まで閉じず、ここでL-71の電源を入れます。

### 3-4. 元の設定を記録し、bootcmdを変更する

1. 起動ログの中断案内で`Ctrl+C`を押します。
2. メニューから`3: Start in Maintenance Mode`を選びます。
3. `[Expert@MAINTENANCE_MODE]#`プロンプトで、現在値を読みます。

   ```sh
   fw_printenv bootcmd
   ```

4. 出力をシリアルログとは別の安全な場所に保存します。`fw_printenv`がない場合は、U-Boot側の`printenv bootcmd`で読めるか確認します。
5. 同じMaintenance Modeのシェルで、次を設定します。

   ```sh
   fw_setenv bootcmd 'nand read.e 0x8000000 0x380000 0x1000000; bootm 0x8000000; loady 0x8000000; bootm 0x8000000; run tf1_image2'
   fw_printenv bootcmd
   reboot
   ```

この設定は、NAND上のOpenWrtを起動し、失敗した場合はYMODEM受信へフォールバックします。

### 3-5. initramfsをYMODEMで送る

U-Bootに`Ready for binary (ymodem) download`と表示されたら、**同じpicocomセッション**で操作します。

1. `Ctrl+A`、`Ctrl+S`の順に押します。
2. ファイル名として`/tmp/initramfs.bin`を入力します。
3. 転送が終わるまで待ちます。115200 bpsでは約10分かかります。
4. 転送後、OpenWrtがRAM上で起動します。

タイムアウトした場合は、Maintenance Modeから再起動して`loady`待機状態へ戻ります。転送のために端末を閉じたり、別のプログラムで同じシリアルデバイスを開いたりしないでください。

### 3-6. NANDへsysupgradeする

PCをL-71のLANポートへ接続し、OpenWrtからアドレスを取得します。PC側でsysupgradeイメージを転送します。

```sh
scp -O "$WORK/release/openwrt-alpine-al21200-checkpoint_l-71-squashfs-sysupgrade.bin" \
    root@192.168.1.1:/tmp/sysupgrade.bin
```

L-71側で検証してから書き込みます。

```sh
ssh root@192.168.1.1
sha256sum /tmp/sysupgrade.bin
sysupgrade -T /tmp/sysupgrade.bin
sysupgrade -n /tmp/sysupgrade.bin
```

`sha256sum`の結果がReleaseの`sha256sums`と一致し、`sysupgrade -T`が成功することを確認してから最後のコマンドを実行してください。

### 3-7. 初回起動後

1. `passwd`またはLuCIでrootパスワードを設定します。
2. LANアドレスとDHCP設定を、接続先ネットワークと衝突しない値へ変更します。
3. 変更後のアドレスでLuCI / SSHへ接続し直してから、既存ネットワークへ組み込みます。

## 4. 更新とパッケージ

- システム更新は、新しいReleaseのsysupgradeイメージで行います。`apk upgrade`による一括更新は行わないでください。
- 上流PRが未マージの間、公式のtarget固有パッケージフィードは利用できません。
- `kmod-*`はカーネルとvermagicが一致する必要があります。別カーネルのビルドから持ってこないでください。必要なモジュールは、付属SDKでビルドするか、最初からイメージへ組み込んでください。
- ImageBuilderとSDKは上級者向けです。通常の導入だけには必要ありません。

## 5. Dockerでソースからビルドする

### 要件

- Dockerが動作するLinuxホスト
- 2コア / 8 GiB RAM以上を推奨
- 25 GiB以上の空き領域を推奨
- `git`、`curl`

リポジトリのルートで実行します。

```sh
export WORK="$PWD"
docker build \
  --build-arg UID="$(id -u)" \
  --build-arg GID="$(id -g)" \
  -t l71-openwrt-build:1 -f Dockerfile .

docker volume create l71-src
docker volume create l71-ccache

docker run -d --name l71-build \
  -v l71-src:/home/builder/openwrt \
  -v l71-ccache:/home/builder/.ccache \
  -v "$WORK:/out" \
  l71-openwrt-build:1 sleep infinity

docker exec l71-build sh -c 'id; test -w /out; test -w /home/builder/openwrt'
docker exec -d l71-build /bin/sh /out/build.sh
```

進捗を確認します。

```sh
tail -40 "$WORK/build.log"
```

完了すると`images/`が生成されます。既存の`images/`を上書きしない設計のため、再ビルド前には以前のディレクトリを別名へ移動してください。

旧ビルド環境でapk署名鍵が公開された場合は、既存のソースボリュームを再利用しないでください。新しい未使用ボリュームを指定します。`build.sh`は、漏洩した公開鍵と一致する鍵ペア、不完全な鍵ペア、私有鍵から導出した公開鍵と一致しない鍵ペアを検出した場合にビルドを停止します。ビルド完了後の`images/apk-public-key.sha256`には、新しい公開鍵のフィンガープリントだけを記録します。

```sh
cd "$WORK/images"
sha256sum -c sha256sums
file *-initramfs-kernel.bin
file *-squashfs-sysupgrade.bin
```

期待値は以下です。

- `sha256sum -c`の全項目が`OK`
- initramfsがU-Boot legacy uImage / ARM / Linux
- sysupgradeがPOSIX tar archive
- `profiles.json`の`git_commit`が`2e24477a80ae9781f0137de0ff6a5dece9d50ce6`
- `supported_devices`が`checkpoint,l-71`

PRブランチのforce-pushにより固定コミットが取得できなくなった場合は、コミットを保存したミラーを用意し、`REPO`と`BRANCH`を指定してビルドします。

```sh
docker exec -d \
  -e REPO=https://github.com/example/openwrt.git \
  -e BRANCH=preserved-checkpoint-l71 \
  l71-build /bin/sh /out/build.sh
```

### 後始末

成果物は`images/`に残ります。ビルド環境を削除する場合だけ実行してください。

```sh
docker rm -f l71-build
docker volume rm l71-src l71-ccache
docker rmi l71-openwrt-build:1
```

## 6. ソース、ライセンス、クレジット

- OpenWrt本体と各パッケージのライセンスは、それぞれのソースに従います。
- このリポジトリ独自のビルドスクリプトと文書はGPL-2.0-onlyです。詳しくは[LICENSE](LICENSE)を参照してください。
- 正確なソース版は[SOURCE.md](SOURCE.md)に記録しています。
- バイナリ配布時の対応ソース準備については[PUBLISHING.md](PUBLISHING.md)も参照してください。

主な謝辞：

- Alpine targetとL-71実装: [Sander van Deijck / PR #24057](https://github.com/openwrt/openwrt/pull/24057)
- Check Point提供ソースの保存: [juliakittlinger/checkpoint-l71-sources](https://github.com/juliakittlinger/checkpoint-l71-sources)

関連する既存プロジェクト：

- [PodaVV/openwrt-checkpoint-l71w](https://github.com/PodaVV/openwrt-checkpoint-l71w) — L-71W向けの高機能ビルドと運用例
- [forgretuu/CheckPoint_OpenWRT](https://github.com/forgretuu/CheckPoint_OpenWRT) — GitHub Actions + GCPによるL-71Wビルド

Check PointはCheck Point Software Technologies Ltd.の商標です。このプロジェクトはCheck PointおよびOpenWrtプロジェクトと提携関係にありません。
