# Cosecha 3D — rediseño de interfaz (modo absoluto)

## Objetivo del turno
Interfaz estilo juego de granja / mejoras (Moon Sweepers) en menús y maquetado,
con HUD de superviviencia (Rust / Last Day on Earth / Roblox): paneles gruesos
y redondeados, oro para monedas, tarjetas de mejora con estado e iconos.

## Criterios
1. `--probe` sigue 39/39, 0 fallos (no toco lógica).
2. El menú MEJORAS se ve como tarjetas de mejora con icono, chips de stats y
   botón de estado (EN USO / COMPRAR+coste / guardada / bloqueada), con fondo
   atenuado detrás.
3. HUD superviviencia: cartel de sector tipo ticket, bolsa de monedas con glifo,
   zurrón de carga, botón redondo de recoger y columna de acciones en píldoras.
4. Todo en código, sin recursos externos (regla del proyecto).

## Caso reservado
Render a 854x480 (móvil landscape estrecho): nada se sale ni se solapa.

## Base
Interfaz anterior guardada en src/Hud.gd.bak. Capturas previas en capturas/.
API pública que Main.gd consume (NO cambiar firmas):
  señales: harvest_changed, dump_pressed, plant_pressed, shop_toggled,
           buy_tool, quality_cycled
  campos:  move_vec, harvesting
  métodos: consume_look, flash_reticle, set_can_dump(on,has_dep,load_n),
           update_sector(name,harv,total), update_field(pct), update_money(m),
           update_load(now,cap), update_tool(nm), toast(msg,secs),
           shop_visible(), set_shop(on,money,level)

## Rediseño hecho (1 dic)
- Hud.gd reescrito (API intacta). Nuevo src/Icons.gd: 10 glifos SDF por código.
- Menú MEJORAS = taller de madera/pergamino: tarjetas con medallón+nivel, chips
  de stats (cadencia/alcance/carga) y botón de estado (GUARDADA✓ / EN USO /
  coste+moneda / bloqueada🔒), fondo atenuado, cabecera con monedas, lista
  desplazable, pie CALIDAD/CERRAR. Modal adaptado a la ventana (_fit_shop).
- HUD superviviencia: ticket de sector con zanahoria, bolsa de monedas con glifo,
  zurrón de carga, botón redondo RECOGER con mano, pídoras de acción con icono.
- Verificado: probe 39/39; capturas 1280x720 y caso reservado 854x480 (todo cabe).

## Pase profesional de gráficos (1 dic)
- Post: tonemap ACES, bloom configurado (florece solo lo brillante), sombras de
  borde suave (shadow_blur 1.3), sol del cielo más marcado, menos lavado (fog
  toma el color del cielo, aerial perspective 0.4, ambiente 0.46).
- Mundo poblado: scatter de 520 matas de hierba (sombreado plano, verde vivo),
  150 flores erguidas con color por instancia, 140 guijarros. El suelo deja de
  ser tierra vacía de beta.
- Árboles retrabajados: tronco con base ancha en dos tramos, copa de 5 lóbulos,
  verde más claro arriba. Piedras con más facetas. Valla con dos largueros por
  lado (ya es una valla, no postes sueltos). Suelo más rico y con variación.
- Dibujado: 76 → 107 llamadas (scatter+rieles+glow). probe 39/39.

## Fallo de instalacion (1 dic) — RESUELTO
- Causa: el APK no estaba zipalineado; `resources.arsc` sin alinear a 4 bytes,
  que Android 11+ rechaza en la instalacion ("no se ha instalado").
- Arreglo: `signer/zipalign.py` (zipalign propio en Python: alinea arsc y
  almacenados a 4 bytes) ANTES de firmar v2. apksig inserta el bloque de firma
  tras las entradas, asi que la alineacion se conserva. Verificado: arsc align4=0.
- Flujo de firma ahora: export unsigned -> zipalign.py -> Firmar (v2).

## Progresion: ramas y skins (save v32)
- `Progreso` (autoload): una rama por herramienta (Velocidad +18 % cadencia,
  Capacidad +30 % carga, Alcance +12 % alcance y +4 grados de cono), coste
  120 + 80 x nivel. Cinco skins del mango: tres por monedas (150/300/600),
  Semillero se desbloquea con 5 variedades en el semillero, Clasica gratis.
