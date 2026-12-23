-- 画面の右上に、今月の稼ぎの自分の順位を出す
local KVP = 'vvil_casinorank:hudoff'
local on = GetResourceKvpString(KVP) ~= '1'
local rank, visible, page = nil, nil, false

local function push() if page then SendNUIMessage({ type = 'rank', rank = rank }) end end

local function ask()
    rank = lib.callback.await('vvil_casinorank:myrank', false) or rank
    push()
end

RegisterNUICallback('ready', function(_, cb) cb(1) page, visible = true, nil push() end)
RegisterNetEvent('vvil_casinorank:myrank', function(r) rank = r push() end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() rank = nil push() Wait(4000) ask() end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function() rank = nil push() end)

CreateThread(function()
    Wait(2500)
    if LocalPlayer.state.isLoggedIn then ask() end
    while true do
        -- 地図・メニュー・暗転中や、HUD を消しているときは出さない
        local show = on and rank ~= nil and LocalPlayer.state.isLoggedIn == true and not IsPauseMenuActive() and not IsHudHidden() and not IsScreenFadedOut()
        if page and show ~= visible then visible = show SendNUIMessage({ type = 'show', show = show }) end
        Wait(300)
    end
end)

RegisterCommand('rankhud', function()
    on = not on
    SetResourceKvp(KVP, on and '0' or '1')
    lib.notify({ title = '順位', type = 'inform', description = on and '右上に順位を出します。' or '右上の順位を消しました。/rankhud で戻せます。' })
end, false)
TriggerEvent('chat:addSuggestion', '/rankhud', '画面の右上の順位を、出す・消す')
