Config = {}

-- 会員ランク。gg_casino の設定（メンバーシップ → ティア）を変えていなければこのまま。
-- 変えていれば、サーバーがデータベースから読み直す（名前とポイント）。色とマークはここで決める
Config.Tiers = {
    { id = 'guest',    label = 'ゲスト',     points = 0 },
    { id = 'member',   label = 'メンバー',   points = 100 },
    { id = 'gold',     label = 'ゴールド',   points = 2500 },
    { id = 'platinum', label = 'プラチナ',   points = 25000 },
    { id = 'diamond',  label = 'ダイヤモンド', points = 250000 },
}
-- 頭上に出すマーク（ゲストは出さない）
Config.Marks = {
    member   = { mark = '◆', color = '#7FD36B' },
    gold     = { mark = '◆', color = '#F2C230' },
    platinum = { mark = '◆', color = '#D9E2EC' },
    diamond  = { mark = '◆', color = '#5FE3F5' },
}

-- 毎月の支給: その月に最初にログインしたとき、銀行に入る。稼ぎには数えない（0 で支給なし）。
-- From = 始める月。はじめての人の軍資金（vvil_welcome）を同じ月に受け取った人には、翌月から
Config.Monthly = { amount = 50000, from = '2027-01' }

-- 称号: 今月の稼ぎの順位で決まり、名前の上に出る（vvil_nametag が表示）。
-- 本人の画面の右上にも、順位と1つ上の人との差を出す（hud.lua。/rankhud で消せる）。
-- upto = この順位まで。上から順に見る。本人は /title で付け外しできる
Config.Titles = {
    { upto = 1,  label = '街の王',   color = '#FFD24A' },
    { upto = 2,  label = '大富豪',   color = '#D9E2EC' },
    { upto = 3,  label = '富豪',     color = '#E0A070' },
    { upto = 5,  label = '資産家',   color = '#7FD36B' },
    { upto = 10, label = '小金持ち', color = '#8FC7F0' },
}

-- 手持ちチップとして数えるアイテムと 1 枚の額（gg_casino の 7 色）
Config.Chips = {
    gg_casino_chip_white = 10, gg_casino_chip_red = 50, gg_casino_chip_black = 100,
    gg_casino_chip_purple = 500, gg_casino_chip_yellow = 1000, gg_casino_chip_orange = 5000,
    gg_casino_chip_green = 10000,
    gg_casino_chip = 10, -- 1色チップ（gg_casino と shattered_casino の共通。2026-12-21）
}

Config.ChipUnit = 10            -- ボードでチップを「枚」で出すときの 1 枚の額（gg_casino_chip = 10）
Config.Top = 10                 -- ボードに出す人数
Config.RefreshSeconds = 60     -- ランキングを数え直す間隔
Config.SwitchSeconds = 15       -- ボードの表示を「チップ」と「お金（現金＋銀行）」・「総資産（チップ＋現金＋銀行−借金）」・「今月の稼ぎ」・「先月の結果」で切り替える間隔
Config.TierRefreshSeconds = 60  -- ランクを読み直す間隔

-- ボード（壁掛けテレビ）。置き場所は管理者が /rankboard で決める（サーバーに保存される）。
-- まだ決めていないときに使う場所
Config.Board = {
    coords = vec3(970.0, 40.0, 75.6), heading = 160.0,
    -- 壁掛けの大型テレビ（CEO オフィスのもの）と、その画面のレンダーターゲット名
    model = `ex_prop_ex_tv_flat_01`, renderTarget = 'ex_tvscreen',
    turn = 180.0,     -- このテレビはモデルの正面と画面が逆なので 180 度回す
    wallGap = 0.05,   -- 壁から浮かせる距離（メートル）
    showDistance = 30.0,
}
