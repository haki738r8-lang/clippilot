# Open-World-Update (Roblox / Luau)

Rojo-Projekt mit allen Systemen des Updates. Alles ist server-autoritativ (Währung, Käufe, Schaden,
Beute, Teleports), alle Remotes werden geprüft und gedrosselt.

## Hierarchie in Roblox Studio

```
ReplicatedStorage
 └─ Shared                      (src/shared)
     ├─ Config/  Bosses, Cards, Golems, Ranks, Shop, World
     ├─ Rigs/    ModelBuilder, BossRigs, GolemRigs, ProceduralAnimator
     ├─ UI/      UI (Baukasten), RankIcon (3D-Rangembleme)
     ├─ Net, VFX, TextSanitizer
 └─ OpenWorldRemotes            (wird zur Laufzeit erzeugt)
 └─ BossStatus / WorldStatus    (Laufzeit, für Karte + Boss-Leiste)
ServerScriptService
 └─ OpenWorldServer             (src/server)
     ├─ Main.server.lua
     ├─ Services/  PlayerData, Economy, RankService, CardService, ShopService,
     │             TeleporterService, PvPRequestService, WorldCleanup, WorldBuilder,
     │             BossService, BossAttacks, GolemService
     └─ Util/      Anchors, RateLimiter
StarterPlayer/StarterPlayerScripts
 └─ OpenWorldClient             (src/client)
     ├─ Main.client.lua
     └─ Controllers/ ClientState, UiCleanup, Teleport, Hud, Shop, CardOpening, Rank,
                     Map, PvPRequest, Boss, Golem, RigAnimation
Workspace (Laufzeit)
 └─ OpenWorldGenerated  (Lobby-Portale, Boss-Arenen, Schlucht, Himmelsinseln)
 └─ OpenWorldBosses, SpawnGolems, ClientVFX
 └─ WorldAnchors        (optional, eigene Positionen – siehe unten)
```

## Einbau (ohne Programmieren)

**Fertige Dateien in `build/`:**

| Datei | Wofür |
|---|---|
| `OpenWorldUpdate_Installieren.rbxm` | In **dein Spiel**: Datei in Studio in den Explorer auf **ServerScriptService** ziehen. Fertig. |
| `OpenWorldUpdate_Testwelt.rbxl` | Eigene Testwelt zum direkten Ausprobieren (Datei in Studio öffnen, Play drücken). |

Einmalig in Studio: Game Settings > Security > **Enable Studio Access to API Services** anschalten
(sonst kann Studio nicht speichern; im veröffentlichten Spiel funktioniert es immer).

Alles andere passiert automatisch:
- **Währung:** vorhandene leaderstats (Coins/Münzen/Cash/Gems/Edelsteine …) werden erkannt und benutzt,
  sonst eigenes gespeichertes Konto.
- **Boss-Schaden:** zählt mit jedem Kampfsystem (creator-Tag, Attribut oder nächster Spieler).
- **PvP-Kills:** geben automatisch Rangpunkte (Farm-Schutz eingebaut).
- **Teleporter:** auch eure ALTEN Teleporter werden abgesichert (Teleport-Guard: lädt das Ziel,
  hält den Spieler fest bis Boden da ist, fängt Abstürze nach dem Teleport ab).
- **Portal-Ziele:** fehlen PvP-/Ranked-Ziele, sucht das Spiel passende Orte in eurer Map
  (z. B. „PvPArena“) oder baut eigene Arenen mit Rückportal zur Lobby.
- **Alte PvP-Anfrage-Fenster und kaputte Boss-Titel** werden automatisch ersetzt bzw. bereinigt.

Neu bauen nach Code-Änderungen: `python3 tools/build_roblox_files.py`
(erzeugt XML-Varianten; Rojo: `rojo build -o OpenWorldUpdate.rbxl`).

