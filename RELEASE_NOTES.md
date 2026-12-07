# Unofficial OpenWrt SNAPSHOT for Check Point L-71

> **Supersedes `snapshot-2e24477`:** the previous corresponding-source archive contained the apk package-signing private key and was removed. This `r2` build uses a newly generated apk signing key. The distributor minisign key was also renewed for this release; verify with the `minisign.pub` shipped with this release (the previous key remains in the `snapshot-2e24477` release assets). Owners of the previous image should upgrade to the new sysupgrade image. Until updated, do not install untrusted `.apk` packages.

Check Point **L-71**（無線なし）向けの非公式OpenWrt SNAPSHOTです。未マージの上流PRからビルドしたPre-releaseとして配布します。

> **Warning**
> OpenWrtプロジェクトおよびCheck Pointの公式イメージではありません。NANDとU-Boot環境を変更します。導入前にシリアルコンソール、元の`bootcmd`の記録、必要なバックアップを用意してください。

## Target

- Device: `checkpoint,l-71`
- Target: `alpine/al21200`
- OpenWrt: `SNAPSHOT r0-2e24477`
- Kernel: `6.18.64`
- ソース: `sanderpqr/openwrt@2e24477a80ae9781f0137de0ff6a5dece9d50ce6`
- apk署名公開鍵SHA-256: `88812c3ef9fb843108acdf78f1472574f4a192724f3df8f77b0df1697234e5a0`
- Upstream: [openwrt/openwrt#24057](https://github.com/openwrt/openwrt/pull/24057)

L-71WやL-72には使用しないでください。異なるReleaseのinitramfsとsysupgradeを組み合わせないでください。

## Included

- initramfs-kernel.bin — 初回YMODEM導入用
- squashfs-sysupgrade.bin — NAND書き込み用
- LuCI / LuCI over HTTPS
- manifest、profiles.json、各種buildinfo
- ImageBuilder
- SDK
- 対応ソースアーカイブ
- 配布ファイル全体のSHA-256

## Install and build

[README.md](README.md)を参照してください。初回導入にはシリアル接続、YMODEMによるinitramfsの起動、その後のsysupgradeが必要です。

## Verify

ダウンロードしたReleaseのディレクトリで実行します。

`sha256sums`、`sha256sums.minisig`、`minisign.pub`による確認の後、`verify-release.sh`でasset収録漏れ、ソースアーカイブ、イメージ形式を一括検査してください。

```sh
minisign -Vm sha256sums -p minisign.pub
sha256sum -c sha256sums
sh verify-release.sh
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

## Clean rebuild verification

`snapshot-2e24477-r2`では、ビルド後に生成されたapk公開鍵のSHA-256が`88812c3ef9fb843108acdf78f1472574f4a192724f3df8f77b0df1697234e5a0`となり、既知の漏洩鍵`14cf709ada9d0a4b7ee4850e35a76491e13ca3e70293144cf7b7d4bed32dca74`と異なること、秘密鍵から導出した公開鍵と一致することを確認しています。

公開リポジトリの`Dockerfile`と`build.sh`を使用し、新しいDockerボリュームでクリーンビルドを行いました。以下を確認しています。

- ビルドが正常終了したこと
- 対応ソースアーカイブを含むRelease配布assetのSHA-256が全件一致すること
- 新しい公開鍵フィンガープリントだけを配布し、秘密鍵をassetに含めないこと
- initramfsがU-Boot legacy uImage / ARM / Linuxであること
- sysupgradeがPOSIX tar archiveであること
- `profiles.json`のソースコミット、`checkpoint,l-71`、カーネル6.18.64が一致すること
- 対応ソースアーカイブが`zstd -t`による整合性検査と内容確認に合格したこと

これらはビルド成果物の整合性検証です。このクリーンビルドを実機へ再導入して全機能を確認したことを意味するものではありません。

## Corresponding source

対応ソースとして、次のファイルを同じReleaseで配布します。

`openwrt-l71-corresponding-source-snapshot-2e24477-r2.tar.zst`

SHA-256は`sha256sums`を参照してください。

内容：

- 固定コミットのOpenWrt本体ソース
- 固定コミットの各feedsのソース
- ビルド時に取得したパッケージの上流ソースアーカイブ（`dl/`）
- ビルドスクリプト、Dockerfile、実効設定、各種buildinfo、ソース版の記録

**対応ソースアーカイブにはapk署名用の生成秘密鍵を含めません。** 生成鍵、バックアップ、ビルドログ、シリアルログ、任意名のPEM秘密鍵を検査するゲートを通過したアーカイブのみを公開対象にします。上流ソースのネストしたテスト鍵は除外しません。

## Limitations

- 上流PRが未マージのため、公式のtarget固有パッケージフィードはありません。
- 別カーネル向けの`kmod-*`は使用できません。同じビルドのパッケージを使うか、付属SDKでビルドしてください。
- `apk upgrade`によるシステム一括更新は行わず、新しいsysupgradeイメージで更新してください。
- 純正ファームへの復旧は未検証です。`bootcmd`の記録だけでは完全な復旧を保証できません。
- 実機で確認できていない機能まで動作を保証するものではありません。

## Source and license

正確なソース版は[SOURCE.md](SOURCE.md)を参照してください。OpenWrt本体と各パッケージはそれぞれのライセンスに従います。このリポジトリ独自のスクリプトと文書はGPL-2.0-onlyです。