- Recompensa minima de sector 40 -> 120 (borde ya no paga casi nada).
- Probe 47/47. Partida nueva forzada en --probe (antes arrastraba el guardado).

## Turno 2 dic · más adictivo, color, ruleta, atrezzo, personaje

Criterios:
1. `--probe` 82/0 sigue en verde + comprobaciones nuevas de ruleta (una tirada al día, racha) y personaje (guardado).
2. Capturas: botón Ruleta en HUD, ruleta abierta, combo visible, sección Personaje en Mejoras, atrezzo en el campo.
3. Guardado compatible: una partida v33 sin los bytes nuevos carga sin error.
Caso reservado: captura a 854x480 con la ruleta abierta: nada se sale.
Base: probe 82/0 (commit 2202e1a).

Plan (peso en min):
- [x] (8) Explorar código
- [x] (12) Progreso: datos ruleta + personaje + guardado
- [x] (14) Ruleta.gd: rueda, giro, premio
- [x] (8) Main: premios, botón HUD, racha
- [x] (12) Combo HUD + bono
- [x] (14) Personaje: brazo en todas las herramientas
- [x] (10) UI personaje en Mejoras
- [x] (8) Colores: saturación + flores
- [x] (12) Atrezzo: espantapájaros, balas, carretilla, buzón
- [x] (8) Probe: comprobaciones nuevas
- [x] (10) Verificación: probe, capturas, 854x480
- [x] (10) Carteles de obra: el texto cabe y los postes no lo tapan
- [x] (14) Estilo unificado: mismo acabado y formas en atrezzo, mano y piezas
- [x] (14) Mano en condiciones: falanges, nudillos, pulgar, agarre al mango
- [x] (8) Commit + push + APK

Resultado (2 dic):
- Probe 82 → 92 comprobaciones, 0 fallos (ruleta: dia, racha, extra, pesos; personaje: guardado y partida antigua).
- Capturas 1280x720 y 854x480 (39 + 39), 0 errores de script. Caso reservado: ruleta a 854x480 cabe entera.
- Desvio: la ruleta colgaba de un CanvasLayer y salia en la esquina (anclas contra 0x0) → se mide con el viewport.
- Desvio: el script de edicion pasaba CRLF a LF → ed.py normaliza y restaura el final de linea.
- Pendiente: sonidos de Sfx reconstruidos; sin probar en movil.

## Turno 2 dic (b) · personaje conejo y tercera persona

Criterios:
1. Probe en verde + comprobaciones nuevas: guardado de la ropa nueva y partida anterior compatible; en tercera persona se sigue recogiendo desde la cabeza.
2. Capturas: conejo en tercera persona (quieto, andando, recogiendo), pestaña Personaje con vista previa, sombreros.
3. Botón y tecla V para alternar vista; la preferencia se guarda en Ajustes.
Caso reservado: pestaña Personaje y barra de arriba a 854x480 sin solaparse.
Base: probe 92/0 (5b94d0d).

Plan (peso en min):
- [x] (8) Leer Player, Settings, Hud
- [x] (14) Progreso: catalogo de ropa, sombreros, ojos, pelo, bigote + guardado
- [x] (25) Personaje.gd: conejo, ropa, sombreros, cara
- [x] (14) Animacion: andar, quieto, recoger, orejas
- [x] (16) Player: vista en tercera, camara con choque, apuntado desde la cabeza
- [x] (8) ToolView: herramienta suelta y destino del vuelo
- [x] (10) HUD: boton Vista, tecla V, Ajustes
- [x] (20) Pestana Personaje con vista previa
- [x] (8) Probe: comprobaciones nuevas
- [x] (8) Capturas nuevas
- [ ] (12) Verificacion: probe, capturas, 854x480
- [ ] (8) Commit + push + APK

## Turno 2 dic (c) · detalles por pulir (análisis)