### Optional: eigene Positionen
In `Workspace/WorldAnchors` Parts anlegen, um Orte zu überschreiben:
`LobbySpawn`, `Destination_PvP`, `Destination_OpenWorldPvP`, `Destination_Ranked`, `Destination_Lobby`,
`Destination_Canyon`, `BossSpawn_<BossId>`, `BiomeAnchor_<BiomeId>`, `PortalSpot_<PortalId>`.

## Fixes und neue Systeme

### Fixes
- **PvP-Anfrage-UI** neu: Karte mit Avatar, 3D-Rang, Countdown, Annehmen/Ablehnen (+ Y/N), klare
  Zustände, Tweens; ausgehende Anfrage als Status-Pille mit „Abbrechen“; eigener Prompt ausgeblendet.
- **Boss-Titel „▯ BOSS-QUEST • Moos-Golem“**: Emoji-Ersatzkästchen entfernt (TextSanitizer,
  UiCleanupController, saubere Boss-Namensschilder + neue Boss-Leiste).
- **Lichtreihen + „Fang“-Kugel („Blattling Fangen“)**: `WorldCleanup` entfernt Namen-/Tag-Treffer,
  freistehende Lichtsäulen (Heuristik) und Fang-Prompts samt kleinem Modell.
- **Himmelsinseln integriert**: Schlucht durch das Südgebirge, Klippe mit Aussicht, begehbarer
  Serpentinenweg, Sprungplattform, 5 Inseln mit Brücken, Truhen (6 h), Boss-Arena vorbereitet.
- **Kartenöffnung** wie Box-Opening (Truhe wackelt, Deckel fliegt, Karten schießen heraus).
- **Ränge** aus Einzelteilen als 3D-Embleme, Aufstiegs-Animation setzt sie Stück für Stück zusammen.
- **Shop-Leiste**: nur 4 Hauptkategorien mit einheitlichen Icons, Rest als Filter-Chips.
- **Teleporter-Bug (zurück in die Lobby)**: Streaming vor Ankunft, Verankerung bis der Client den
  Boden bestätigt, Sperre pro Spieler, 3 s Schutz, Ankunft nie in einer Teleporter-Zone, RespawnLocation.
- **Lobby-Portale** einheitlich im Steinbogen-Stil, Farbe je Modus (PvP rot, Open World PvP orange,
  Open World grün, Himmelsinseln blau, Ranked lila).

### Neu
- Rang **Special** (lila-goldener Stern) in Panel, Leiter, Rangliste, HUD, Aufstiegs-Animation.
- **3 Kaufkarten** (Astral, Glut, Goldenes Relikt) – ohne Hände, schwebend und drehend, Layouts
  Kreis/Sturm/Aufstieg, Aufdecken mit Seltenheits-Steigerung, Menge 1/2/5/10/20 oder frei (max. 50),
  Mengenrabatt, Server prüft Währung und Limit.
- **6 Weltbosse** (je Biom): Blütenmoos-Bestie, Geweih-Riese, Tempelspinne, Jaguarwächter,
  Magmagolem, Pyramidenwächter – je 3 Angriffe + Wutangriff, Telegraphen, Hitboxen, Phase 2,
  Cutscenes (Intro, Phase 2, Sieg), Beute nach Schadensanteil, Respawn.
- **Weltkarte** mit Zoom (Rad/Pinch/Buttons), Ziehen, Ebenen, Boss-Markern mit Tooltips, Golems live.
- **3 Golems** nur auf der Spawn-Map: Mooskröte (wandert), Moosbrocken (reitbar), Runenkoloss
  (durchquert die Map, Segen, Weisheiten, Schulter-Sitz) – jeweils mit Tagesbeute.

## Hinweise
- Der Google-Drive-Ordner war nicht zugänglich (privat). Die Referenzbilder aus dem Chat wurden
  umgesetzt; finale Fotos/Decals können über `ArtImageId` bzw. `Animations` eingetragen werden.
- Bosse/Golems werden prozedural aus Parts gebaut (Studs-Stil) und über `Motor6D.Transform`
  animiert. Eigene Meshes/Animationen können die Rigs jederzeit ersetzen.
