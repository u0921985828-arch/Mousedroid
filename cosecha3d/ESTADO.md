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
- [ ] (8) Commit + push + APK

Resultado (2 dic):
- Probe 82 → 92 comprobaciones, 0 fallos (ruleta: dia, racha, extra, pesos; personaje: guardado y partida antigua).
- Capturas 1280x720 y 854x480 (39 + 39), 0 errores de script. Caso reservado: ruleta a 854x480 cabe entera.
- Desvio: la ruleta colgaba de un CanvasLayer y salia en la esquina (anclas contra 0x0) → se mide con el viewport.
- Desvio: el script de edicion pasaba CRLF a LF → ed.py normaliza y restaura el final de linea.
- Pendiente: sonidos de Sfx reconstruidos; sin probar en movil.
