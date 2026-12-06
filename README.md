# ojail · street soccer + anti-cheat + OJail Hub

Repo con cuatro piezas independientes:

1. **Juego de fútbol de calle para Roblox** (server-authoritative): cancha, física custom del balón, chut con curva, stamina, marcador y **anti-cheat server-side**.
2. **OJail Hub** para ejecutores: hub único `loadstring`-ready, keyless, con 19 módulos y UI propia en español.
3. **Hitbox expander** standalone: script único `loadstring`-ready con UI configurable.
4. **Bypass Anti-Cheat** standalone: gobernador de movimiento que mantiene cada ventana de 0.4 s por debajo del tope del servidor.

```
street-soccer-ojail/
├── default.project.json              Rojo mapping
├── loadstring/
│   ├── ojail-hub.lua                 hub completo (UI + 19 módulos)
│   ├── ojail-anticheat-bypass.lua    gobernador anti-cheat standalone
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
| Velocidad | 34 studs/s por defecto, CFrame en modo Bypass o WalkSpeed |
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
| Bypass Anti-Cheat | CFrame + guardia de Kick + ventana de 0.4 s + límite de remotes; siempre activo |

### Límites alineados con el anti-cheat

El servidor permite `SprintSpeed 23 × SpeedTolerance 1.5 + SpeedMargin 3 = 37.5 studs/s` y marca `WalkSpeed > 30`. El anti-cheat cliente del juego (DevForum del desarrollador) calcula `MAX = velocidad_base × 1.5 = 24` y llama `player:Kick("Speedhacks")` si la velocidad horizontal de `AssemblyLinearVelocity` supera ese valor. Por eso el bypass anterior fallaba: subía la velocidad por física y el cliente lo veía.

- El módulo Bypass Anti-Cheat arranca **activo** al cargar el hub, aunque el JSON guardado lo tenga apagado; aplica un primer clamp antes del primer `Heartbeat` y no se puede apagar desde la UI.
- La velocidad sostenida va por **CFrame**: agrega desplazamiento al `HumanoidRootPart` sin inflar `AssemblyLinearVelocity`. El cliente sigue viendo velocidad de caminata/sprint normal.
- `WalkSpeed` y la velocidad horizontal real quedan clavados a **23** (por debajo del umbral cliente de 24). La UI no permite pasar de **35 studs/s**; el valor seguro por defecto es **34**.
- Gobernador de posición: ventana deslizante de **0.4 s**, máximo **13.6 studs** por ventana (34.0 studs/s, con margen contra los 37.5 del servidor).
- Impulsos de entrada/estirada: también van por **CFrame**; el gobernador descuenta el presupuesto de la ventana antes de aplicarlos y recorta el excedente.
- Si un script externo rompe la ventana: corrección de posición inmediata (hasta 6 studs por frame). Si el pico pasa de 37 studs/s: **modo seguro de 10 s** a 16 studs/s para que expiren los flags.
- Velocidad vertical clampeada a **88**; aterrizaje forzado después de **7.5 s** en el aire.
- Guardia cliente: hook de `LocalPlayer:Kick` (si el ejecutor soporta `hookmetamethod` o `getrawmetatable`), bloqueo de remotes con nombres de anti-cheat y desactivación de `LocalScript` llamados `AntiCheat` / `ExploitGuard`.
- Disparo global limitado a ~4.8 llamadas/s (`RemoteLimits.Shoot = 5` del servidor) y sprint a ~11.1/s (`RemoteLimits.Sprint = 12` del servidor).
- El script no toca remotes de administración ni el estado del servidor: solo movimiento, cámara, UI y los remotes públicos `Shoot` / `Sprint`.

### Teclas

| acción | tecla por defecto |
|---|---|
| mostrar / ocultar UI | `RightShift` |
| Auto Estirada manual | `Q` |
| Auto Disparo manual | `F` |
| Velocidad | sin tecla |

## Bypass Anti-Cheat (loadstring)

Script independiente: funciona con el hub cargado o con cualquier otro script de movimiento. No requiere el hub.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/ojail-anticheat-bypass.lua"))()
```

> Si `main` te devuelve la versión vieja con toggle, usá el commit fijado:
> `https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/54089523544d2ee1810b49ddc28bf89fbf4c58e6/loadstring/ojail-anticheat-bypass.lua`

- Arranca **activo en el mismo tick** de ejecución: no es opt-in. El primer clamp corre antes que el primer `Heartbeat`; los hooks de remotos se instalan en el mismo tick si `BallRemotes` ya existe.
- Píldora arrastrable abajo a la izquierda: **BYPASS AC · ACTIVO / SEGURO**. No hay toggle ni tecla de activación; solo muestra el estado.
- Para quitarlo, re-ejecutá el script con una versión nueva o llamá `getgenv().OJailACBypass.destroy()`.
- Ventana deslizante de **0.4 s** con **13.6 studs** de presupuesto (34.0 studs/s, debajo de los 37.5 del servidor).
- Clamp de `WalkSpeed` y velocidad horizontal a **23** (umbral cliente: 24). Velocidad vertical a **88**, aterrizaje forzado a los **7.5 s** en el aire.
- Compatible con scripts de velocidad por **CFrame**: no los frena porque no inflan `AssemblyLinearVelocity`. Si un script externo mueve por física, lo recorta a 23.
- Si un script externo rompe la ventana, corrige la posición; si el pico pasa de 37 studs/s, entra en **modo seguro de 10 s**.
- Guardia cliente: hook de `LocalPlayer:Kick`, bloqueo de remotes de reporte con nombres de anti-cheat y desactivación de `LocalScript` llamados `AntiCheat` / `ExploitGuard`.
- Si el ejecutor tiene `hookfunction` y `restorefunction`: limita `Shoot` a ~4.8 llamadas/s y `Sprint` a ~11.1/s.
- Re-ejecutar destruye la instancia anterior (`getgenv().OJailACBypass`).
- No toca el servidor y no desbanea: evita los flags que terminan en `player:Kick`. Un ban persistente (DataStore, servicio externo) no se puede levantar desde el cliente.

### Por qué el bypass anterior te baneaba

El script viejo aceleraba con `AssemblyLinearVelocity` o `LinearVelocity`. Eso funcionaba contra el chequeo de posición del servidor, pero el anti-cheat **cliente** del juego mira la velocidad horizontal real: si pasa de **24**, llama `Kick("Speedhacks")` antes de que el servidor procese nada. El kick es local, por eso no importaba que el servidor permitiera 37.5.

La versión nueva hace lo que Krita/Hyperion: el desplazamiento extra va por **CFrame**, que mueve el personaje sin escribir velocidad. `AssemblyLinearVelocity` queda en 16–23, por debajo del umbral. El gobernador de posición cubre el otro lado (servidor) con 34 studs/s sostenidos y ventana de 0.4 s.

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
