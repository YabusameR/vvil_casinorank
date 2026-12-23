-- ランク: gg_studio_casino.points から決めて、ステートバッグ vvil_tier に公開する（名前表示が読む）
-- ランキング: 手持ちチップの合計額と、お金（現金＋銀行）の合計額。オンラインの人は今の持ち物、オフラインの人は保存された持ち物から数える
local tiers = Config.Tiers

local function loadTiers()
    local row = MySQL.single.await("SELECT value FROM gg_studio_settings WHERE resource = 'gg_casino' AND path = 'settings.membership.tiers'")
    local ok, data = pcall(json.decode, row and row.value or 'null')
    local list = ok and type(data) == 'table' and (data.v or data)
    if type(list) ~= 'table' or #list == 0 then tiers = Config.Tiers return end
    local t = {}
    for _, r in ipairs(list) do
        if r.id and tonumber(r.points) then t[#t + 1] = { id = tostring(r.id), label = tostring(r.label or r.id), points = tonumber(r.points) } end
    end
    table.sort(t, function(a, b) return a.points < b.points end)
    tiers = #t > 0 and t or Config.Tiers
end

local function tierOf(points)
    local reached
    for _, t in ipairs(tiers) do
        if (points or 0) >= t.points then reached = t end
    end
    return reached
end

local function citizenOf(src)
    local p = exports.qbx_core:GetPlayer(src)
    return p and p.PlayerData and p.PlayerData.citizenid, p
end

local function refreshTiers()
    local bySid, ids = {}, {}
    for _, s in ipairs(GetPlayers()) do
        local src = tonumber(s)
        local cid = citizenOf(src)
        if cid then bySid[cid] = src ids[#ids + 1] = cid end
    end
    if #ids == 0 then return end
    local rows = MySQL.query.await(('SELECT identifier, points FROM gg_studio_casino WHERE identifier IN (%s)'):format(string.rep('?', #ids, ',')), ids) or {}
    local points = {}
    for _, r in ipairs(rows) do points[r.identifier] = tonumber(r.points) or 0 end
    for cid, src in pairs(bySid) do
        local t = tierOf(points[cid] or 0)
        local m = t and Config.Marks[t.id]
        local value = m and { id = t.id, label = t.label, mark = m.mark, color = m.color } or nil
        local state = Player(src).state
        if (state.vvil_tier and state.vvil_tier.id) ~= (value and value.id) then state:set('vvil_tier', value, true) end
    end
end

-- ===== 称号（今月の稼ぎの順位。あとから始めた人にも勝ち目があるように） =====
local ranked = {}             -- 多い順の { cid, v }
local place, shown = {}, {}   -- place[citizenid] = 順位 / shown[src] = いま付けている称号の名前

local function titleAt(n)
    for _, t in ipairs(Config.Titles) do if n and n <= t.upto then return t end end
end

-- 画面の右上に出す、本人の順位。gap = 1つ上の人を抜くまでの額（1位なら、2位との差）
local function myRank(cid)
    local n = place[cid]
    if not n then return { of = #ranked } end
    local t, other = titleAt(n), ranked[n == 1 and 2 or n - 1]
    return { n = n, of = #ranked, gap = other and math.abs(other.v - ranked[n].v) or nil, label = t and t.label or nil, color = t and t.color or nil }
end

lib.callback.register('vvil_casinorank:myrank', function(src)
    local cid = citizenOf(src)
    return cid and next(ranked) and myRank(cid) or nil
end)

local function applyTitle(src)
    local cid = citizenOf(src)
    if not cid then return end
    local t = titleAt(place[cid])
    local off = GetResourceKvpString('title_off:' .. cid) == '1'
    local label = t and not off and t.label or nil
    local state = Player(src).state
    if (state.vvil_title and state.vvil_title.label) ~= label then
        state:set('vvil_title', label and { label = label, color = t.color } or nil, true)
    end
    if shown[src] ~= label then
        shown[src] = label
        if label then TriggerClientEvent('ox_lib:notify', src, { title = '称号', type = 'success', duration = 8000,
            description = ('今月の稼ぎ %d位。称号「%s」が名前の上に付きました。/title で外せます。'):format(place[cid], label) }) end
    end
end

-- earned: citizenid -> 今月の稼ぎ（増えた人だけが順位に入る）。全員の順位を付け直して、オンラインの人に反映する
local function updateTitles(earned, names)
    local list = {}
    for cid, v in pairs(earned) do if v > 0 then list[#list + 1] = { cid = cid, v = v } end end
    table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.cid < b.cid end)
    place = {}
    ranked = list
    for i, e in ipairs(list) do place[e.cid] = i end
    for _, s in ipairs(GetPlayers()) do
        local src = tonumber(s)
        applyTitle(src)
        local cid = citizenOf(src)
        if cid then TriggerClientEvent('vvil_casinorank:myrank', src, myRank(cid)) end
    end
    -- 1位が入れ替わったら、全員に知らせる
    local king, month = list[1] and list[1].cid, os.date('%Y-%m')
    local before = GetResourceKvpString('king')
    if king and month .. ':' .. king ~= before then
        SetResourceKvp('king', month .. ':' .. king)
        -- 月が変わって最初の1位は、奪ったことにはしない
        if before and before:sub(1, 8) == month .. ':' and GetResourceKvpString('title_off:' .. king) ~= '1' then
            TriggerClientEvent('ox_lib:notify', -1, { title = '称号', type = 'inform', duration = 12000,
                description = ('%s が今月の稼ぎの1位になり、「%s」の座を奪いました！'):format(names[king] or '???', titleAt(1).label) })
        end
    end
end

lib.addCommand('title', { help = '名前の上に出る称号を、付ける・外す' }, function(src)
    if src == 0 then return end
    local cid = citizenOf(src)
    if not cid then return end
    local key = 'title_off:' .. cid
    local off = GetResourceKvpString(key) == '1'
    if off then DeleteResourceKvp(key) else SetResourceKvp(key, '1') end
    applyTitle(src)
    local t = titleAt(place[cid])
    local text = not off and '称号を外しました。もう一度 /title で付けられます。'
        or t and ('称号「%s」を付けました（%d位）。'):format(t.label, place[cid])
        or ('称号を出す設定にしました。今月の稼ぎで%d位までに入ると付きます。'):format(Config.Titles[#Config.Titles].upto)
    TriggerClientEvent('ox_lib:notify', src, { title = '称号', type = 'inform', description = text })
end)

AddEventHandler('playerDropped', function() shown[source] = nil end)

local function chipsIn(items)
    local sum = 0
    for _, it in pairs(items or {}) do
        local v = type(it) == 'table' and Config.Chips[it.name]
        if v then sum = sum + v * (tonumber(it.count) or 0) end
    end
    return sum
end

local function nameOf(charinfo)
    local ok, c = pcall(json.decode, charinfo or '')
    if not ok or type(c) ~= 'table' then return '???' end
    return ((c.firstname or '') .. ' ' .. (c.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
end

-- ===== 月ごとの稼ぎ（シーズン） =====
-- 月初（または、その月に初めて数えたとき）の総資産を start_assets に残し、数え直すたびに last_assets を更新する。
-- 稼ぎ = last_assets − start_assets。お金は消さない。月が変わったら前の月の順位を vvil_rank_results に確定して、全員に知らせる
MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS vvil_rank_season (
        season CHAR(7) NOT NULL, citizenid VARCHAR(50) NOT NULL, name VARCHAR(100) NULL,
        start_assets BIGINT NOT NULL, last_assets BIGINT NOT NULL,
        PRIMARY KEY (season, citizenid))]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS vvil_rank_results (
        season CHAR(7) NOT NULL, place TINYINT UNSIGNED NOT NULL, citizenid VARCHAR(50) NOT NULL,
        name VARCHAR(100) NULL, earned BIGINT NOT NULL,
        PRIMARY KEY (season, place))]])
end)

local function seasonLabel(season)
    local y, m = tostring(season):match('^(%d+)%-(%d+)$')
    return y and ('%d年%d月'):format(tonumber(y), tonumber(m)) or tostring(season)
end

local function finalize(season)
    local rows = MySQL.query.await([[SELECT citizenid, name, last_assets - start_assets AS earned FROM vvil_rank_season
        WHERE season = ? AND last_assets > start_assets ORDER BY earned DESC LIMIT ?]], { season, Config.Top }) or {}
    for i, r in ipairs(rows) do
        MySQL.insert.await('INSERT IGNORE INTO vvil_rank_results (season, place, citizenid, name, earned) VALUES (?, ?, ?, ?, ?)',
            { season, i, r.citizenid, r.name, r.earned })
    end
    local parts = {}
    for i = 1, math.min(3, #rows) do parts[#parts + 1] = ('%d位 %s（$%s）'):format(i, rows[i].name or '???', tostring(math.floor(rows[i].earned))) end
    local text = #parts > 0 and (seasonLabel(season) .. 'の稼ぎランキングが確定しました。' .. table.concat(parts, '、'))
        or (seasonLabel(season) .. 'は、稼いだ人がいませんでした。')
    print('[vvil_casinorank] ' .. text)
    TriggerClientEvent('ox_lib:notify', -1, { title = '月間の稼ぎランキング', description = text, type = 'inform', duration = 20000 })
end

local function updateSeason(assets, anames)
    local now = os.date('%Y-%m')
    local cur = GetResourceKvpString('season')
    if cur ~= now then
        if cur then finalize(cur) end
        SetResourceKvp('season', now)
    end
    for cid, v in pairs(assets) do
        v = math.floor(v)
        MySQL.update.await([[INSERT INTO vvil_rank_season (season, citizenid, name, start_assets, last_assets) VALUES (?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE last_assets = VALUES(last_assets), name = VALUES(name)]], { now, cid, anames[cid], v, v })
    end
    local month = {}
    for _, r in ipairs(MySQL.query.await([[SELECT citizenid, name, last_assets - start_assets AS earned FROM vvil_rank_season
        WHERE season = ? AND last_assets > start_assets ORDER BY earned DESC LIMIT ?]], { now, Config.Top }) or {}) do
        month[#month + 1] = { cid = r.citizenid, name = r.name, amount = tonumber(r.earned) or 0 }
    end
    local prev = MySQL.scalar.await('SELECT MAX(season) FROM vvil_rank_results WHERE season < ?', { now })
    local last = {}
    if prev then
        for _, r in ipairs(MySQL.query.await('SELECT citizenid, name, earned FROM vvil_rank_results WHERE season = ? ORDER BY place', { prev }) or {}) do
            last[#last + 1] = { cid = r.citizenid, name = r.name, amount = tonumber(r.earned) or 0 }
        end
    end
    return month, seasonLabel(now), last, prev and seasonLabel(prev) or nil
end

-- はじめての人に渡す軍資金（vvil_welcome）は、稼ぎに数えない: 月初の資産のほうも同じだけ上げる。
-- まだ数え始めていない人は、軍資金が入ったあとの額から始まるので、何もしない
AddEventHandler('QBCore:Server:OnMoneyChange', function(src, _, amount, action, reason)
    if action ~= 'add' or (reason ~= 'vvil-welcome' and reason ~= 'vvil-monthly') then return end
    local cid = citizenOf(src)
    if cid then MySQL.update('UPDATE vvil_rank_season SET start_assets = start_assets + ? WHERE season = ? AND citizenid = ?', { math.floor(amount), os.date('%Y-%m'), cid }) end
end)

-- 毎月の支給。1人（ライセンス）につき、月に1回
MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS vvil_rank_gifts (
        season CHAR(7) NOT NULL, license VARCHAR(80) NOT NULL, citizenid VARCHAR(50) NOT NULL, amount INT NOT NULL,
        PRIMARY KEY (season, license))]])
end)

local gifted = {}   -- 今月分を確かめ終わった人（ライセンス -> 月）
local function giveMonthly(src)
    local amount, now = Config.Monthly.amount, os.date('%Y-%m')
    if amount <= 0 or now < Config.Monthly.from then return end
    local cid, p = citizenOf(src)
    local lic = cid and (GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license'))
    if not lic or gifted[lic] == now then return end
    -- 今月の数え始めが済むまで待つ（先に渡すと、支給が稼ぎに混ざることがあるため）。次の回でまた見る
    if not MySQL.scalar.await('SELECT 1 FROM vvil_rank_season WHERE season = ? AND citizenid = ?', { now, cid }) then return end
    local welcome = tonumber((p.PlayerData.metadata or {}).vvil_welcome)
    local new = welcome ~= nil and os.date('%Y-%m', welcome) == now
    local first = MySQL.update.await('INSERT IGNORE INTO vvil_rank_gifts (season, license, citizenid, amount) VALUES (?, ?, ?, ?)', { now, lic, cid, new and 0 or amount }) == 1
    gifted[lic] = now
    if not first or new then return end
    local comma = tostring(amount):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    if p.Functions.AddMoney('bank', amount, 'vvil-monthly') then
        TriggerClientEvent('ox_lib:notify', src, { title = '毎月の支給', type = 'success', duration = 15000,
            description = ('%sの支給 $%s が銀行に入りました。今月の稼ぎには数えません。'):format(seasonLabel(now), comma) })
    else
        MySQL.update.await('DELETE FROM vvil_rank_gifts WHERE season = ? AND license = ?', { now, lic })
        gifted[lic] = nil
    end
end

local function refreshBoard()
    local totals, names = {}, {}
    -- オフライン（と保存済みのオンライン）。チップを持っている人だけ読む
    local rows = MySQL.query.await("SELECT citizenid, charinfo, inventory FROM players WHERE inventory LIKE '%gg_casino_chip%'") or {}
    for _, r in ipairs(rows) do
        local ok, inv = pcall(json.decode, r.inventory or '[]')
        if ok then totals[r.citizenid] = chipsIn(inv) names[r.citizenid] = nameOf(r.charinfo) end
    end
    -- オンラインの人は今の持ち物で上書き
    for _, s in ipairs(GetPlayers()) do
        local src = tonumber(s)
        local cid, p = citizenOf(src)
        if cid then
            totals[cid] = chipsIn(exports.ox_inventory:GetInventoryItems(src))
            local info = p.PlayerData.charinfo or {}
            names[cid] = ((info.firstname or '') .. ' ' .. (info.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
        end
    end
    -- お金（現金＋銀行）。全員を数え、オンラインの人は今の額で上書き
    local money, mnames = {}, {}
    for _, r in ipairs(MySQL.query.await('SELECT citizenid, charinfo, money FROM players') or {}) do
        local ok, m = pcall(json.decode, r.money or '{}')
        if ok and type(m) == 'table' then
            money[r.citizenid] = (tonumber(m.cash) or 0) + (tonumber(m.bank) or 0)
            mnames[r.citizenid] = nameOf(r.charinfo)
        end
    end
    for _, s in ipairs(GetPlayers()) do
        local cid, p = citizenOf(tonumber(s))
        if cid then
            local m = p.PlayerData.money or {}
            money[cid] = (tonumber(m.cash) or 0) + (tonumber(m.bank) or 0)
            mnames[cid] = names[cid] or mnames[cid]
        end
    end

    local function topOf(amounts, who)
        local list = {}
        for cid, amount in pairs(amounts) do
            if amount > 0 then list[#list + 1] = { cid = cid, name = who[cid], amount = amount } end
        end
        table.sort(list, function(a, b) return a.amount > b.amount end)
        local top = {}
        for i = 1, math.min(Config.Top, #list) do top[i] = list[i] end
        return top
    end
    -- 総資産: チップの額＋現金＋銀行−借金（vvil_loan の返す額。借りただけで順位が上がらないように）
    local assets, anames = {}, {}
    for cid, v in pairs(money) do assets[cid] = v anames[cid] = mnames[cid] end
    for cid, v in pairs(totals) do assets[cid] = (assets[cid] or 0) + v anames[cid] = anames[cid] or names[cid] end
    -- 物件（vvil_property）: 元の値段で数える。まだ受け取っていない買収の代金も足す
    if GetResourceState('vvil_property') ~= 'missing' then
        for _, r in ipairs(MySQL.query.await([[SELECT citizenid, SUM(v) AS v FROM (
            SELECT owner AS citizenid, base_price AS v FROM vvil_property UNION ALL SELECT citizenid, amount FROM vvil_property_owed) t GROUP BY citizenid]]) or {}) do
            if assets[r.citizenid] then assets[r.citizenid] = assets[r.citizenid] + math.floor(tonumber(r.v) or 0) end
        end
    end
    if GetResourceState('vvil_loan') ~= 'missing' then
        for _, r in ipairs(MySQL.query.await('SELECT citizenid, owed FROM vvil_loans') or {}) do
            if assets[r.citizenid] then assets[r.citizenid] = assets[r.citizenid] - (tonumber(r.owed) or 0) end
        end
    end
    local top, rich, total = topOf(totals, names), topOf(money, mnames), topOf(assets, anames)
    local month, monthLabel, last, lastLabel = updateSeason(assets, anames)
    local earned, enames = {}, {}
    for _, r in ipairs(MySQL.query.await('SELECT citizenid, name, last_assets - start_assets AS earned FROM vvil_rank_season WHERE season = ? AND last_assets > start_assets', { os.date('%Y-%m') }) or {}) do
        earned[r.citizenid], enames[r.citizenid] = tonumber(r.earned) or 0, r.name
    end
    updateTitles(earned, enames)

    -- ランクも出す
    local ids, seen = {}, {}
    for _, list in ipairs({ top, rich, total, month, last }) do
        for _, e in ipairs(list) do
            if not seen[e.cid] then seen[e.cid] = true ids[#ids + 1] = e.cid end
        end
    end
    local pts = {}
    if #ids > 0 then
        local pr = MySQL.query.await(('SELECT identifier, points FROM gg_studio_casino WHERE identifier IN (%s)'):format(string.rep('?', #ids, ',')), ids) or {}
        for _, r in ipairs(pr) do pts[r.identifier] = tonumber(r.points) or 0 end
    end
    for _, list in ipairs({ top, rich, total, month, last }) do
        for _, e in ipairs(list) do
            local t = tierOf(pts[e.cid] or 0)
            e.tier = t and t.id or nil
            e.cid = nil
        end
    end
    GlobalState.vvil_rank = { updated = os.time(), rows = top, money = rich, total = total,
        month = month, monthLabel = monthLabel, last = last, lastLabel = lastLabel }
end

-- ボードの置き場所（管理者が決めたもの）
local function loadBoard()
    local saved = GetResourceKvpString('board')
    local ok, b = pcall(json.decode, saved or '')
    GlobalState.vvil_rankboard = ok and type(b) == 'table' and b or nil
end

lib.addCommand('rankboard', {
    help = 'ランキングボードを置く（見ている壁に貼り付く。reset で初期の場所に戻す）',
    params = { { name = 'reset', type = 'string', optional = true } },
    restricted = 'group.admin',
}, function(src, args)
    if args.reset == 'reset' then
        DeleteResourceKvp('board')
        GlobalState.vvil_rankboard = nil
        return
    end
    TriggerClientEvent('vvil_casinorank:place', src)
end)

RegisterNetEvent('vvil_casinorank:placed', function(b)
    local src = source
    if not IsPlayerAceAllowed(src, 'group.admin') and not IsPlayerAceAllowed(src, 'command.rankboard') then return end
    if type(b) ~= 'table' or not tonumber(b.x) or not tonumber(b.y) or not tonumber(b.z) or not tonumber(b.h) then return end
    local v = { x = b.x + 0.0, y = b.y + 0.0, z = b.z + 0.0, h = b.h + 0.0 }
    SetResourceKvp('board', json.encode(v))
    GlobalState.vvil_rankboard = v
    print(('[vvil_casinorank] ボードの場所: vec3(%.2f, %.2f, %.2f), heading %.1f'):format(v.x, v.y, v.z, v.h))
end)

CreateThread(function()
    loadBoard()
    loadTiers()
    local nextBoard = 0
    while true do
        refreshTiers()
        for _, s in ipairs(GetPlayers()) do applyTitle(tonumber(s)) end   -- 入ったばかりの人・キャラを変えた人にも付ける
        if os.time() >= nextBoard then
            refreshBoard()
            nextBoard = os.time() + Config.RefreshSeconds
        end
        for _, s in ipairs(GetPlayers()) do
            local ok, err = pcall(giveMonthly, tonumber(s))
            if not ok then print('[vvil_casinorank] 支給: ' .. tostring(err)) end
        end
        Wait(Config.TierRefreshSeconds * 1000)
    end
end)

-- gg_casino の設定を変えたら、このMODを読み込み直せばランクの名前とポイントも読み直す
