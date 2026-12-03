# Sistemas de Cosecha3D

## 1. Sistema de Física (FisicaAvanzada.gd)

### Propósito
Simular física realista de máquina agrícola con:
- Movimiento en terreno inclinado
- Fricción dinámica
- Amortiguación (suspensión)
- Cálculo de impactos

### Variables Principales
```gdscript
var velocidad: Vector3           # Velocidad actual
var aceleracion: Vector3         # Aceleración
var velocidad_angular: float     # Rotación
var masa: float = 1500.0         # kg
var friccion: float = 0.3        # Coef. fricción
var amortiguacion: float = 0.9   # Coef. amortiguación
```

### Métodos Clave

#### `aplicar_friccion(velocidad: Vector3, terreno_tipo: String) -> Vector3`
Calcula fricción según tipo de terreno:
- Hierba: 0.2 (bajo)
- Tierra: 0.5 (medio)
- Arena: 0.7 (alto)
- Roca: 0.9 (muy alto)

#### `aplicar_amortiguacion(velocidad: Vector3, dt: float) -> Vector3`
Simula suspensión que reduce vibraciones.

#### `calcular_impacto(velocidad: Vector3, normal: Vector3) -> Dictionary`
Retorna:
```gdscript
{
    "velocidad_rebote": Vector3,
    "danio": float,
    "sonido_impacto": String
}
```

### Integración
```gdscript
# En Maquina.gd
func _physics_process(delta: float) -> void:
    velocidad = fisica.aplicar_friccion(velocidad, terreno_actual)
    velocidad = fisica.aplicar_amortiguacion(velocidad, delta)
    velocity = move_and_slide()
```

---

## 2. Sistema de Renderizado y Optimización (OptimizacionRendering.gd)

### Propósito
Mantener 60 FPS optimizando:
- Level of Detail (LOD)
- Frustum Culling
- Material Caching
- Shadow Distance

### LOD System

```
Distancia      | Polígonos | Quality
0-10m          | 100%      | Ultra
10-30m         | 60%       | High
30-100m        | 30%       | Medium
100m+          | 10%       | Low
Fuera viewport | 0%        | Culled
```

#### `aplicar_lod(objeto: Node3D, camara: Camera3D) -> void`
```gdscript
var distancia = objeto.global_position.distance_to(camara.global_position)
match true:
    distancia < 10:
        objeto.mesh = mallas_hd[objeto.nombre]
    distancia < 30:
        objeto.mesh = mallas_mid[objeto.nombre]
    _:
        objeto.mesh = mallas_low[objeto.nombre]
```

### Culling

#### `actualizar_culling(viewport: Viewport) -> void`
Oculta objetos fuera del frustum de cámara.

### Material Caching

#### `cachear_materiales() -> void`
Pre-compila materiales:
```gdscript
var cache: Dictionary = {
    "pasto": StandardMaterial3D.new(),
    "tierra": StandardMaterial3D.new(),
    "agua": StandardMaterial3D.new(),
}

# Reutilizar
objeto.set_surface_override_material(0, cache["pasto"])
```

---

## 3. Sistema de HUD (HUD.gd, HUDAdvanced.gd)

### Arquitectura
```
CanvasLayer (organiza capas)
└── Control (hijo que dibuja)
    ├── Speedometer
    ├── RPM Gauge
    ├── Temperature display
    └── Minimap
```

### HUD.gd - Interfaz Principal

#### Estados de Pantalla
```gdscript
enum Modo {
    NORMALIDAD,      # 0: HUD normal compacto
    CABINA,          # 1: Vista de cabina
    MAPA_COMPLETO    # 2: Mapa del campo
}
```

#### `actualizar(rpm: float, velocidad: float, temp: float, comb: float, marcha: int)`
Se llama cada frame desde GameManager.

#### Dibujado
```gdscript
func _on_canvas_draw() -> void:
    match mode:
        0: _draw_normalidad(vp)
        1: _draw_cabina(vp)
        2: _draw_mapa(vp)
```

### HUDAdvanced.gd - Sistema de Alertas

#### Tipos de Alertas
```gdscript
enum TipoAlerta {
    INFO,        # 0: Información
    ADVERTENCIA, # 1: Advertencia
    ERROR,       # 2: Error crítico
    EXITO        # 3: Acción exitosa
}
```

#### `add_alert(message: String, alert_type: int, duration: float)`
```gdscript
hud_advanced.add_alert("¡Cosecha completada!", 3, 3.0)
hud_advanced.add_alert("Combustible bajo", 1, 5.0)
```

---

## 4. Sistema de Guardado (GuardadoPartida.gd)

### Formato de Guardado

```json
{
  "version": "1.0.0",
  "timestamp": "2026-12-03T10:20:00Z",
  "maquina": {
    "posicion": [100.5, 2.0, 50.3],
    "rotacion": 45.0,
    "velocidad_actual": 25.5,
    "combustible": 85.0,
    "desgaste_herramienta": 10.0
  },
  "campo": {
    "semilla": 12345,
    "cultivos": {
      "sector_0": {
        "tipo": "zanahoria",
        "madurez": [0.5, 0.6, 0.7, ...],
        "cosechados": [false, false, true, ...]
      }
    }
  },
  "estadisticas": {
    "tiempo_jugado": 3600,
    "cultivos_cosechados": 1250,
    "dinero": 50000
  }
}
```

