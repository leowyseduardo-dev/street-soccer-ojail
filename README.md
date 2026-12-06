# ojail · street soccer + anti-cheat + OJail Hub

Repo con cuatro piezas independientes:

1. **Juego de fútbol de calle para Roblox** (server-authoritative): cancha, física custom del balón, chut con curva, stamina, marcador y **anti-cheat server-side**.
2. **OJail Hub** para ejecutores: hub único `loadstring`-ready, keyless, con 19 módulos y UI propia en español.
3. **Hitbox expander** standalone: script único `loadstring`-ready con UI configurable.
4. **Movimiento CFrame** standalone: velocidad por CFrame sin hooks, sin remotes y sin escribir `AssemblyLinearVelocity`.
5. **Test mínimo CFrame**: script sin UI ni hooks para aislar si el ban viene del juego o del script.

```
street-soccer-ojail/
├── default.project.json              Rojo mapping
├── loadstring/
│   ├── ojail-hub.lua                 hub completo (UI + 19 módulos)
│   ├── ojail-anticheat-bypass.lua    movimiento CFrame standalone
│   ├── ojail-cframe-test.lua         test mínimo sin UI ni hooks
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

> `main` ya sirve esta versión. Si tu ejecutor o el CDN de GitHub te devuelve una copia vieja, usá el commit fijado:
> `https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/54089523544d2ee1810b49ddc28bf89fbf4c58e6/loadstring/ojail-hub.lua`

- Keyless, un solo archivo, sin librería de UI externa.
- UI en español: pestañas **Combate**, **Movimiento**, **Alcance**, **Bypass** y **Sistema**.
- Botón flotante y arrastre táctil para móvil; ventana arrastrable en PC.
- 5 temas (Violeta, Cian, Lima, Rosa, Naranja), transparencia y notificaciones.
- Config persistente en `ojail_hub_v2.json` vía `writefile`/`readfile`. La v1 no se carga: traía velocidad 34 y boosters encendidos.
- Re-ejecutar el loadstring destruye la instancia anterior (`getgenv().OJailHub`).

### Módulos

| módulo | qué hace |
|---|---|
| Auto Estirada | reacción humanizada, chequeo de arco, salto y rebote |
| Auto Entrada | entrada automática con rango, ángulo y predicción |
| Auto Regate | conduce el balón hacia el arco rival |
| Auto Disparo | potencia automática, curva, lado de ataque y animación |
| Auto Arquero | se posiciona bajo el arco y guarda solo |
| Velocidad | 26 studs/s por defecto, máximo 30, CFrame puro |
| Stamina Infinita | mantiene el ritmo de sprint sin barra |
| Impulso de Entrada | apagado: el impulso horizontal es el gatillo de ban más común |
| Impulso de Estirada | apagado por la misma razón |
| Anti AFK | salto periódico contra la expulsión por inactividad |
| Alcance | caja delantera que jala el balón |
| Alcance de Cabeza | caja aérea para remates de cabeza |
| Alcance de Arquero | hitbox de arquero configurable |
| Bypass de Celebración | reproduce celebraciones sin poseerlas |
| Bypass de Regate | ejecuta regates especiales (Elastico, Rainbow, Nutmeg, Heel Chop, Stepover, Spin) |
| Cambia Camiseta | camiseta y color personalizados |
| Simula Ping | muestra y empuja un ping falso |
| Bypass de Gamepass | activa los tres bypass de una vez |
| Movimiento CFrame | CFrame puro, base 16, sin hooks, sin remotes, sin tocar ALV |

### Límites y modo seguro

El servidor permite `SprintSpeed 23 × SpeedTolerance 1.5 + SpeedMargin 3 = 37.5 studs/s` y marca `WalkSpeed > 30`. El anti-cheat cliente del juego calcula `MAX = velocidad_base × 1.5 = 24` y llama `player:Kick("Speedhacks")` si la velocidad horizontal de `AssemblyLinearVelocity` supera ese valor.

La **1.2** sacó todo lo que la 1.1 agregaba y que el juego puede detectar al inyectar:

- **Sin hooks**: no hay `hookmetamethod`, ni `hookfunction`, ni hook de `Kick`.
- **Sin bloqueo de remotes**: no se reemplaza `FireServer` ni se corta el heartbeat del anti-cheat.
- **Sin desactivar scripts**: no se tocan `LocalScript` llamados `AntiCheat`.
- **Sin gobernador de posición**: no hay tirones de `CFrame` hacia atrás ni modo seguro de 10 s.
- **Sin escrituras a `AssemblyLinearVelocity`**: la base queda en `WalkSpeed 16` y el CFrame agrega `target - 16`.
- **Velocidad 26 por defecto**, máximo **30**. La 1.1 usaba 34 y los boosters 4x/3x; eso es lo que probablemente disparó el ban instantáneo.
- **Config nueva `ojail_hub_v2.json`**: no hereda la velocidad 34, los boosters ni los módulos que tenías guardados.
- **Velocidad desactivada al cargar**: el hub entra sin moverte. Si no te banea, activá Velocidad en 16 y subí de a 2.

La velocidad vertical y el aterrizaje forzado quedaron fuera del modo seguro: escribir `AssemblyLinearVelocity` vertical también es detectable.

### Teclas

| acción | tecla por defecto |
|---|---|
| mostrar / ocultar UI | `RightShift` |
| Auto Estirada manual | `Q` |
| Auto Disparo manual | `F` |
| Velocidad | sin tecla |

## Movimiento CFrame (loadstring)

Script independiente: no requiere el hub. Si el hub OJail ya está cargado, detecta `getgenv().OJailHub` y no hace nada para no sumar dos velocidades.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/ojail-anticheat-bypass.lua"))()
```

