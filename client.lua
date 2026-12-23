-- ランキングボード: 壁掛けの大型テレビ（Config.Board.model）を置き、その画面（レンダーターゲット）に DUI（html/board.html）を描く。
-- 近づいたときだけ作る。屋外ビジョン（vvil_vision）と同じ方式
local dui, txd = nil, nil
-- 貼り紙（テクスチャ）は DUI を作り直すたびに別の名前にする。同じ名前だと作り直せず、前の DUI の絵が残る
local TXD, TEX, serial = 'vvil_rankboard', nil, 0

local editing -- /rankboard で置き場所を決めている間の下書き { c = vec3, h = 向き }
local tv -- 置いたテレビ

-- 今の置き場所（中心, 向き）。決めている間は下書き
local function board()
    if editing and editing.c then return editing.c, editing.h end
    local b = GlobalState.vvil_rankboard
    if b then return vec3(b.x, b.y, b.z), b.h end
    return Config.Board.coords, Config.Board.heading
end

-- テレビを置く（画面が heading の向きを向くように。モデルの正面が逆なら Config.Board.turn で回す）
local function placeTv(c, h)
    if not tv or not DoesEntityExist(tv) then
        lib.requestModel(Config.Board.model, 10000)
        tv = CreateObjectNoOffset(Config.Board.model, c.x, c.y, c.z, false, false, false)
        SetModelAsNoLongerNeeded(Config.Board.model)
        SetEntityCollision(tv, false, false)
        FreezeEntityPosition(tv, true)
    end
    SetEntityCoordsNoOffset(tv, c.x, c.y, c.z, false, false, false)
    SetEntityHeading(tv, (h + (Config.Board.turn or 0.0)) % 360.0)
end

-- 置き場所が変わったらテレビを動かす
AddStateBagChangeHandler('vvil_rankboard', 'global', function()
    SetTimeout(0, function()
        if tv and DoesEntityExist(tv) and not editing then
            local c, h = board()
            placeTv(c, h)
        end
    end)
end)

local function send(msg)
    if dui then SendDuiMessage(dui, json.encode(msg)) end
end

local function sendRank()
    local r = GlobalState.vvil_rank
    if not r then return end
    local function rowsOf(list)
        local rows = {}
        for i, e in ipairs(list or {}) do
            local m = e.tier and Config.Marks[e.tier]
            rows[i] = { name = e.name, amount = e.amount, mark = m and m.mark, color = m and m.color }
        end
        return rows
    end
    send({ type = 'rank', rows = rowsOf(r.rows), money = rowsOf(r.money), total = rowsOf(r.total), month = rowsOf(r.month), last = rowsOf(r.last), monthLabel = r.monthLabel, lastLabel = r.lastLabel, updated = r.updated, switch = Config.SwitchSeconds, chipUnit = Config.ChipUnit })
end

AddStateBagChangeHandler('vvil_rank', 'global', function() SetTimeout(0, sendRank) end)

local starting = false
local function start()
    -- 描画のループと置き場所決めの両方から呼ばれるので、二重に作らない
    if dui or starting then return end
    starting = true
    dui = CreateDui(('nui://%s/html/board.html'):format(GetCurrentResourceName()), 1280, 720)
    while not IsDuiAvailable(dui) do Wait(50) end
    txd = txd or CreateRuntimeTxd(TXD)
    serial = serial + 1
    TEX = 'board' .. serial
    CreateRuntimeTextureFromDuiHandle(txd, TEX, GetDuiHandle(dui))
    starting = false
    SetTimeout(1500, sendRank)
end

local function stop()
    if dui then DestroyDui(dui) dui = nil end
    TEX = nil
    if tv and DoesEntityExist(tv) then DeleteEntity(tv) end
    tv = nil
    if IsNamedRendertargetRegistered(Config.Board.renderTarget) then ReleaseNamedRendertarget(Config.Board.renderTarget) end
end

