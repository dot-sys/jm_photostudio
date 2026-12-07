fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'jm_photostudio'
author 'jm'
version '1.0.0'

dependencies { 'vorp_core', 'vorp_inventory' }

shared_scripts {
    'config.lua',
    'locale.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    'config_server.lua',
    'server/main.lua'
}

-- data_file takes no globs; one ytyp per backdrop (tools/build_backdrop.py)
data_file 'DLC_ITYP_REQUEST' 'stream/jm_ps_backdrop_white.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/jm_ps_backdrop_grey.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/jm_ps_backdrop_drape.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/jm_ps_backdrop_sky.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/jm_ps_backdrop_landscape.ytyp'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/css/style.css',
    'html/js/*.js'
}
