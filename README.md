# ojail · street soccer + anti-cheat + hitbox expander

Repo con dos piezas independientes:

1. **Juego de fútbol de calle para Roblox** (server-authoritative): cancha, física custom del balón, chut con curva, stamina, marcador y **anti-cheat server-side**.
2. **Hitbox expander** para ejecutores: script único `loadstring`-ready con UI configurable.

```
street-soccer-ojail/
├── default.project.json              Rojo mapping
├── loadstring/
│   └── hitbox-expander.lua           script del ejecutor (UI incluida)
├── serve.ps1                         servidor local para loadstring
└── src/
    ├── shared/BallConfig.lua         ModuleScript (tuning + anti-cheat)
    ├── server/CourtBuilder.server.lua
    ├── server/BallService.server.lua
    ├── server/AntiCheat.lua          ModuleScript
    └── client/StreetSoccerClient.client.lua
```

## Juego — instalación manual en Studio

| archivo | destino en Studio |
|---|---|
| `src/shared/BallConfig.lua` | `ReplicatedStorage/BallConfig` — ModuleScript |
| `src/server/CourtBuilder.server.lua` | `ServerScriptService/CourtBuilder` — Script |
| `src/server/BallService.server.lua` | `ServerScriptService/BallService` — Script |
| `src/server/AntiCheat.lua` | `ServerScriptService/AntiCheat` — ModuleScript |
| `src/client/StreetSoccerClient.client.lua` | `StarterPlayer/StarterPlayerScripts/StreetSoccerClient` — LocalScript |

Play. `CourtBuilder` crea `Workspace.StreetCourt` solo si no existe (bórrala para reconstruirla).

### Rojo

```
rojo serve
```

`default.project.json` ya mapea la jerarquía de arriba.

## Anti-cheat

Todo vive en `Config.AntiCheat` (`src/shared/BallConfig.lua`).

| check | fuente |
|---|---|
| velocidad horizontal | snapshots cada `SnapshotInterval`; tope = `Movement.SprintSpeed` × `SpeedTolerance` + `SpeedMargin` |
| teleport | desplazamiento > `TeleportDistance` en un snapshot (las caídas verticales no cuentan) |
| fly | `MaxAirTime` segundos en el aire, o velocidad vertical > `MaxVerticalVelocity` |
| WalkSpeed mutado | propiedad > `SprintSpeed + 7` |
| flood de remotes | `RemoteLimits.Shoot` / `RemoteLimits.Sprint` llamadas por segundo |

`MaxFlags` flags dentro de `FlagWindow` disparan `Action` (`"kick"` o `"log"`). El tope de velocidad sale de `BallConfig`, nunca de `Humanoid.WalkSpeed` — un cliente puede replicar esa propiedad mutada y escalar el permiso.

API (`ServerScriptService/AntiCheat`):

```lua
AntiCheat.start(Config)
AntiCheat.watchRemote(remote, callsPerSecond)
AntiCheat.exempt(player)          -- staff / pruebas
AntiCheat.flagged(player)         -- consulta
AntiCheat.flag(player, "reason")  -- flag manual
AntiCheat.setCallback(function(player, reason, count) end)
```

Es un anti-cheat de gameplay server-side: no es un driver ni un anti-exploit de memoria. Detecta lo que mueve el personaje y lo que golpea remotes; un hitbox expander visual no lo dispara porque no toca el servidor.

## Hitbox expander (loadstring)

Requisitos: ejecutor con `loadstring`, `game:HttpGet`, `gethui`/`getgenv` opcionales.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/OWNER/REPO/main/loadstring/hitbox-expander.lua"))()
```

Opciones de UI: activar, tamaño uniforme 2–30 studs, ejes X/Y/Z, ignorar equipo, ignorar amigos, incluir NPCs, cuerpo completo (todas las `BasePart`), visualizar + transparencia, tecla de toggle, guardar config en JSON (`hitbox_expander_config.json` vía `writefile`), reset.

- Al desactivar o cerrar la UI restaura tamaños y transparencias originales.
- Reaplica cada `reapply` segundos, así aguanta respawns y sobreescrituras del dueño.
- Re-ejecutar el loadstring destruye la instancia anterior (`getgenv().HitboxExpander`).
- Solo cliente: no envía nada al servidor y no altera hitboxes usados por raycasts del servidor.

### Servido local (sin GitHub)

```powershell
powershell -ExecutionPolicy Bypass -File .\serve.ps1
```

Luego, en el ejecutor:

```lua
loadstring(game:HttpGet("http://127.0.0.1:8080/loadstring/hitbox-expander.lua"))()
```

### Publicar en GitHub

```
git remote add origin https://github.com/OWNER/REPO.git
git branch -M main
git push -u origin main
```

Reemplaza `OWNER/REPO` en la URL del loadstring.