CreateThread(function()
    while true do
        local c, h = board()
        local d = #(GetEntityCoords(cache.ped) - c)
        if d < Config.Board.showDistance then
            if not dui then
                start()
                placeTv(c, h)
            end
            if TEX and tv then
                if not IsNamedRendertargetRegistered(Config.Board.renderTarget) then RegisterNamedRendertarget(Config.Board.renderTarget, false) end
                if not IsNamedRendertargetLinked(Config.Board.model) then LinkNamedRendertarget(Config.Board.model) end
                SetTextRenderId(GetNamedRendertargetRenderId(Config.Board.renderTarget))
                SetScriptGfxDrawOrder(4)
                SetScriptGfxDrawBehindPausemenu(true)
                DrawSprite(TXD, TEX, 0.5, 0.5, 1.0, 1.0, 0.0, 255, 255, 255, 255)
                SetTextRenderId(GetDefaultScriptRendertargetRenderId())
            end
            Wait(0)
        else
            if dui and d > Config.Board.showDistance + 10.0 then stop() end
            Wait(500)
        end
    end
end)

-- 管理者の /rankboard: 見ている壁に下書きを貼り付けて動かし、E で決める
local function camRay(dist)
    local from = GetGameplayCamCoord()
    local rot = GetGameplayCamRot(2)
    local rx, rz = math.rad(rot.x), math.rad(rot.z)
    local dir = vec3(-math.sin(rz) * math.abs(math.cos(rx)), math.cos(rz) * math.abs(math.cos(rx)), math.sin(rx))
    local to = from + dir * dist
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, cache.ped, 7)
    local _, hit, pos, normal = GetShapeTestResult(ray)
    return hit == 1, pos, normal, from, dir
end

RegisterNetEvent('vvil_casinorank:place', function()
    if editing then return end
    editing = { lift = 0.0 }
    lib.showTextUI('[マウスホイール] 高さ  \n[E] ここに決める  \n[右クリック / Backspace] やめる', { position = 'right-center' })
    CreateThread(function()
        while editing do
            for _, ctl in ipairs({ 14, 15, 16, 17, 24, 25, 37, 38, 44, 140, 141, 142, 177, 199, 200, 241, 242, 257, 263 }) do DisableControlAction(0, ctl, true) end
            if IsDisabledControlJustPressed(0, 241) or IsDisabledControlJustPressed(0, 15) then editing.lift = editing.lift + 0.05 end
            if IsDisabledControlJustPressed(0, 242) or IsDisabledControlJustPressed(0, 14) then editing.lift = editing.lift - 0.05 end

            local hit, pos, normal, from, dir = camRay(25.0)
            local flat = vec3(normal.x, normal.y, 0.0)
            if hit and #flat > 0.5 then
                -- 壁: 面から少し浮かせ、正面を壁の外に向ける
                flat = flat / #flat
                editing.c = vec3(pos.x, pos.y, pos.z + editing.lift) + flat * (Config.Board.wallGap or 0.05)
                editing.h = math.deg(math.atan(-flat.x, flat.y)) % 360.0
            else
                -- 壁が見つからないとき（床・空など）は目の前 3m に、こちら向きで
                local p = from + dir * 3.0
                editing.c = vec3(p.x, p.y, p.z + editing.lift)
                editing.h = (GetGameplayCamRot(2).z + 180.0) % 360.0
            end
            -- 下書きとしてテレビを動かす（遠くて DUI がまだなければ作る）
            if not dui then start() end
            placeTv(editing.c, editing.h)

            if IsDisabledControlJustPressed(0, 38) then  -- E
                local e = editing
                editing = nil
                lib.hideTextUI()
                TriggerServerEvent('vvil_casinorank:placed', { x = e.c.x, y = e.c.y, z = e.c.z, h = e.h })
                lib.notify({ title = 'ランキングボード', description = 'ここに置きました。全員に見えます（/rankboard reset で初期の場所に戻せます）', type = 'success' })
            elseif IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 177) then  -- 右クリック / Backspace
                editing = nil
                local c, h = board()
                placeTv(c, h)
                lib.hideTextUI()
                lib.notify({ title = 'ランキングボード', description = '置くのをやめました', type = 'inform' })
            end
            Wait(0)
        end
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then
        stop()
        if editing then lib.hideTextUI() end
    end
end)
