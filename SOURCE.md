# Source revisions

このビルドに対応するソース版です。バイナリとbuildinfoに記録された値を一致させてください。

## OpenWrt本体

| 項目 | 値 |
| :--- | :--- |
| 上流PR | [openwrt/openwrt#24057](https://github.com/openwrt/openwrt/pull/24057) |
| リポジトリ | `https://github.com/sanderpqr/openwrt.git` |
| ブランチ | `checkpoint-l71` |
| コミット | `2e24477a80ae9781f0137de0ff6a5dece9d50ce6` |
| イメージの版 | `SNAPSHOT r0-2e24477` |
| カーネル | `6.18.64` |

## Feeds

`feeds.conf`にも同じ値を記録しています。

| Feed | リポジトリ | コミット |
| :--- | :--- | :--- |
| packages | `https://git.openwrt.org/feed/packages.git` | `2db9615cacf5e635f851ae3dc9e24e0d33150c9e` |
| luci | `https://git.openwrt.org/project/luci.git` | `8a3611e975e480f9586a6d4c3344280709c33f7a` |
| routing | `https://git.openwrt.org/feed/routing.git` | `ea8633da9c461a9bdc62a0323439d31180762e03` |
| telephony | `https://git.openwrt.org/feed/telephony.git` | `06feffc2c154993f555b43756ef7db6dd7e58225` |
| video | `https://github.com/openwrt/video.git` | `cad79c97f6aa54949a9a5846a8fb69924bc034e8` |

## このリポジトリが提供するもの

- OpenWrt本体とfeedsの正確な版の記録
- ビルド環境の`Dockerfile`
- ビルドを制御する`build.sh`
- 実効設定の種となる`config.seed`
- feedsを固定する`feeds.conf`
- 導入、検証、再ビルドの手順

## 対応ソースの保存

PRブランチはforce-pushされる可能性があるため、上記コミットを長期的に取得できるとは限りません。公開者は、OpenWrt本体とfeedsの対象コミットをミラーまたはソースアーカイブとして保存してください。

OpenWrtのビルドでは、各パッケージの上流ソースアーカイブも`dl/`へダウンロードされます。**このリポジトリのGit履歴と、GitHubが自動生成する`Source code (zip)`だけでは、ファーム全体の完全な対応ソースではありません。** バイナリを配布する場合は、使用したパッケージソースとビルドスクリプトを含む対応ソースの提供を準備してください。公開前のゲートは[PUBLISHING.md](PUBLISHING.md)に記載しています。

参考：

- [OpenWrt source archive](https://sources.openwrt.org/)
- [OpenWrt license](https://openwrt.org/license)
- [GNU GPL version 2](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html)