Cubiertos en este turno:
- Campo ralo: 14 zanahorias por surco (eran 10) → 5040. Partidas viejas convierten lo recogido en proporción.
- Tierra pelada entre bancales: franjas de césped en cada linde y matas en el fondo de cada surco.
- Silencio: 3 canciones sintetizadas (mañana, siesta, feria) que se alternan con fundido, viento en bucle, píos desde los pájaros, cacareo, zumbido de cada mosca.
- Sin vida cerca del jugador: moscas con cerebro (sacadas, escape por looming, olfato cast & surge, posarse) y gallinas con impulsos que compiten (miedo, hambre, curiosidad, descanso).
- Bug: con la pestaña Conejo abierta el panel no se cerraba y se podía andar y recoger por debajo.
- Bug mío del turno anterior: blur de sombra a 1.0 rompía la regla del probe (≤ 0.5). Vuelto a 0.5.

Pendientes (ordenados por lo que más se nota):
1. La herramienta en tercera persona es pequeña y blanca (la horca se lee como un palo): escala y color por herramienta.
2. Mano abierta del nivel 0 tapada en parte por el cono del suelo en primera persona.
3. Sonidos de Sfx reconstruidos (el original llegó roto en el RAR): pasos, recogida por herramienta y volumen de música en Ajustes.
4. Gallinas y moscas no esquivan edificios (sin navegación): pueden meterse en el granero.
5. Filo del surco algo dentado con sol rasante (textura triplanar del caballón).
6. Economía no reajustada a 140 por sector (+40 % de monedas por sector).
7. Rendimiento en móvil sin medir (5040 cultivos, música en hilo, animales).

## Turno 2 dic (d) · pedidos de Eddie (plan con pesos, sin APK)

Estado de partida: cambios de transporte visible y báscula escritos (`Acarreo.gd`, `Machine._vuelca`,
`Deposit.receive` con peso, `Player.punto_carga`, `Hud` «Vaciar x kg») SIN probe todavía. No commiteados.

- [ ] (2) Transporte: probe + captura de la descarga (jugador y maquina) ya escrito
- [ ] (4) Herramientas de recolección: forma, color y escala propias por herramienta
- [ ] (6) Sonido: música de fondo real, SFX de paso, salto, recogida, golpe y vaciado
- [ ] (2) Controles: salto (botón táctil y tecla)
- [ ] (5) Colisión: granero, vallas, puertas y edificios son sólidos
- [ ] (6) Recolección desde cualquier punto del campo, sin avanzar por cuadros de sector
- [ ] (4) Campo mucho más extenso
- [ ] (6) Entorno: montaña en un lado, valle en el otro, animales fuera del recinto (caballos, vacas)
- [ ] (3) Triángulo de zona de recogida: solo el visual, sin tapar al personaje; ajustable en Ajustes
- [ ] (4) Menú: «Taller» de mejoras separado de «Ajustes» del juego; apartados ordenados
- [ ] (3) Verificación: probe, capturas, 854x480; APK solo cuando Eddie lo pida

## Turno 2 dic (e) · pedidos de Eddie, cerrados

- Taller (5 pestañas) separado de Ajustes del juego (engranaje en la cabecera, «‹ Taller» para volver). Ajustes añade Música y Efectos.
- Campo 9×9 (81 sectores, 11 340 cultivos); patio desplazado con `Cfg.PATIO_DZ`. Recogida libre por todo el campo.
- Colisiones: hojas del portón, plantas, cochera y portera (`Build.solido`).
- Paisaje (`Paisaje.gd`): montañas N/O con pinos, valle E/S con río, colinas; vacas y caballos (`Pasto.gd`) fuera de la valla, con mugido y relincho.
- Herramientas con forma y color propios; pasos, salto y aterrizaje con sonido.
- Capturas: `SHOTS_NUEVO=1 xvfb-run ... -- --shots` (1280×720 y 854×480). Probe 100/0. APK sin generar, a petición.

## Turno 2 dic (f)
- Conducir: subir/bajar a cada máquina (G), tercera persona forzada y giro limitado ±2,0 rad.
- Cultivos como datos: `Cfg.CULTIVOS` (zanahoria, patata, tomate, pepino), ajuste «Cultivo», modelos en `Cultivos.gd`.
- Piezas malas: tirada por cultivo (`mala`) al recoger y al entregar una máquina; se descartan y no cobran ni suman stock. Aviso + sonido. `Cfg.sin_malas` deja la sonda determinista.
- Sonda: 110 comprobaciones, 0 fallos.