### Métodos Clave

#### `guardar_partida() -> bool`
1. Recolecta datos
2. Serializa a JSON
3. Comprime con GZIP
4. Escribe a archivo
5. Retorna éxito/fallo

#### `cargar_partida(archivo: String) -> bool`
1. Lee archivo
2. Descomprime
3. Parsea JSON
4. Restaura estado
5. Retorna éxito/fallo

---

## 5. Sistema de Objetos Pool (ObjectPool.gd)

### Propósito
Reutilizar instancias para reducir garbage collection.

### Pools Configurados
- **Partículas**: 500 instancias
- **Efectos de impacto**: 100 instancias
- **Cultivos dinámicos**: 200 instancias

### Métodos

#### `obtener_objeto(tipo: String) -> Node`
```gdscript
var efecto = pool.obtener_objeto("impacto")
# Reutiliza del pool o crea nueva
efecto.global_position = impacto_pos
efecto.jugar()
```

#### `devolver_objeto(obj: Node) -> void`
```gdscript
# Cuando terminan de usar
pool.devolver_objeto(efecto)
# Se oculta y guarda en pool
```

---

## 6. Sistema de Entrada (Controles.gd)

### Mapeo de Entrada

#### Táctil
| Gesto | Acción |
|-------|--------|
| Tap | Usar herramienta |
| Swipe arriba | Acelerar |
| Swipe abajo | Frenar |
| Swipe izquierda | Girar izquierda |
| Swipe derecha | Girar derecha |
| Dos dedos pinch | Zoom cámara |

#### Teclado (Debug)
```
W/↑       → Adelante
S/↓       → Atrás
A/←       → Izquierda
D/→       → Derecha
Space     → Usar herramienta
+/-       → Zoom
P         → Pausar
L         → Toggle Debug Info
```

### Procesamiento de Entrada

```gdscript
func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        procesar_toque(event)
    elif event is InputEventScreenDrag:
        procesar_gesto(event)
```

---

## 7. Sistema de Animaciones (AnimacionesAvanzadas.gd)

### Tweens Configurados

#### Herramienta
```gdscript
# Bajar herramienta
var tween = crear_tween()
tween.tween_property(herramienta, "position:y", -1.0, 0.5)
tween.tween_callback(_on_herramienta_bajo)
```

#### Máquina
```gdscript
# Aceleración
tween = crear_tween()
tween.tween_property(engine, "rpm", 2000, 1.0)
```

---

## 8. Sistema de Partículas (ParticulesMejoradas.gd)

### Efectos Disponibles

#### `crear_efecto_polvo(pos: Vector3, intensidad: float) -> GPUParticles3D`
Polvo realista al cosechar.

#### `crear_efecto_lluvia(area: Vector3, intensidad: float) -> GPUParticles3D`
Lluvia ambiental.

#### `crear_efecto_humo(pos: Vector3, duracion: float) -> GPUParticles3D`
Humo de motor.

#### `crear_efecto_impacto(pos: Vector3, color: Color) -> Node3D`
Destello de impacto visual.

---

## 9. Sistema de Configuración Gráfica (ConfiguracionGrafica.gd)

### Niveles de Calidad

```gdscript
enum Calidad {
    ULTRA,       # 60 FPS, full quality
    ALTO,        # 60 FPS, high quality
    NORMAL,      # 45 FPS, medium quality
    BAJO,        # 30 FPS, low quality
    MUY_BAJO     # 30 FPS, minimum
}
```

### Parámetros por Nivel

| Parámetro | Ultra | Alto | Normal | Bajo | Muy Bajo |
|-----------|-------|------|--------|------|----------|
| Resolución | 1080p | 1080p | 720p | 540p | 540p |
| LOD | Full | High | Med | Low | Very Low |
| Sombras | On | On | Reduced | Off | Off |
| Partículas | 100% | 100% | 70% | 30% | 10% |
| AO | On | On | Off | Off | Off |

---

## 10. Sistema de Gestión de Assets (AssetManager.gd)

### Importación
```gdscript
# Precarga assets
func cargar_assets_escena(nombre_escena: String) -> void:
    var ruta = "res://assets/" + nombre_escena
    var loader = ResourceLoader.new()
    # Precarga recursos
```

### Caché
```gdscript
var cache_texturas: Dictionary = {}
var cache_modelos: Dictionary = {}

func obtener_textura(ruta: String) -> Texture2D:
    if cache_texturas.has(ruta):
        return cache_texturas[ruta]
    var tex = load(ruta)
    cache_texturas[ruta] = tex
    return tex
```

---

## Integración entre Sistemas

```
GameManager
    ↓ ↓ ↓ ↓ ↓
    
Input → Controles → Maquina → Física → Terreno
    ↓                              ↓
    └──────────────→ HUD ←─────────┘
    
Guardado ← Campo ← Lógica
    ↓
Persistencia

Renderizado (LOD, Culling, Cache)
    ↓
OptimizacionRendering

Animaciones ← Tweens ← Eventos
Partículas ← Efectos ← Lógica
Configuración ← Calidad Gráfica ← Ajustes
```

---

**Versión**: 1.0  
**Última actualización**: 3 Dic 2026
