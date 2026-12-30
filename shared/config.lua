Config = {}

-- 'standalone', 'esx', or 'qb'
Config.Framework = 'esx'

-- 'cfx' uses the FiveM display name (GetPlayerName) while 'character' uses the framework for names
Config.NameSource = 'character'

-- theme colors for the squads menu
Config.MenuTheme = {
    accent = '#f5c379',
    accentText = '#21180d',
    background = '#22231f',
    sidebar = '#181916',
    surface = '#282924',
    input = '#1a1b19',
    border = '#343531',
    text = '#f0ede7',
    muted = '#b6b5ad'
}

-- optional if you dont wanna sync health or armor values (other members wont see your health and armor)
Config.SyncHealth = true
Config.SyncArmor = true

-- max dist in meters for squad blips, if you wanna disable blips set it to 0
Config.BlipDistance = 250

-- max camera raycast distance for squad pings, set to 0 to disable pings
Config.PingDistance = 500

-- max pings per player
Config.MaxPingsPerPlayer = 8