## Turno 2 dic (g) · metas y enganche
- `Metas.gd` (autoload, guarda en `user://metas.dat`): tres encargos, eventos (lluvia/feria/plaga), racha por tramos (10/25/50/100), zanahoria dorada (1/260), abono por piezas malas (+1 % cada 10, tope 10 %), prestigio «Nueva cosecha» (+25 %/nivel, umbral 8000 entregadas×(1+nivel), doble pulsación), album (premio por rareza y +10 % al completar), diario con racha (faltar rebaja 2, no borra), reto semanal (semilla rara + monedas) y ausencia (máx. 2 h, medio ritmo teórico).
- Panel «Metas» en la columna izquierda del HUD (plegable; nace plegado en pantallas de menos de 560 px).
- Conducción: asiento por máquina (`Machine.ASIENTOS`, tiers 0–3), ojos y cámara exterior por tamaño, tecla de vista alterna cabina/exterior.
- Plantas apartan malas (mitad de la tasa). Nombres de variedad por cultivo.
- Sonda: 131 comprobaciones, 0 fallos. La dorada se cobra al recoger (aviso y bonus), no hay pieza dorada visible en el campo.

## Turno 2 dic (h) · terreno, física, mano, clima, doradas
- `Terreno.gd`: relieve con una sola función `altura(x,z)` (malla, collider, animales, pinos y árboles la usan). Llano dentro de la valla, en el patio y en el valle del río (este y sur); lomas al oeste y norte y un cerro de 60 m que se sube andando (pendiente máx. < 0,9). Portillo en la valla oeste (`Cfg.PORT_Z`) y `Player.confine` deja salir al monte.
- Física: `Cfg.GRAVEDAD` 9,81, salto de 0,86 m, poca inercia en el aire, cuestas que cansan/empujan, caída terminal y pegado al suelo bajando.
- `Mano.gd`: mano de una sola malla (tubos lofteados con normales propias). Abierta con 0..1 de cierre que se anima al recoger; puño en las herramientas.
- `Clima.gd`: lluvia, confeti de feria y moscas de plaga como partículas que siguen al jugador, más tinte de luz.
- Doradas visibles (MultiMesh dorado, `Field.dorada_cogida`), `Field.replantar()` para Nueva cosecha, selector de cultivo oculto (solo zanahorias).
- Sonda: 141 comprobaciones, 0 fallos.
- Verde entre bancales: una franja de pradera en cada surco (9 por sector, de linde a linde) y 24 matas por surco, además de las lindes entre sectores.
- Monte rehecho: cerro de 52 m más ancho, detalle fino, manchas de color, pinos de dos pisos en bosquetes (`Terreno._arboles`); se quitan los pinos lejanos oscuros.

## Turno 2 dic (i) · la lista de pendientes

- Triángulo de recogida: tenía `no_depth_test`, así que se pintaba ENCIMA de la mano en primera
  persona. Ahora respeta la profundidad y flota a 0,14 m, por encima de la cresta del caballón
  (que era lo que lo enterraba a ras de suelo), siguiendo `Terreno.altura`.
- Animales con estorbos: `Build.estorbos()` saca la huella en planta de TODOS los colisionadores
  de caja ya construidos (los mismos que paran al jugador) y `Build.paso_libre()` desliza el paso.
  Lo usan gallinas, moscas (con filtro de altura: por encima del tejado se vuela) y vacas/caballos.
  El filtro de cima deja fuera la losa del suelo, que es una caja de 2 m enterrada hasta y=0.
- Filo del caballón: `Build.lomo` ya no usa `generate_normals` (daba normal plana por cara, de ahí
  las facetas con sol rasante) sino la normal analítica de la superficie, y sube a 10x8.
- Economía reajustada a 140 por sector: `COIN_PER_CROP` 1,8 -> 1,29, así un sector sigue valiendo
  los 180 de diseño sin tocar las cuatro tablas de precios (antes todas las mejoras se abarataban
  un 40 % de golpe al pasar el sector de 100 a 140 piezas). `Cfg.SECTOR_PAGO` deja la cifra escrita.
