# NT Squads

Squads script for FiveM servers running OneSync. Open `/squads` to create a squad or join one, then use the squad HUD, nearby map blips, and world pings to stay together. Supports standalone servers, ESX, and QBCore.

![NT Squads menu showing the squad browser](./MenuShowcase.PNG)

## Features

- **Squad browser** with search, public or password-protected squads, and optional squad names. Squads reset when the resource restarts.
- **Squad HUD** with names, health, and armor. Each player can choose a corner, adjust the offsets, or hide the HUD from **HUD settings**.
- **Nearby map blips** using sprite `171`. Blips follow streamed-in squadmates using local entity positions.
- **Shared world pings** with off-screen direction arrows. Middle-click a surface to place a ping. Aim at one of your own pings and middle-click again to remove just that ping.

![NT Squads world ping showcase](./MarkerShowcase.PNG)

## Installation

1. Place this repo in your server's resources directory as `nt-squads`. The built UI is included in `web/build`.
2. Edit [`shared/config.lua`](./shared/config.lua). The included config uses ESX character names. For a standalone server, set `Config.Framework = 'standalone'` and `Config.NameSource = 'cfx'`.
3. Enable OneSync and load the resource after `ox_lib` and your selected framework.

   ```cfg
   set onesync on
   ensure ox_lib
   # For ESX, ensure es_extended before nt-squads.
   # For QBCore, ensure qb-core before nt-squads.
   ensure nt-squads
   ```

## Configuration

| Setting | What it controls |
| --- | --- |
| `Config.Framework` | `standalone`, `esx`, or `qb`. |
| `Config.NameSource` | `cfx` uses FiveM display names. `character` uses names from the selected framework and falls back to FiveM names when character data is unavailable. |
| `Config.MenuTheme` | Hex colors for the squads menu and its settings page. |
| `Config.SyncHealth` and `Config.SyncArmor` | Independently show and sync each stat. When both are disabled, the vitals sampler stays idle. |
| `Config.BlipDistance` | Maximum distance for map blips, in meters. Default `250`. Set to `0` to disable. |
| `Config.PingDistance` | Maximum ping placement raycast, in meters. Default `500`. Set to `0` to disable. |
| `Config.MaxPingsPerPlayer` | Maximum active pings per squad member. Default `8`. |

When enabled, vitals are sampled server-side every 500 ms while squads exist. The server sends changed values only to members of the affected squad. Ping placement and removal are relayed to the squad, and camera movement is handled locally.

## Lua exports

The [exports module](./modules/exports) provides read-only snapshots. A squad includes `id`, `name`, `locked`, `count`, and `members`. Member entries include `id` and `name`, plus `health` and `armor` when their sync options are enabled. Missing squads return `nil`, and missing member lists return an empty table.

### Client

```lua
local squad = exports['nt-squads']:GetCurrentSquad()
if squad then
    print(squad.name, squad.count)
end
```

| Export | Returns |
| --- | --- |
| `GetCurrentSquad()` | The local player's squad snapshot. |
| `GetCurrentSquadId()` | The local player's squad ID. |
| `GetSquadMembers()` | The local squad's member list. |
| `IsInSquad()` | Whether the local player belongs to a squad. |
| `IsSquadMember(serverId)` | Whether the given player belongs to the local player's squad. |

### Server

```lua
local squad = exports['nt-squads']:GetCurrentSquad(playerId)
local together = exports['nt-squads']:ArePlayersInSameSquad(playerId, otherPlayerId)
```

| Export | Returns |
| --- | --- |
| `GetCurrentSquad(playerId)` | The player's squad snapshot. |
| `GetCurrentSquadId(playerId)` | The player's squad ID. |
| `GetSquad(squadId)` | The requested squad snapshot. |
| `GetSquads()` | An array of squad summaries with `id`, `name`, `locked`, and `count`. |
| `GetSquadMembers(squadId)` | The requested squad's member list. |
| `IsInSquad(playerId)` | Whether the given player belongs to a squad. |
| `ArePlayersInSameSquad(firstPlayerId, secondPlayerId)` | Whether both players belong to the same squad. |

## Credits

The ping renderer was adapted from **ui-marker** by Sharon and Burgil.
