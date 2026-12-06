# ojail · street soccer + anti-cheat + OJail Hub

Repo con tres piezas independientes:

1. **Juego de fútbol de calle para Roblox** (server-authoritative): cancha, física custom del balón, chut con curva, stamina, marcador y **anti-cheat server-side**.
2. **OJail Hub** para ejecutores: hub único `loadstring`-ready, keyless, con 19 módulos y UI propia en español.
3. **Hitbox expander** standalone: script único `loadstring`-ready con UI configurable.

```
street-soccer-ojail/
├── default.project.json              Rojo mapping
├── loadstring/
│   ├── ojail-hub.lua                 hub completo (UI + 19 módulos)
│   └── hitbox-expander.lua           hitbox standalone
├── serve.ps1                         servidor local para loadstring
└── src/
    ├── shared/BallConfig.lua         ModuleScript (tuning + anti-cheat)
    ├── server/CourtBuilder.server.lua
    ├── server/BallService.server.lua
    ├── server/AntiCheat.lua          ModuleScript
    └── client/StreetSoccerClient.client.lua
```

## OJail Hub (loadstring)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/ojail-hub.lua"))()
```

- Keyless, un solo archivo, sin librería de UI externa.
- UI en español: pestañas **Combate**, **Movimiento**, **Alcance**, **Bypass** y **Sistema**.
- Botón flotante y arrastre táctil para móvil; ventana arrastrable en PC.
- 5 temas (Violeta, Cian, Lima, Rosa, Naranja), transparencia y notificaciones.
- Config persistente en `ojail_hub_v1.json` vía `writefile`/`readfile`.
- Re-ejecutar el loadstring destruye la instancia anterior (`getgenv().OJailHub`).

### Módulos

| módulo | qué hace |
|---|---|
| Auto Estirada | reacción humanizada, chequeo de arco, salto y rebote |
| Auto Entrada | entrada automática con rango, ángulo y predicción |
| Auto Regate | conduce el balón hacia el arco rival |
| Auto Disparo | potencia automática, curva, lado de ataque y animación |
| Auto Arquero | se posiciona bajo el arco y guarda solo |
| Velocidad | 34 studs/s por defecto, modo Bypass o WalkSpeed |
| Stamina Infinita | mantiene el ritmo de sprint sin barra |
| Impulso de Entrada | multiplica el impulso de las entradas |
| Impulso de Estirada | multiplica el impulso de las estiradas |
| Anti AFK | salto periódico contra la expulsión por inactividad |
| Alcance | caja delantera que jala el balón |
| Alcance de Cabeza | caja aérea para remates de cabeza |
| Alcance de Arquero | hitbox de arquero configurable |
| Bypass de Celebración | reproduce celebraciones sin poseerlas |
| Bypass de Regate | ejecuta regates especiales (Elastico, Rainbow, Nutmeg, Heel Chop, Stepover, Spin) |
| Cambia Camiseta | camiseta y color personalizados |
| Simula Ping | muestra y empuja un ping falso |
| Bypass de Gamepass | activa los tres bypass de una vez |
| Bypass Anti-Cheat | recorta impulsos al tope del servidor |

### Límites alineados con el anti-cheat

El servidor permite `SprintSpeed 23 × SpeedTolerance 1.5 + SpeedMargin 3 = 37.5 studs/s` y marca `WalkSpeed > 30`.

- Tope de velocidad por defecto: **36 studs/s**.
- Modo WalkSpeed con bypass: clampeado a **29**.
- Impulsos de entrada/estirada limitados por el tope y el `SnapshotInterval` de 0.4 s.
- Disparo global limitado a ~4.5 llamadas/s (`RemoteLimits.Shoot = 5`).
- El script no toca remotes de administración ni el estado del servidor: solo movimiento, cámara, UI y los remotes públicos `Shoot` / `Sprint`.

### Teclas

| acción | tecla por defecto |
|---|---|
| mostrar / ocultar UI | `RightShift` |
| Auto Estirada manual | `Q` |
| Auto Disparo manual | `F` |
| Velocidad | sin tecla |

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

Es un anti-cheat de gameplay server-side: no es un driver ni un anti-exploit de memoria. Detecta lo que mueve el personaje y lo que golpea remotes; el hub está calibrado para quedar por debajo de esos topes.

## Hitbox expander (loadstring)

Requisitos: ejecutor con `loadstring`, `game:HttpGet`, `gethui`/`getgenv` opcionales.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/hitbox-expander.lua"))()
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
loadstring(game:HttpGet("http://127.0.0.1:8080/loadstring/ojail-hub.lua"))()
```

### Publicado

https://github.com/leowyseduardo-dev/street-soccer-ojail

Push de actualizaciones:

```
git add -A
git commit -m "update"
git push
```
