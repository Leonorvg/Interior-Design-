"""Builds PasteIntoStudio.lua: paste it into Roblox Studio's Command Bar
(View -> Command Bar), press Enter, and every game script is created.
Usage: python3 build_installer.py"""
import os

ROOT = os.path.dirname(os.path.abspath(__file__))

def long_string(code):
    level = 1
    while ("]" + "=" * level + "]") in code:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{code}]{eq}]"

def entries(path, parent_var):
    out = []
    for fn in sorted(os.listdir(os.path.join(ROOT, path))):
        with open(os.path.join(ROOT, path, fn), encoding="utf-8") as f:
            code = f.read()
        if fn.endswith(".server.luau"):
            cls, name = "Script", fn[:-len(".server.luau")]
        elif fn.endswith(".client.luau"):
            cls, name = "LocalScript", fn[:-len(".client.luau")]
        elif fn.endswith(".luau"):
            cls, name = "ModuleScript", fn[:-len(".luau")]
        else:
            continue
        out.append(f'make("{cls}", "{name}", {parent_var}, {long_string(code)})')
    return "\n".join(out)

lua = f'''-- Furniture Heist installer.
-- 1) In Roblox Studio open a new Baseplate place.
-- 2) View tab -> Command Bar.
-- 3) Paste this whole file into the Command Bar and press Enter.
-- 4) Press Play!
local function folder(name, parent)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function make(class, name, parent, source)
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
end
pcall(function() workspace.StreamingEnabled = false end)
pcall(function() game:GetService("Lighting").Technology = Enum.Technology.Future end)
local shared = folder("Shared", game:GetService("ReplicatedStorage"))
local server = folder("Server", game:GetService("ServerScriptService"))
local client = folder("Client", game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"))
{entries("src/shared", "shared")}
{entries("src/server", "server")}
{entries("src/client", "client")}
print("Furniture Heist installed! Press Play to try it.")
'''
out = os.path.join(ROOT, "PasteIntoStudio.lua")
with open(out, "w", encoding="utf-8") as f:
    f.write(lua)
print("Wrote", out)
