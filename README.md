# vvil_casinorank

お金の順位を見せる FiveM リソースです。

[English](#english)

> 順位と称号の計算は模擬テストで確かめています。画面右上の表示と称号は新しい機能で、ゲーム内ではまだ十分に試していません。

## できること

- 壁掛けテレビのボードに、チップ、所持金、総資産、今月の稼ぎ、先月の結果を順番に出す
- 総資産は、チップ＋現金＋銀行＋物件−借金
- 今月の稼ぎは毎月1日に数え直し、先月の上位を全員に知らせる
- 今月の稼ぎの順位で称号が付き、本人の画面の右上にも順位が出る
- 毎月の支給。稼ぎには数えない
- gg_casino の会員ランクを、名前の横のマークとして公開する

## 必要なもの

- qbx_core
- ox_lib
- ox_inventory
- oxmysql
- gg_casino

Qbox のサーバー向けです。QBCore と ESX には対応していません。画面の文言は日本語だけです。

## 入れ方

1. `vvil_casinorank` フォルダを `resources` に入れます（フォルダ名は変えないでください）
2. `server.cfg` に、必要なものより後に `ensure vvil_casinorank` を足します

## コマンド

| コマンド | できること |
| --- | --- |
| `/rankboard` | 管理者。ボードを、見ている壁に置く。`/rankboard reset` で最初の場所へ |
| `/title` | 称号を付ける・外す |
| `/rankhud` | 画面右上の順位を出す・消す |

## 設定

称号を名前の上に出すには、`Player(id).state.vvil_title`（`label` と `color`）を読んで表示するリソースが別に必要です。物件（vvil_property）と借金（vvil_loan）は、入っていれば自動で数えます。称号の名前、毎月の支給の額と始める月は `config.lua` で変えられます。

## ライセンス

MIT

---

## English

Leaderboards for chips, money, net worth and monthly earnings, with titles and a monthly stipend. Made for Qbox. The in-game text is Japanese only. Requires qbx_core, ox_lib, ox_inventory, oxmysql, gg_casino. Put the `vvil_casinorank` folder in `resources` and add `ensure vvil_casinorank` after its dependencies. MIT licensed.
