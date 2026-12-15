#!/usr/bin/env python3
"""Baut aus src/ zwei Roblox-Dateien (ohne Rojo):
  build/OpenWorldUpdate_Testwelt.rbxlx    – sofort spielbarer Test-Place
  build/OpenWorldUpdate_Installieren.rbxmx – Ordner zum Reinziehen in ServerScriptService
"""
import os, sys, html

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "build")
ref_counter = [0]

def ref():
    ref_counter[0] += 1
    return "RBX%08X" % ref_counter[0]

def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"

def item(cls, props, children=()):
    p = "".join(props)
    c = "".join(children)
    return f'<Item class="{cls}" referent="{ref()}"><Properties>{p}</Properties>{c}</Item>'

def s(name, value):
    return f'<string name="{name}">{html.escape(value)}</string>'

def b(name, value):
    return f'<bool name="{name}">{"true" if value else "false"}</bool>'

def tok(name, value):
    return f'<token name="{name}">{value}</token>'

def v3(name, x, y, z):
    return f'<Vector3 name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z></Vector3>'

def cf(name, x, y, z):
    return (f'<CoordinateFrame name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>'
            '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12>'
            '<R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')

def color(name, r, g, bl):
    return f'<Color3uint8 name="{name}">{0xFF000000 | (r << 16) | (g << 8) | bl}</Color3uint8>'

def script_item(path, name):
    with open(path, encoding="utf-8") as f:
        src = f.read()
    if name.endswith(".server.lua"):
        cls, n = "Script", name[:-len(".server.lua")]
    elif name.endswith(".client.lua"):
        cls, n = "LocalScript", name[:-len(".client.lua")]
    else:
        cls, n = "ModuleScript", name[:-len(".lua")]
    return item(cls, [s("Name", n), f'<ProtectedString name="Source">{cdata(src)}</ProtectedString>'])

def folder_item(path, name):
    children = []
    for entry in sorted(os.listdir(path)):
        full = os.path.join(path, entry)
        if os.path.isdir(full):
            children.append(folder_item(full, entry))
        elif entry.endswith(".lua"):
            children.append(script_item(full, entry))
    return item("Folder", [s("Name", name)], children)

def part(name, pos, size, rgb, cls="Part", material=None, extra=()):
    props = [s("Name", name), b("Anchored", True), cf("CFrame", *pos), v3("size", *size),
             color("Color3uint8", *rgb), tok("TopSurface", 3 if cls == "Part" else 0), tok("BottomSurface", 0)]
    if material is not None:
        props.append(tok("Material", material))
    props.extend(extra)
    return item(cls, props)

def wrap(items):
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
            'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
            + "".join(items) + "</roblox>")

def build_place():
    # Boden: Kacheln über die ganze Karte (MapBounds -1700..1700 / -1700..2300)
    ground = []
    GRASS = (104, 196, 86)
    for gx in range(-1700, 1700, 850):
        for gz in range(-1700, 2300, 1000):
            ground.append(part("Ground", (gx + 425, -2, gz + 500), (850, 4, 1000), GRASS, material=256))
    # Biome farbig markieren (flache Platten, Studs-Optik)
    biomes = [
        ("Wald", -950, -800, 900, 820, (46, 120, 60)),
        ("Bluetenhain", 900, -820, 860, 780, (120, 186, 96)),
        ("Tempelruinen", 1150, 200, 720, 760, (64, 140, 110)),
        ("Steinberge", 0, -1250, 900, 640, (150, 150, 156)),
        ("Vulkan", -1150, 250, 780, 820, (70, 50, 52)),
        ("Wueste", 850, 1000, 900, 800, (226, 196, 130)),
        ("Suedgebirge", -350, 1150, 1100, 380, (120, 116, 112)),
    ]
    for name, x, z, sx, sz, rgb in biomes:
        ground.append(part("Biom_" + name, (x, 0.1, z), (sx, 0.2, sz), rgb, material=256))
    # Lobby: eigene Plattform außerhalb der Open World
    lobby = [
        part("LobbyFloor", (0, -1, -2250), (220, 2, 220), (88, 84, 110), material=256),
        part("LobbySpawn", (0, 0.5, -2170), (12, 1, 12), (255, 255, 255), cls="SpawnLocation",
             extra=[b("Neutral", True), b("AllowTeamChangeOnTouch", False), '<int name="Duration">0</int>']),
    ]
    ws = item("Workspace", [s("Name", "Workspace"), b("StreamingEnabled", True)],
              [item("Folder", [s("Name", "Testwelt")], ground + lobby)])
    rs = item("ReplicatedStorage", [s("Name", "ReplicatedStorage")], [folder_item(os.path.join(SRC, "shared"), "Shared")])
    sss = item("ServerScriptService", [s("Name", "ServerScriptService")], [folder_item(os.path.join(SRC, "server"), "OpenWorldServer")])
    sp = item("StarterPlayer", [s("Name", "StarterPlayer")], [
        item("StarterPlayerScripts", [s("Name", "StarterPlayerScripts")], [folder_item(os.path.join(SRC, "client"), "OpenWorldClient")])
    ])
    return wrap([ws, rs, sss, sp])

def build_model():
    inst = os.path.join(ROOT, "installer", "Installer.server.lua")
    root = item("Folder", [s("Name", "OpenWorldUpdate")], [
        script_item(inst, "Installer.server.lua"),
        folder_item(os.path.join(SRC, "shared"), "Shared"),
        folder_item(os.path.join(SRC, "server"), "OpenWorldServer"),
        folder_item(os.path.join(SRC, "client"), "OpenWorldClient"),
    ])
    return wrap([root])

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "OpenWorldUpdate_Testwelt.rbxlx"), "w", encoding="utf-8") as f:
        f.write(build_place())
    with open(os.path.join(OUT, "OpenWorldUpdate_Installieren.rbxmx"), "w", encoding="utf-8") as f:
        f.write(build_model())
    print("ok", os.listdir(OUT))
