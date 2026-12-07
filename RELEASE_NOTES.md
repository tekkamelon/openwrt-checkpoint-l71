# Unofficial OpenWrt SNAPSHOT for Check Point L-71

Check Point **L-71**（無線なし）向けの非公式OpenWrt SNAPSHOTです。未マージの上流PRからビルドしたPre-releaseとして配布します。

> **Warning**
> OpenWrtプロジェクトおよびCheck Pointの公式イメージではありません。NANDとU-Boot環境を変更します。導入前にシリアルコンソール、元の`bootcmd`の記録、必要なバックアップを用意してください。

## Target

- Device: `checkpoint,l-71`
- Target: `alpine/al21200`
- OpenWrt: `SNAPSHOT r0-2e24477`
- Kernel: `6.18.64`
- Source: `sanderpqr/openwrt@2e24477a80ae9781f0137de0ff6a5dece9d50ce6`
- Upstream: [openwrt/openwrt#24057](https://github.com/openwrt/openwrt/pull/24057)

L-71WやL-72には使用しないでください。異なるReleaseのinitramfsとsysupgradeを組み合わせないでください。

## Included

- initramfs-kernel.bin — 初回YMODEM導入用
- squashfs-sysupgrade.bin — NAND書き込み用
- LuCI / LuCI over HTTPS
- manifest、profiles.json、各種buildinfo
- ImageBuilder
- SDK
- 配布ファイル全体のSHA-256

## Install and build

[README.md](README.md)を参照してください。初回導入にはシリアル接続、YMODEMによるinitramfsの起動、その後のsysupgradeが必要です。

## Verify

ダウンロードしたReleaseのディレクトリで実行します。

```sh
sha256sum -c sha256sums
file *-initramfs-kernel.bin
file *-squashfs-sysupgrade.bin
```

期待値：

- 全ファイルが`OK`
- initramfsがU-Boot legacy uImage / ARM / Linux
- sysupgradeがPOSIX tar archive
- `profiles.json`の`supported_devices`が`checkpoint,l-71`

`sha256sums.minisig`と`minisign.pub`が添付されている場合は、次も実行します。

```sh
minisign -Vm sha256sums -p minisign.pub
```

## Limitations

- 上流PRが未マージのため、公式のtarget固有パッケージフィードはありません。
- 別カーネル向けの`kmod-*`は使用できません。同じビルドのパッケージを使うか、付属SDKでビルドしてください。
- `apk upgrade`によるシステム一括更新は行わず、新しいsysupgradeイメージで更新してください。
- 純正ファームへの復旧は未検証です。`bootcmd`の記録だけでは完全な復旧を保証できません。
- 実機で確認できていない機能まで動作を保証するものではありません。

## Source and license

正確なソース版は[SOURCE.md](SOURCE.md)を参照してください。OpenWrt本体と各パッケージはそれぞれのライセンスに従います。このリポジトリ独自のスクリプトと文書はGPL-2.0-onlyです。
