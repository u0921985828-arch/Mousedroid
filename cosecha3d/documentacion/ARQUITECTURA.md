# Arquitectura de Cosecha3D

## Diseño General

Cosecha3D sigue un patrón **MVC (Model-View-Controller)** adaptado para Godot:

```
┌─────────────────────────────────────────────────┐
│          GameManager (Controlador Global)       │
├─────────────────────────────────────────────────┤
│                                                 │
│  ┌──────────────┐  ┌──────────────┐             │
│  │  Campo 3D    │  │  HUD/UI      │             │
│  │  (Modelo)    │  │  (Vista)     │             │
│  └──────────────┘  └──────────────┘             │
│        │                   △                    │
│        │                   │ update              │
│        └───────────────────┘                    │
│                                                 │
│  ┌──────────────────────────────────────────┐  │
│  │  Maquina (CharacterBody3D)               │  │
│  │  - Movimiento físico                     │  │
│  │  - Herramientas                          │  │
│  │  - Input handling                        │  │
│  └──────────────────────────────────────────┘  │
│                                                 │
│  ┌──────────────────────────────────────────┐  │
│  │  Sistemas Auxiliares                     │  │
│  │  - Guardado/Carga                        │  │
│  │  - Optimización                          │  │
│  │  - Animaciones                           │  │
│  └──────────────────────────────────────────┘  │
│                                                 │
└─────────────────────────────────────────────────┘
```

## Capas de Abstracción

### Capa 1: Entrada (Input Layer)
**Responsables**: `Controles.gd`

Maneja:
- Input táctil (gestos)
- Mapeo de teclas
- Estados de entrada

```gdscript
# Flujo
Input → Controles → Maquina → Física
```

### Capa 2: Lógica de Juego (Game Logic Layer)
**Responsables**: `Maquina.gd`, `Campo.gd`, `GameManager.gd`

Maneja:
- Estado del jugador
- Lógica de cosecha
- Eventos de juego
- Gestión del turno

### Capa 3: Renderizado (Rendering Layer)
**Responsables**: `OptimizacionRendering.gd`, `LODManager.gd`, `CacheMateriales.gd`

Maneja:
- Level of Detail
- Culling
- Caché de materiales
- Renderizado de UI

### Capa 4: Persistencia (Data Layer)
**Responsables**: `GuardadoPartida.gd`, `AssetManager.gd`

Maneja:
- Guardado/carga de datos
- Gestión de assets
- Configuración

## Patrones de Diseño

### 1. Singleton (GameManager)
```gdscript
# En GameManager.gd
var instance: GameManager
static func get_instance() -> GameManager:
    if instance == null:
        instance = GameManager.new()
    return instance
```

**Uso**: Acceso global a GameManager sin pasar referencias

### 2. Object Pool (ObjectPool.gd)
```gdscript
class ObjectPool:
    func obtener_objeto() -> Node:
        # Reutilizar o crear nuevo
    func devolver_objeto(obj: Node) -> void:
        # Resetear y guardar en pool
```

**Beneficio**: Reduce GC pressure, mejor rendimiento

### 3. Observer Pattern (Eventos)
```gdscript
# Emisor
signal cultivo_cosechado(cantidad: int)
emit_signal("cultivo_cosechado", 10)

# Receptor
campo.cultivo_cosechado.connect(_on_cultivo_cosechado)
```

### 4. Strategy Pattern (Calidades Gráficas)
```gdscript
# En ConfiguracionGrafica.gd
class EstrategiaCalidad:
    func aplicar() -> void: pass

class CalidadUltra(EstrategiaCalidad):
    func aplicar() -> void: # Ultra settings
```

## Flujos Principales

### Flujo de Inicialización
```
1. Main.tscn carga
2. GameManager._ready() → inicializa sistemas
3. Campo genera terreno
4. Maquina se posiciona
5. HUD se conecta a GameManager
6. Juego listo (input habilitado)
```

### Flujo de Cosecha
```
1. Input táctil (zona cosecha)
2. Controles.procesar_toque()
3. Maquina.usar_herramienta()
4. FisicaAvanzada.calcular_impacto()
5. Campo.cosechar_cultivos()
6. HUD.actualizar_estadísticas()
7. GuardadoPartida.guardar_progreso()
```

### Flujo de Guardado
```
1. Usuario presiona "Guardar"
2. GuardadoPartida.preparar_datos()
   - Estado de Maquina
   - Estado de Campo
   - Estadísticas
3. Serializar a JSON
4. Comprimir con GZIP
5. Escribir a archivo
6. Mostrar confirmación en HUD
```

## Comunicación entre Sistemas

### Señales Globales (Node)
```gdscript
# Definidas en GameManager
signal juego_pausado
signal juego_reanudado
signal nivel_completado
signal cambiada_calidad_grafica(nivel: int)
```

### Referencias Directas
```gdscript
# En Maquina.gd
var game_manager: GameManager
func _ready() -> void:
    game_manager = GameManager.get_instance()
    game_manager.juego_pausado.connect(_on_juego_pausado)
```

## Gestión de Memoria

### Desasignación de Recursos
1. **Texturas**: Godot gestiona VRAM automáticamente
2. **Sounds**: Se liberan tras finalizar
3. **Mallas**: Reutilizadas via Object Pool
4. **Señales**: Desconectar en `_exit_tree()`

```gdscript
func _exit_tree() -> void:
    game_manager.juego_pausado.disconnect(_on_juego_pausado)
```

### Monitoreo
```gdscript
# Debug info (HUDAdvanced.gd)
var memory_mb = OS.get_static_memory_usage() / 1024.0 / 1024.0
print("Memoria: %.1f MB" % memory_mb)
```

## Performance Budgets

| Subsistema | Budget | Actual |
|-----------|--------|--------|
| Física    | 2 ms   | 1.5 ms |
| Render    | 8 ms   | 6 ms   |
| Audio     | 1 ms   | 0.5 ms |
| Lógica    | 3 ms   | 2.5 ms |
| **Total** | 16 ms  | 12 ms  |

*Target: 60 FPS (16.67 ms/frame)*

## Threading (Futuro)

Godot soporta hilos. Para futuras optimizaciones:
```gdscript
# Generación de terreno en thread
var thread = Thread.new(_generar_terreno_async)
var resultado = thread.wait_to_finish()
```

## Escalabilidad

### Dispositivos Bajos
- Reducir poligonos con LOD
- Desactivar sombras
- Reducir resolución de texturas
- Limitar partículas

### Dispositivos Altos
- Full quality textures
- Ray-traced shadows (futuro)
- Post-processing effects
- Más partículas

---

**Versión**: 1.0  
**Última actualización**: 3 Dic 2026
