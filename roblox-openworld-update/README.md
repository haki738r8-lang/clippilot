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

## Einrichtung

1. `rojo serve` im Ordner `roblox-openworld-update` und in Studio verbinden
   (oder `rojo build -o OpenWorldUpdate.rbxlx` und die Ordner in euer Place kopieren).
2. Game Settings → Security → **Enable Studio Access to API Services** (DataStores).
3. `Workspace.StreamingEnabled` darf an bleiben – der Teleporter-Fix ist dafür gebaut.
4. Optional: in `Workspace/WorldAnchors` Parts anlegen, um Positionen zu überschreiben:
   `LobbySpawn`, `Destination_PvP`, `Destination_OpenWorldPvP`, `Destination_Ranked`,
   `Destination_Canyon`, `BossSpawn_<BossId>` (z. B. `BossSpawn_Magmagolem`), `Biome_<BiomeId>`.

## Anbindung an euer bestehendes Spiel

| Was | Wo |
|---|---|
| Eigene Währung (leaderstats) | `Economy.Mode = "Leaderstats"` in `server/Services/Economy.lua` |
| Spieler-Schaden an Bossen | Waffen setzen den `creator`-Tag (ObjectValue) am Boss-Humanoid **oder** rufen `BossService.DamageBoss(player, model, amount)` |
| PvP-Sieg/Niederlage → Rangpunkte | `RankService.AddPoints(player, Ranks.PointSources.PvPWin)` |
| PvP-Match starten | `ServerStorage.PvPEvents.MatchAccepted` (BindableEvent: `from, to`) |
| Eigene Teleporter | Part mit Tag `Teleporter` + Attribute `Destination` (Anchor-Name), optional `PlaceId`, `Label`, `SpawnName` |
| Eigene HUD-Buttons | `ReplicatedStorage.OpenWorldUIBus.OpenShop / OpenMap / OpenRank:Fire()` |
| Special-Rang vergeben | `RankService.GrantSpecial(nil, player)` (bzw. `(admin, player)`, Admins in `RankService.AdminUserIds`); `Ranks.SpecialAdminOnly = true`, falls nur per Vergabe |
| Eigene Animationen | `Animations = { Walk = "rbxassetid://…" }` je Boss/Golem in der Config (sonst prozedural) |
| Karten-Fotos | als Decal hochladen und `ArtImageId` in `Config/Cards.lua` eintragen |
| Alte Boss-Quest-Anzeige ausblenden | `HIDE_OLD_BOSS_QUEST = true` in `UiCleanupController.lua` |

**Alte Systeme deaktivieren**, die ersetzt werden: altes PvP-Anfragefenster, alte Teleport-Skripte
(bzw. deren Teile mit Tag `Teleporter` versehen), alte Lichtsäulen/„Fang“-Kugel (werden zusätzlich
automatisch von `WorldCleanup` entfernt).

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