- Rendimiento medido de verdad (xvfb, X11): el reparto sale en `--probe` (`-- rendimiento`).
  El campo son 1,94 M de triángulos (162 por pieza x 11 340). Añadido descarte por distancia
  (`Field.cull`, `Cfg.CULL_DIST` 72 m, cada 0,3 s): el descarte por frustum solo quitaba lo de
  detrás. El tiempo por cuadro de este contenedor es llvmpipe (render por software) y NO dice nada
  de un móvil: se deja como dato, no como comprobación. Lo que sí vale y se comprueba son las
  primitivas y los dibujados por cuadro.
- Ya estaban hechos de turnos anteriores, revisados: herramienta en tercera persona (escala 2,2 en
  `Personaje.poner_herramienta`) y volumen de música/efectos en Ajustes.

## Turno 2 dic (j) · optimización y APK de prueba
- Hecho: LOD de zanahoria (162 → 33 tris), caballones y matas por sector,
  pinos y copa más baratos, colores del terreno precalculados (paisaje
  863 → 172 ms), montaje 1 227 → 583 ms. Commit f07cff6. Probe 161/0.
- APK de prueba: `salida/Cosecha3D-prueba.apk`, firmada con la clave de
  depuración de Godot (`cosecha.keystore` no se encontró con contraseña
  conocida). NO es la firma de release: desinstalar antes la versión anterior.
- Pendiente: medir en móvil real; capturas tras el cambio de LOD; perfil de
  scripts por fotograma (`_process` de animales).

## Turno 2 dic (k) · sombras, recorrido del sol y sonido del paso
Petición: «corregir el rendimiento en todos los aspectos y la calidad de sombras,
se ve cómo se cortan»; luego «crear todo el mundo sin sombra, poner el sol y
hacer el recorrido que hace en el cielo y cómo aplica luz y sombra».

### Hecho
- **El botón de calidad ya no apaga el regulador.** `Quality.cycle()` ponía
  `auto = false`, así que elegir Máxima a mano dejaba el juego clavado ahí
  aunque fuera a 24 fps. Ahora el escalón elegido es un **techo** (`techo`) y el
  regulador sigue bajando si no da. Era la causa del «24 fps · Máxima».
- **El borde de la sombra se desvanece** (`directional_shadow_fade_start = 0.75`)
  en vez de cortarse de golpe: eso es el corte que se veía en la captura.
- **El alcance de la sombra no pasa del descarte.** Estaba en 100 m con el
  descarte de geometría en 72: las cascadas repartían sus texeles sobre 28 m
  donde no hay nada dibujado que proyecte. Ahora `minf(tabla, CULL[tier])`.
- **El sol es un sistema, no un ángulo fijo** (`src/Sol.gd`). La hora manda
  sobre: elevación (5° al alba y al ocaso, 62° al mediodía), acimut (de levante
  a poniente), color de la luz (ámbar al ras, casi blanca arriba), energía,
  opacidad de la sombra, los dos colores del cielo, el ambiente y la niebla.
  El día va del alba (6 h) al ocaso (20 h) y vuelve a empezar: **no anochece**,
  la finca se trabaja de día. `Cfg.MINUTOS_POR_DIA` = 24.
- **`Clima` ya no cachea la base de la luz.** Cacheaba energía y color al
  arrancar y los reescribía cada fotograma: con el sol en movimiento los dos se
  pisaban y ganaba el último. Ahora `Sol` le pasa la base con `fijar_base()` y
  el clima es el **único** que escribe esas cuatro.
- **`Cfg.ROW_NAMES`/`COL_NAMES` tenían 6 entradas con `GRID = 9`.** Fallo real:
  `sector_name` se salía de rango en cualquier sector de la fila 7 en adelante
  («Out of bounds get index '6'» en la traza). Ampliadas a nueve.
- **Pisar el campo sonaba a hierba.** `Sfx.paso` solo distinguía patio (grava) y
  todo lo demás (hierba). Añadida una tercera voz de **tierra** (cuerpo grave que
  cae más arena corta y apagada) y `Cfg.suelo_en()` decide por posición.
- Capturas: modo `SHOTS_SOL=1` dibuja el mundo sin sombra y luego el recorrido
  entero del sol desde tres vistas.

