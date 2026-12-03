"""Builds AllScripts.txt: every game script in one copy-and-paste text file.
Usage: python3 build_scripts_txt.py"""
import os

ROOT = os.path.dirname(os.path.abspath(__file__))
SHARED = "ReplicatedStorage > Shared (Folder)"
SERVER = "ServerScriptService > Server (Folder)"
ORDER = [
    ("src/shared/Config.luau", "ModuleScript", "Config", SHARED),
    ("src/shared/Items.luau", "ModuleScript", "Items", SHARED),
    ("src/server/Main.server.luau", "Script", "Main", SERVER),
    ("src/server/World.luau", "ModuleScript", "World", SERVER),
    ("src/server/Decor.luau", "ModuleScript", "Decor", SERVER),
    ("src/server/Admin.luau", "ModuleScript", "Admin", SERVER),
    ("src/server/Leaderboards.server.luau", "Script", "Leaderboards", SERVER),
    ("src/server/Plots.luau", "ModuleScript", "Plots", SERVER),
    ("src/server/Conveyor.luau", "ModuleScript", "Conveyor", SERVER),
    ("src/server/Events.luau", "ModuleScript", "Events", SERVER),
    ("src/server/Combat.luau", "ModuleScript", "Combat", SERVER),
    ("src/server/Data.luau", "ModuleScript", "Data", SERVER),
    ("src/server/ItemBuilder.luau", "ModuleScript", "ItemBuilder", SERVER),
    ("src/server/Shop.luau", "ModuleScript", "Shop", SERVER),
    ("src/server/Trade.luau", "ModuleScript", "Trade", SERVER),
    ("src/client/Main.client.luau", "LocalScript", "Main", "StarterPlayer > StarterPlayerScripts"),
    ("src/client/Panels.client.luau", "LocalScript", "Panels", "StarterPlayer > StarterPlayerScripts"),
]
n = len(ORDER)
bar = "=" * 70
out = [bar, f"FURNITURE HEIST - ALL SCRIPTS ({n} scripts)", bar, "",
       "HOW TO SET UP IN ROBLOX STUDIO:",
       "1. Create a new Baseplate place.",
       "2. In the Explorer, right-click ReplicatedStorage > Insert Object > Folder. Name it: Shared",
       "3. Right-click ServerScriptService > Insert Object > Folder. Name it: Server",
       "4. For each script below: right-click the place it says, Insert Object > the TYPE it says,",
       "   rename it to the NAME it says (exactly, capital letters matter), delete what's inside,",
       "   and paste the code between the START and END lines.",
       "5. Optional, for the best look: click Lighting in the Explorer and set Technology to Future.",
       "6. Press Play.", ""]
for i, (path, cls, name, where) in enumerate(ORDER, 1):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        code = f.read().rstrip("\n")
    out += [bar, f"SCRIPT {i} of {n}", f"PUT IN:  {where}", f"TYPE:    {cls}", f"NAME:    {name}", bar,
            "----- START (copy below this line) -----", code, "----- END (copy above this line) -----", ""]
with open(os.path.join(ROOT, "AllScripts.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(out) + "\n")
print("Wrote AllScripts.txt")
