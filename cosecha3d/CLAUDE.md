# Cosecha3D - Juego de Simulación de Agricultura

**Versión**: 1.0.0  
**Motor**: Godot 4.7.2  
**Plataforma**: Android (APK)  
**Idioma**: GDScript  

## Visión General

Cosecha3D es un simulador agrícola 3D en tiempo real para Android que permite al jugador gestionar un campo de cosecha con simulación física realista, dinámica de cultivos y herramientas de agricultura avanzadas.

## Estructura del Proyecto

```
cosecha3d/
├── src/                              # Código fuente principal
│   ├── Main.gd / Main.tscn           # Escena raíz del juego
│   ├── GameManager.gd                # Gestor global del juego
│   ├── Cabina.gd                     # Lógica de la máquina agrícola
│   ├── Terreno.gd                    # Generación y física del terreno
│   ├── Maquina.gd                    # Máquina jugable
│   ├── Campo.gd                      # Gestión del campo (cultivos)
│   ├── Controles.gd                  # Input táctil/teclado
│   └── [+40 más]                     # Ver sección "Módulos" abajo
│
├── assets/                           # Recursos del juego
│   ├── modelos/                      # Meshes 3D (.obj, .gltf)
│   ├── texturas/                     # Texturas PBR (albedo, normal, roughness, metallic)
│   ├── sonidos/                      # Audio (efectos, música)
│   └── particulas/                   # Sistemas de partículas
│
├── escenas/                          # Escenas Godot (.tscn)
│   ├── pantallas/                    # Splash, Título, Carga
│   │   ├── PantallaSplash.tscn
│   │   ├── PantallaTitulo.tscn
│   │   └── PantallaCarga.tscn
│   ├── juego/                        # Escenas de gameplay
│   │   ├── Main.tscn                 # Escena principal
│   │   ├── Cabina.tscn               # Interior de máquina
│   │   └── Campo.tscn                # Escena del campo
│   └── ui/                           # Interfaz de usuario
│       └── HUD.tscn                  # Pantalla en juego
│
├── documentacion/                    # Docs del proyecto
│   ├── ARQUITECTURA.md               # Diseño del sistema
│   ├── SISTEMAS.md                   # Detalles de cada sistema
│   └── BUILD.md                      # Instrucciones de compilación
│
├── project.godot                     # Configuración del proyecto
├── export_presets.cfg                # Presets de exportación (Android)
├── .gitignore                        # Archivos ignorados por git
└── README.md                         # Readme del repositorio
```

## Módulos Principales

### 1. Sistema de Física (FisicaAvanzada.gd)
- Aplicación de fricción y amortiguación
- Cálculo de impactos y colisiones
- Movimiento realista de máquina agrícola
- Simulación de pendientes y terreno

**Dependencias**: Node3D  
**Métodos clave**: `aplicar_friccion()`, `aplicar_amortiguacion()`, `calcular_impacto()`

### 2. Sistema de Renderizado (OptimizacionRendering.gd)
- Level of Detail (LOD) para mallas
- Culling de objetos fuera del viewport
- Caché de materiales PBR
- Forward+ renderer

**Dependencias**: RenderingServer  
**Métodos clave**: `aplicar_lod()`, `actualizar_culling()`, `cachear_materiales()`

### 3. Sistema HUD (HUD.gd, HUDAdvanced.gd)
- Interfaz en pantalla (velocidad, RPM, temperatura)
- Alertas y notificaciones
- Mapa mini
- Panel de información de máquina

**Arquitectura**: CanvasLayer + Control hijo
**Métodos clave**: `actualizar()`, `cambiar_modo()`, `add_alert()`

### 4. Sistema de Guardado (GuardadoPartida.gd)
- Serialización de estado de juego
- Compresión de datos
- Guardado por semilla
- Recuperación de partida

**Formato**: JSON comprimido  
**Métodos clave**: `guardar_partida()`, `cargar_partida()`, `generar_semilla()`

### 5. Sistema de Objetos (ObjectPool.gd)
- Pool de objetos reutilizables
- Gestión de memoria eficiente
- Reciclaje de instancias

**Métodos clave**: `obtener_objeto()`, `devolver_objeto()`, `vaciar_pool()`

### 6. Sistema de Entrada (Controles.gd)
- Mapeo táctil para Android
- Gestos (swipe, pinch, tap)
- Mapeo de teclado para debug

**Métodos clave**: `procesar_toque()`, `procesar_gesto()`, `mapear_entrada()`

### 7. Sistema de Animaciones (AnimacionesAvanzadas.gd)
- Tweens para herramienta
- Animaciones de máquina
- Efectos de transición
- Keyframes personalizados

**Métodos clave**: `animar_herramienta()`, `animar_maquina()`, `reproducir_efecto()`

### 8. Sistema de Partículas (ParticulesMejoradas.gd)
- Polvo de cosecha
- Lluvia y efectos ambientales
- Impactos y explosiones
- Emisión dinámica

**Métodos clave**: `crear_efecto_polvo()`, `crear_efecto_lluvia()`, `crear_efecto_humo()`

