# Furniture Heist (Roblox)

**Decorate your room. Steal everyone else's furniture.**

An original Roblox tycoon built around the mechanics trending on Roblox
right now:

| Trend | How Furniture Heist does it |
| --- | --- |
| Conveyor drops + base stealing | Furniture slides down a central conveyor. Buy it, display it in your room, and sneak into other rooms to steal theirs. |
| Rarities & secrets | Common → Uncommon → Rare → Epic → Legendary → Mythic → **Secret** (Space Pod Bed, Infinity Couch, Black Hole Beanbag, Rainbow Unicorn Bed). |
| Mutations | Gold x2, Diamond x3, Rainbow x5 (animated), Cosmic x10. Mutations multiply both price and income. |
| Weather / server events | Golden Hour, Disco Night, Meteor Shower, Luck Rush, Money Rain, Double Income, Speed Frenzy, Secret Storm, Clearance Sale. Each one changes the lighting and boosts drops. |
| Idle income | Every item makes cash each second. Step on the green pad behind it to collect. |
| Defend your base | Lock pad (45s laser door) and a **Bonk Bat** that makes thieves drop what they're carrying. |
| Rebirths & floors | Reset for +50% income per rebirth, and every rebirth adds a new floor (10 more slots) to your room. Max 25. |
| Upgrades & crates | Cash shop with permanent upgrades and Basic / Golden / Cosmic lucky crates. Optional Robux Game Passes. |
| Index | Collection book of every item + mutation. New discoveries pay cash; completing it gives +25% income. |
| Trading | Request, offer items, both ready, 3-second countdown, validated swap. |
| Leaderboards | All-time top 10 boards for Most Money, Most Rebirths and Most Time Played. |

Everything, including the map, the 26 furniture models and the UI, is built
from parts in code. No uploaded assets are needed.

## Setup

### Update an existing game (one line)

Paste this into Studio's **View → Command Bar** and press Enter. It
downloads `PasteIntoStudio.lua` from this branch and replaces only the
script folders (anything built in Workspace is kept):

```lua
local H=game:GetService("HttpService") local was=H.HttpEnabled H.HttpEnabled=true local ok,src=pcall(H.GetAsync,H,"https://raw.githubusercontent.com/leonorvg/interior-design-/refs/heads/claude/festive-clarke-haskxv/roblox/furniture-heist/PasteIntoStudio.lua",true) H.HttpEnabled=was if ok then loadstring(src)() else warn("Download failed: "..tostring(src)) end
```

See `UpdateMyGame.txt` for step-by-step instructions, admin commands,
Game Pass setup and music.

### Easiest: open the ready-made place file

Download `FurnitureHeist.rbxlx` from this folder and double-click it, or use
**File → Open from File** in Roblox Studio. Press **Play** to test.
If you change the code in `src/`, run `python3 build_place.py` to rebuild it.

### Or: paste one file into Studio

Open `PasteIntoStudio.lua`, copy all of it, and paste it into Studio's
**View → Command Bar**, then press Enter. Every script is created for you.
Rebuild it after code changes with `python3 build_installer.py`.

### Option A: Rojo

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/)
   and the Rojo Studio plugin.
2. Run:
   ```bash
   cd roblox/furniture-heist
   rojo serve
   ```
3. In Roblox Studio, open a new **Baseplate** place, click **Rojo → Connect**,
   then press **Play**.

To produce a standalone place file instead:
`rojo build -o FurnitureHeist.rbxlx`, then open it in Studio.

### Option B: Copy and paste (no tools)

In Studio, recreate this structure, pasting each file's contents:

```
ReplicatedStorage
└─ Shared (Folder)
   ├─ Config  (ModuleScript)  ← src/shared/Config.luau
   └─ Items   (ModuleScript)  ← src/shared/Items.luau
ServerScriptService
└─ Server (Folder)
   ├─ Main        (Script)        ← src/server/Main.server.luau
   ├─ World       (ModuleScript)  ← src/server/World.luau
   ├─ Plots       (ModuleScript)  ← src/server/Plots.luau
   ├─ Conveyor    (ModuleScript)  ← src/server/Conveyor.luau
   ├─ Events      (ModuleScript)  ← src/server/Events.luau
   ├─ Combat      (ModuleScript)  ← src/server/Combat.luau
   ├─ Data        (ModuleScript)  ← src/server/Data.luau
   ├─ ItemBuilder (ModuleScript)  ← src/server/ItemBuilder.luau
   ├─ Decor       (ModuleScript)  ← src/server/Decor.luau
   ├─ Admin       (ModuleScript)  ← src/server/Admin.luau
   └─ Leaderboards (Script)       ← src/server/Leaderboards.server.luau
StarterPlayer
└─ StarterPlayerScripts
   └─ Main (LocalScript)          ← src/client/Main.client.luau
```

### Publishing checklist

- **Game Settings → Security → Enable Studio Access to API Services** if you
  want saving to work while testing in Studio.
- **Max players: 8.** There are 8 rooms. Extra players can still buy and
  steal, but they have no room.

## How to play

1. You spawn in your own room. Walk to the conveyor and press **E** on
   furniture to buy it. It hops off the belt and walks slowly to your room.
   Until it gets there, anyone else can **snipe** it by buying it from under
   you (you get your money back).
2. Each piece earns cash every second. Step on the **green pad** behind it to
   collect.
3. Walk into someone else's room and **hold E** on their furniture to steal
   it. You're slowed while carrying it. Reach your own room to keep it.
4. When someone is stealing from you, chase them and hit them with the
   **Bonk Bat**. The item flies back home.
5. Step on the **red pad** by your door to lock your room for 45 seconds.
6. Rebirth (left-side button) once you're rich, for a permanent income boost.

## Admin commands

The game's owner can use these in chat, in the live game too (everyone can in
Studio). To give other people admin, add their username to the `ADMINS` list at the
top of `src/server/Admin.luau`.

| Command | Effect |
| --- | --- |
| `/give 1m` | Give yourself cash (`1k`, `5m`, `2b`...) |
| `/give 500k Name` | Give another player cash |
| `/give item InfinityCouch Cosmic` | Give yourself furniture (mutation optional, add a name to give someone else) |
| `/give rebirth 2` | Give rebirths |
| `/event Meteor Shower` | Start an event (or `/event` for a random one) |
| `/drop InfinityCouch Cosmic` | Put a specific item on the conveyor |
| `/cmds` | List the commands in-game |

Item names are the keys in
`src/shared/Items.luau` or the display name (e.g. `/give item hot tub`).

## Tuning

All balance numbers, including prices, drop weights, mutation odds, event
lengths, lock time, rebirth cost and walk speeds, are in
`src/shared/Config.luau` and `src/shared/Items.luau`.
