"""Builds FurnitureHeist.rbxlx from src/ without needing Rojo.
Usage: python3 build_place.py"""
import os
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.abspath(__file__))
ref = [0]

def nid():
    ref[0] += 1
    return f"RBX{ref[0]}"

def src(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        code = f.read()
    return "<![CDATA[" + code.replace("]]>", "]]]]><![CDATA[>") + "]]>"

def item(cls, name, children="", source=None):
    props = f'<string name="Name">{escape(name)}</string>'
    if source is not None:
        props += f'<ProtectedString name="Source">{src(source)}</ProtectedString>'
    return f'<Item class="{cls}" referent="{nid()}"><Properties>{props}</Properties>{children}</Item>\n'

def folder_children(path):
    out = ""
    for fn in sorted(os.listdir(os.path.join(ROOT, path))):
        rel = f"{path}/{fn}"
        if fn.endswith(".server.luau"):
            out += item("Script", fn[:-len(".server.luau")], source=rel)
        elif fn.endswith(".client.luau"):
            out += item("LocalScript", fn[:-len(".client.luau")], source=rel)
        elif fn.endswith(".luau"):
            out += item("ModuleScript", fn[:-len(".luau")], source=rel)
    return out

def raw_item(cls, props, children=""):
    return f'<Item class="{cls}" referent="{nid()}"><Properties>{props}</Properties>{children}</Item>\n'

body = (
    raw_item("Workspace", '<string name="Name">Workspace</string><bool name="StreamingEnabled">false</bool>')
    + raw_item("Lighting", '<string name="Name">Lighting</string><token name="Technology">4</token>')
    +     item("ReplicatedStorage", "ReplicatedStorage", item("Folder", "Shared", folder_children("src/shared")))
    + item("ServerScriptService", "ServerScriptService", item("Folder", "Server", folder_children("src/server")))
    + item("StarterPlayer", "StarterPlayer",
           item("StarterPlayerScripts", "StarterPlayerScripts", item("Folder", "Client", folder_children("src/client"))))
)
xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
       'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
       + body + "</roblox>\n")
out = os.path.join(ROOT, "FurnitureHeist.rbxlx")
with open(out, "w", encoding="utf-8") as f:
    f.write(xml)
print("Wrote", out)
