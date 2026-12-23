fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'vvil_casinorank'
description 'gg_casino の会員ランクを頭上の名前に出し、チップとお金の多い順を切り替えて見せるランキングボードをカジノに置く'
author 'Virtual Village'
version '1.10.0'

shared_scripts { '@ox_lib/init.lua', 'config.lua' }
client_scripts { 'client.lua', 'hud.lua' }
ui_page 'html/hud.html'
server_scripts { '@oxmysql/lib/MySQL.lua', 'server.lua' }

files { 'html/board.html', 'html/hud.html' }

dependencies { 'ox_lib', 'oxmysql', 'qbx_core', 'ox_inventory', 'gg_casino' }