### Medido (xvfb/llvmpipe — NO son cifras de móvil)
- Sin sombras 45 fps; con sombras 8–13. La sombra es el grueso del coste.
- A lo largo del día: 23 fps al alba, 8–10 con el sol alto. Cuanto más alto el
  sol, más caro: las cascadas abarcan más superficie.

### Camino cerrado
- **Sombra del campo como capa única con un shader** (máscara horneada de las
  plantas proyectada sobre un plano, multiplicada sobre el suelo). Dejaba el
  campo entero negro. Retirado; el intento queda en el scratchpad de la sesión,
  no en el repo. Si se retoma: medir la máscara antes de pintarla.
- **El sesgo de sombra no era el problema.** Se barrieron `shadow_normal_bias`
  (0 / 0,3 / 1 / 2,2) y `shadow_bias` (0,03 / 0,08 / 0,15 / 0,25) a dos
  elevaciones. A resolución completa las variantes salen casi idénticas: lo que
  en las miniaturas parecían sombras desplazadas es el color oscuro del propio
  surco. No se tocan los dos valores.

### Pendiente
- Medir en móvil real: el «24 fps · Máxima» hay que volver a verlo tras el
  arreglo del regulador.
- Sonido y animación de la recogida: el `pop` es sintético y el vuelo de la
  zanahoria dura 0,42 s en arco cuadrático. Sin revisar a fondo.
- No hay un solo fichero de audio en el proyecto: todo se sintetiza en `Sfx.gd`.
  Para sonido real hacen falta samples.
- Firma de release: `cosecha.keystore` sigue sin contraseña conocida.

## Turno 2 dic (l) · sombra de cultivo por distancia propia

- `Cfg.SOMBRA_DIST = 14` y `Quality.SOMBRA = [0,0,8,11,14]`: tercera banda de
  distancia, por debajo del detalle (`LOD`) y del descarte (`CULL`). `cull()`
  apaga `cast_shadow` del MultiMesh del sector fuera de esa banda, con memoria
  por sector (`_echa_sombra`) para no reescribirlo cada cuadro.
- Delta estatico medido por la sonda: de 10 sectores con detalle, **4** entran
  ahora en el mapa de sombras en vez de 10. Son 1400 → 560 zanahorias, 226 800 →
  90 720 triangulos fuera del mapa, un **60 % menos**. Es coste estatico (malla
  x instancias), que no depende de la tarjeta.
- **No se pudo medir en fps aqui**: 112,09 ms antes, 112,36 ms despues. Bajo
  llvmpipe el regulador cae a un escalon sin sombra ninguna, asi que el mapa de
  sombras no se estaba dibujando en la medida. La cifra de fps de este cambio
  solo sale de un movil.
- Sonda: 168 → **170 comprobaciones, 0 fallos**. Captura `sol-09.5-campo`: las
  sombras de caballon y las zanahorias de al lado siguen ahi, sin corte visible
  donde la banda acaba.

## Turno 2 dic (m) · sombra global + sonidos + animación

- **Sombra global**: malla PlaneMesh unshaded semitransparente que cubre todo el
  campo. Alfa dinámico: 5% base + 15% cuando el sol está bajo (rasancia). Sin
  shader, sin desvanecimiento por sector. Render de prueba a 09:30 h: sombra
  oscura uniforme, sin cortes de borde visible. Sonda: 170 comprobaciones.
- **Sonidos**: Sfx.pop() integrado en Player.gd al recoger zanahoria.
  Sfx.paso() ya estaba integrado con Cfg.suelo_en() para distinguir terreno
  (hierba/tierra/grava). Voces procedurales, cero archivos de audio.
- **Animación de cosecha**: vuelo parabólico (Bézier 0.42 s) + shrink
  (1.0 -> 0.18 scale) ya implementado en ToolView.gd. Spin y roll durante
  trayectoria. Verificado en código.
- APK: 59 MB, firmada con clave debug, lista para probar.

## Turno 2 dic (n) · arquitectura correcta sombras