## Configuración

### project.godot
```ini
[application]
config/name = "Cosecha3D"
config/version = "1.0.0"
run/main_scene = "res://src/Main.tscn"

[rendering]
renderer/rendering_method = "forward_plus"
textures/vram_compression/import_etc2_astc = true

[android]
permissions = PackedStringArray("INTERNET", "READ_EXTERNAL_STORAGE")
```

### export_presets.cfg
- Target: Android
- Architecture: arm64-v8a
- Min SDK: 21
- Target SDK: 34
- Firma: Configurada en export.cfg

## Compilación y Exportación

### Requisitos
- Godot 4.7.2
- Android SDK (API 21+)
- JDK 11+
- Keystore para firma

### Pasos
1. Abrir proyecto en Godot 4.7.2
2. Proyecto → Exportar → Android
3. Seleccionar preset "Android"
4. Generar APK
5. Firmar con keystore

```bash
# Desde línea de comandos (futuro)
godot --export android --path . --headless
```

## Sistema de Escenas

### Flujo Principal
1. **PantallaSplash** → Logo de estudio (2s)
2. **PantallaTitulo** → Menú principal (Jugar/Configuración/Créditos)
3. **PantallaCarga** → Barra de progreso mientras se cargan assets
4. **Main (Gameplay)** → Campo principal del juego

### Jerarquía de Nodos en Main.tscn
```
Main (Node3D)
├── Camera3D
├── Iluminación
│   ├── DirectionalLight3D (Sol)
│   ├── WorldEnvironment (cielo, GI)
│   └── LightProbes
├── Terreno (Node3D)
│   ├── MeshInstance3D (heightmap)
│   └── CollisionShape3D
├── Objetos
│   ├── Maquina (CharacterBody3D)
│   ├── Cultivos (MultiMeshInstance3D)
│   └── [Objetos dinámicos]
├── HUD (CanvasLayer)
│   └── Control (renderizado de UI)
└── GameManager (Node)
    ├── SistemaMisiones
    ├── SistemaGuardado
    └── SistemaOptimizacion
```

## Gestión de Assets

### Texturas PBR
- **Albedo**: Color base, PNG 2048x2048
- **Normal**: Mapa de normales, PNG 2048x2048
- **Roughness**: Rugosidad (0-1), PNG 2048x2048
- **Metallic**: Metalicidad (0-1), PNG 2048x2048

**Ubicación**: `assets/texturas/[nombre]/`

### Modelos 3D
- Formato: GLTF 2.0 o OBJ
- Polígonos: Máx 50k para modelos principales
- Ubicación: `assets/modelos/`

### Sonidos
- Formato: OGG Vorbis (comprimido)
- Frecuencia: 44.1 kHz
- Ubicación: `assets/sonidos/[categoria]/`

## Optimizaciones Implementadas

1. **LOD (Level of Detail)**: Mallas se simplifican según distancia
2. **Object Pooling**: Reutilización de instancias
3. **Culling**: Objetos fuera de viewport no se renderizan
4. **Material Caching**: Materiales compartidos entre objetos
5. **Compresión**: Assets importados en VRAM

**Ver**: `OPTIMIZACION.md`

## Configuración de Calidad

Proyecto soporta 5 niveles de calidad:
1. **Ultra** (60 FPS target, Full quality)
2. **Alto** (60 FPS target, High quality)
3. **Normal** (45 FPS target, Medium quality)
4. **Bajo** (30 FPS target, Low quality)
5. **Muy Bajo** (30 FPS target, Minimum)

**Sistema**: `ConfiguracionGrafica.gd`

## Convenciones de Código

### GDScript
- **Nombres de variables**: `snake_case` (ej: `velocidad_actual`)
- **Nombres de funciones**: `snake_case` (ej: `actualizar_hud()`)
- **Nombres de clases**: `PascalCase` (ej: `ConfiguracionGrafica`)
- **Constantes**: `MAYUSCULAS` (ej: `VELOCIDAD_MAXIMA`)
- **Privadas**: Prefijo `_` (ej: `_calcular_interno()`)

### Estructura de Funciones
```gdscript
func mi_funcion(param1: Tipo1, param2: Tipo2) -> TipoRetorno:
	"""Descripción breve de qué hace la función."""
	# Implementación
	return resultado
```

## Testing

### Pruebas Manuales
- Gameplay básico: Conducción, cosecha, interacción
- UI: Menus, HUD, transiciones
- Rendimiento: FPS en diferentes calidades
- Guardado: Guardar/cargar partidas

### Pruebas de Compilación
- APK sin firma
- APK firmado
- Instalación en dispositivo real

## Dependencias Externas

Ninguna. Todo construido nativamente en Godot 4.7.2.

## Licencia

Privado - Eddie Real Ting

## Contacto

Desarrollo: Claude Haiku 4.5  
Repositorio: https://github.com/u0921985828-arch/Mousedroid

---

**Última actualización**: 3 de Diciembre de 2026  
**Estado**: En desarrollo - Compilación funcional