- 26 studs/s, base 16, máximo 30 en `CONFIG`.
- **Sin hooks, sin remotes, sin escribir `AssemblyLinearVelocity`.**
- Píldora arrastrable abajo a la izquierda: **CFRAME 26 · ACTIVO** o **HUB OJAIL · ACTIVO**.
- Para quitarlo: `getgenv().OJailCFrame.destroy()` o re-ejecutar.
- No promete proteger otros scripts: solo mueve por CFrame. Un script de física que suba `AssemblyLinearVelocity` no lo cubre.

## Test mínimo (loadstring)

Sin UI, sin hooks, sin remotes, sin config. Solo CFrame a 20 studs/s. Es el script que hay que probar primero en un alt:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/ojail-cframe-test.lua"))()
```

- Si te banea **al cargar o al caminar** con esto, el ban no viene del hub ni de los hooks: viene de la cuenta, del dispositivo o de una detección server-side.
- Si no te banea, subí `SPEED` de 20 a 22, 24 y 26 en el archivo, o usá el hub 1.2 con Velocidad en 16 y subí de a 2.
- No hay GUI ni key: el script no tiene nada que ocultar.

### Por qué la 1.1 baneó al instante

La 1.1 no baneó por el CFrame en sí: baneó por las capas que se agregaron alrededor. Hookear `__namecall` para bloquear `Kick`, reemplazar `FireServer`, desactivar `LocalScript` de anti-cheat y corregir la posición con tirones de CFrame son cosas que un anti-cheat puede detectar en el mismo tick de inyección. El servidor también puede ver que el cliente dejó de mandar su heartbeat o que un remoto de reporte nunca llega.

La 1.2 saca todo eso. El único movimiento extra es `root.CFrame = root.CFrame + dirección × (target - 16) × dt`, con `WalkSpeed` en 16. Es el mismo método de los scripts de velocidad CFrame que sobreviven, pero a 26 en vez de 34.

### Límite real: el ban persistente

Ningún loadstring puede levantar un ban que ya existe en el servidor. Si la cuenta está baneada **antes** de ejecutar el script, no hay cliente que pueda correr: el juego ni siquiera te deja entrar. Si el juego live guarda bans en DataStore o en un servicio externo, se limpian desde el servidor, no desde el ejecutor.

Lo que sí hace este bypass es evitar los **kicks automáticos** por velocidad, vuelo y flood de remotes. Si ya te expulsaron y podés volver a entrar, cargalo antes de moverte. Si la cuenta está bloqueada a nivel de juego, necesitás una cuenta distinta o que el dueño del juego borre el registro.

### Si ya te expulsaron

`src/server/AntiCheat.lua` no guarda bans: después de `MaxFlags` flags dentro de `FlagWindow` llama `player:Kick`. Si el juego live guarda bans aparte, ese registro se limpia desde el servidor, no desde un loadstring.

Para tu propia copia del juego, la vía limpia es server-side: agregá tu UserId en `Config.AntiCheat.ExemptUserIds` antes de publicar.

```lua
-- src/shared/BallConfig.lua
Config.AntiCheat.ExemptUserIds = { 123456789 } -- tu UserId
```

También podés llamarlo en runtime:

```lua
-- ServerScriptService/BallService (después de AntiCheat.start)
AntiCheat.exempt(player) -- staff / pruebas
```

O para probar sin kicks:

```lua
-- src/shared/BallConfig.lua
Config.AntiCheat.Action = "log" -- registra el flag, no expulsa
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

`Config.AntiCheat.ExemptUserIds` acepta una lista de UserIds que nunca se marcan (staff / pruebas); se aplica al arrancar el anti-cheat.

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