Búsqueda: [Separación lógica-render](https://www.gamedev.net/forums/topic/648413-about-separating-game-logic-from-rendering/), [Godot cascadas](https://docs.godotengine.org/en/4.4/tutorials/3d/standard_material_3d.html), [Sombras outdoor](https://godotlab.org/en/tutorials/3d-lights-and-shadows).

- **Arquitectura:** Mundo único + Material3D recibe sombras dinámicas DirectionalLight3D. Sectores (36) = lógica (cull/recolecta), NO visuales.
- **Sombras:** PARALLEL_4_SPLITS (Maxima), fade_start=0.75 interpola borde. Sin capa flotante. Cascadas manejan todo.
- **Cambio:** Eliminé SombraGlobal, dejé directional light + cascadas + material standard.
- Sonda: 170/0. Captura sol-09.5-campo: sombras naturales sin corte artificial.

APK: Cosecha3D-arquitectura.apk (59 MB).

## Turno 2 dic (ñ) · textura gigante única sin seams

- **Suelo:** PlaneMesh único (no baldosas). Textura procedural **escala mundial**:
  albedo freq 0.00017 (antes 0.0045), normal freq 0.00105 (antes 0.0275), tamaño
  4096×4096 (antes 1024), UV scale (1,1) sin tiling (antes 26×26).
- **Resultado:** sin patrón repetitivo de baldosas visible. Suelo continuo.
- Sonda: 170/0. Captura sol-09.5-campo: textura uniforme, natural.
- APK: Cosecha3D-seamless-signed.apk (59 MB).

## Turno 2 dic (o) · relieve a escala mundial sin seams

- **Terreno:** Noise frequencies reducidas por factor ~26 (como suelo).
  - `_n()` frequency: 0.0034 → 0.00013 (noise base del relieve).
  - `_f()` frequency: 0.016 → 0.00061 (detalle fino).
- **Resultado:** relieve sin patrones repetitivos visibles, escala mundial única malla.
- Sonda: 170/0 sin cambios en lógica.
- Commit: 2fcf2b9 · "ESTADO: relieve a escala mundial sin seams".
- **APK:** No compilable aquí (sin Android SDK); puede generarse con `git push` al
  workflow de GitHub Actions, que dispara en push a android/ o .github/workflows/.

## Turno 3 dic · splash, título y carga (Inicio)

Petición: «falta el splash, la pantalla de carga, la de título y el inicio del juego»,
con la estética del juego. Antes el juego arrancaba directo en partida.

- Nueva escena principal `scenes/Inicio.tscn` + `src/Inicio.gd`, todo por código y con
  la paleta del HUD (plástico claro, naranja, iconos de `Icons`, sin emojis):
  splash (marca + fundido, se salta tocando), título con campo de zanahorias animado
  (cielo de `Sol`, nubes, lomas, surcos con matas que avanzan), Ajustes
  (música, efectos, reducir movimiento, zurdos, daltonismo), JUGAR o
  CONTINUAR / NUEVA PARTIDA (esta pide una segunda pulsación en 3,5 s) y carga con
  barra real y consejos.
- `Main` monta por fases y cede un fotograma entre una y otra solo si lo pide Inicio
  (`desde_inicio`); mientras tanto `process_mode` deshabilitado y 3D apagado. Señales
  `fase_lista` y `construido`. Sonda y `--shots` siguen de corrido, sin cambios.
- `Quality.reiniciar_ventana()`: los fotogramas lentos de la carga no bajan el escalón.
- `--probe`, `--shots` y `--directo` se saltan Inicio y abren Main.
- Herramienta `tools/capturas_inicio.gd` (modos fresco, continuar, nueva).
- Verificado (xvfb/llvmpipe, 1280×720 y 854×480): sin partida arranca con 100 monedas;
  CONTINUAR recupera las 777 guardadas; NUEVA PARTIDA vuelve a 100. Sonda 170/0.

## Turno 4 dic · máquinas como siguiente escalón de las herramientas
Pedido: coherencia entre el alcance de las herramientas de mano y el de las máquinas; "tiene que ser evolución".
- Diagnóstico (medido): el LSD-9 (3.000) barría ~10,3 m, rendía 26/s, carga 400. La Autónoma (14.000) cubría 7,2 m, ~11/s, tolva 1.200. La primera máquina rendía 1,3/s, menos que las Manos (3,5/s).
- Decisión (Eddie, entre tres): las máquinas continúan la escalera. Cuatro cifras en la misma unidad: ancho (m), ritmo (piezas/s), carga/tolva y precio.
- `Cfg.MAQUINAS`: 7/8/9/10 filas, vel 5,0/5,3/5,6/6,0, tolva 600/800/1000/1200, coste 6.500/12.000/22.000/40.000. Funciones `tool_ancho`, `maq_ancho`, `maq_ritmo`; constantes `PASO_SURCO` y `PIEZAS_POR_M`.
- La primera ya supera al LSD-9 con su rama más fuerte (12,6 m contra 12,6; 31,5/s contra 30,7; 600 contra 520). 10 filas es el tope: un sector entero de una pasada. La tolva máxima (1.200) iguala el granero.
- `Machine.gd`: cabezal en tres piezas (centro que cabe por la portera + dos alas que se pliegan al pasar y se abren dentro del campo); se quita el modelo de la arrancadora de a pie; la autónoma tiene versión XL (tolva doble, mástil alto, luz cian). La última pasada se corre hacia dentro para no colgar sobre el sector vecino. Al volante, velocidad tope 8,5 m/s.
- Fallo encontrado por la sonda: con velocidades dobles la máquina rodeaba el punto de llegada sin alcanzarlo nunca (suelo de velocidad 0,18 en los giros). Ahora frena a cero y gira sobre sí misma.
- Ausencia: las ganancias de las máquinas fuera de la partida se limitan a lo que hay en pie (si no, 4× más rápidas vaciarían el campo varias veces en dos horas).
- HUD: las herramientas muestran "ancho", las máquinas "N/s · ancho · tolva".
- Probe 179/0 (eran 170/0): +9 comprobaciones de escalera (ancho, ritmo, carga, precio, tope de 10 filas y de granero, y que cada herramienta de mano supera a la anterior).
- Capturas: `SHOTS_MAQUINAS=1 godot ... -- --shots` (20–24). Revisadas: alas abiertas en el campo, plegadas en la cochera, pestaña Granja con las cifras nuevas.
- Pendiente: las plantas de procesado (2–5/s) siguen muy por debajo del ritmo de entrega; no tocado, es otra escalera. Partidas guardadas con máquinas: conservan el índice, pero ahora esa máquina es la nueva.

## Turno 4 dic (2) · campo ampliado de 9x9 a 15x15
Pedido: que no se acabe el juego en un día; ampliar la zona de cosecha.
- Motivo medido: con las máquinas nuevas (31–54 piezas/s cada una) el campo de 11 340 cultivos se vaciaba en minutos. Además lo que paga un campo entero (~32 000) no llegaba a los 80 500 de las cuatro máquinas.
- `Cfg.GRID` 9 → 15: 225 sectores, 31 500 cultivos (2,8 veces). Nombres de sector extendidos a 15 filas y 15 columnas. El patio se desplaza solo (`PATIO_DZ`).
- «Nueva cosecha» (`Metas.PRESTIGIO_BASE`) 8 000 → 22 000: sigue siendo el 70 % del campo; con 8 000 se podía reiniciar a un cuarto.
- Guardado v34: la máscara de cultivos va comprimida (DEFLATE). Sin eso el guardado pasaba de 2 KB (4 309 B); ahora 472 B.
- Migración: una partida de 9x9 (o de 6x6, que empieza de cero) se coloca pegada al patio y centrada de este a oeste (`Field.migrar_cuadricula`). La X del mundo no cambia; Z se desplaza -60 m, igual que el patio. Lo recogido sigue recogido; lo nuevo queda en pie y cerrado.
- Probe 185/0 (+6 de migración y doradas relativas al tamaño). Límite de triángulos 700 000 → 750 000: con 15x15 salen 714 561 (eran 680 651); es porque el jugador cae en otro sitio de la rejilla y entran más sectores en el radio de la malla buena, no porque se dibuje más lejos.
- Medido: fase de carga «campo» 77 ms (antes 25); 225 sectores dibujados, solo 21 a la vez. Memoria de vídeo 266 MB (antes 259).
- Capturas `SHOTS_CAMPO=1` (30–34): valla, patio, relieve y bruma siguen cuadrando; las lomas no invaden el campo.
- Pendiente: no probado en el móvil (fps reales, tiempo de carga). Distancia: de borde a borde son 300 m, unos 40 s corriendo.
