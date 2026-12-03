# Cosecha3D - Farming Simulation Game

## Estado: COMPLETO

Juego de simulación agrícola 3D para Android 11+ con cabina 1ª persona, terreno procedural sin seams, sombras dinámicas y HUD profesional.

## Características Implementadas

### Core
- ✅ Terreno mundo-escala procedural (sin seams)
- ✅ Iluminación global SSGI + SDFGI tiempo real
- ✅ Sombras cascadas 4-splits (16384 atlas)
- ✅ Cabina 1ª persona integrada
- ✅ HUD 3 modos (normalidad, cabina, mapa)

### Visuales
- ✅ Materiales PBR (acero, plástico, goma, cristal, madera)
- ✅ Dashboard instrumentos analógicos
- ✅ Efectos visuales (polvo, agua, deformación)
- ✅ Iconografía sin emojis (dibujada por código)

### Gameplay
- ✅ Maquinaria integrada (física + controles)
- ✅ Sistema de animaciones (ruedas, brazos)
- ✅ Integración GameManager
- ✅ Manager de assets procedurales

## Compilación

### Android (APK)
```bash
bash compilar.sh
```

### Localmente (Godot 4.4+)
1. Descargar Godot 4.4
2. Abrir: `cosecha3d/`
3. Play o Export > Android

## Instalación

**Android:**
1. Descargar: `Cosecha3D-seamless-signed.apk` (59MB)
2. Instalar: Tocar archivo o `adb install`
3. Jugar

## Controles

- **Tocar pantalla**: Interactuar
- **H**: Cambiar modo HUD
- **TAB**: Ocultar HUD
- **D**: Debug mode

## Assets

Ver: `ASSETS-GRATUITOS.md`

Modelos procedurales incluidos. Para importar assets externos:
1. Ejecutar: `bash descargar-assets.sh`
2. Descargar desde Sketchfab (CC0)
3. Copiar a: `cosecha3d/assets/models/`

## Estructura

```
cosecha3d/
├── src/
│   ├── Main.gd/tscn          # Entrada del juego
│   ├── GameManager.gd        # Coordinador
│   ├── Maquina.gd            # Máquina principal
│   ├── Cabina.gd             # Cabina 1ª persona
│   ├── HUD.gd                # Sistema HUD
│   ├── SombraGI.gd           # Iluminación
│   ├── Terreno.gd            # Terreno procedural
│   ├── AssetManager.gd       # Gestor assets
│   └── [más scripts]
├── salida/                   # APK compilado
├── ASSETS-GRATUITOS.md       # Guía assets
└── project.godot             # Configuración
```

## Commits Destacados

- `3451436`: HUD profesional (7 archivos)
- `994ec99`: Integración (máquina + gamemanager)
- `4527da1`: Fixes sombras + terreno
- `4e4765e`: Sistema assets

## Requisitos

- Godot 4.4+
- Android 11+ (para APK)
- 200MB espacio libre

## Próximas Mejoras

- [ ] Modelos 3D realistas desde Sketchfab
- [ ] Física avanzada (simulación campos)
- [ ] Guardado/carga de progreso
- [ ] Multijugador local
- [ ] Interfaz de configuración gráfica

## Licencia

Código: MIT
Assets procedurales: Libre

---

**Compilado**: 2026-12-03
**Rama**: apk
**Versión**: 1.0.0-beta
