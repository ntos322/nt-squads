fx_version 'cerulean'
game 'gta5'
lua54 'on'

author 'NT'
description 'Squad system for ESX / QB'

dependencies { 'ox_lib', '/onesync' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua' }

client_scripts {
    'modules/blips/client/client.lua',
    'modules/squads/client/client.lua',
    'modules/exports/client/client.lua'
}
server_scripts {
    'modules/blips/server/server.lua',
    'modules/squads/server/server.lua',
    'modules/exports/server/server.lua'
}

ui_page 'web/build/index.html'

files {
    'web/build/index.html',
    'web/build/assets/*',
    'modules/blips/LICENSE',
    'modules/blips/ping.png'
}
