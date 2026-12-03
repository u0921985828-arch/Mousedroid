# Assets Gratuitos para Cosecha3D

## Modelos 3D (CC0 / CC-BY)

### Tractores & Maquinaria
- **Sketchfab**: Buscar "tractor low poly" - filtrar CC0
- **CGTrader Free**: Modelos básicos de máquinas agrícolas
- **TurboSquid Free**: Maquinaria industrial reutilizable

### Plantas & Cultivos
- **Ambientcg Vegetation**: Modelos de plantas CC0
- **Quaternius**: Modelos voxel-style gratuitos

## Texturas PBR (CC0)

### AmbientCG
- Suelo: `soil_grass_01` (excelente)
- Metal: `metal_corrugated_01`
- Madera: `wood_planks_01`
Descargar desde: ambientcg.com

### Textures.com (Substance)
- Plan gratuito con límite de descargas

## Cómo Importar en Godot

### Modelos (FBX/GLTF)
1. Descargar archivo
2. Copiar a: `cosecha3d/assets/models/`
3. Godot importa automáticamente
4. Cargar con: `load("res://assets/models/tractor.gltf")`

### Texturas
1. Copiar PNG/JPG a: `cosecha3d/assets/textures/`
2. En editor: arrastar a StandardMaterial3D
3. Configurar: Albedo, Normal, Roughness, Metallic

## Integración Código

```gdscript
# Cargar modelo descargado
var tractor = load("res://assets/models/tractor_free.gltf").instantiate()
add_child(tractor)

# O usar generador procedural
var am = AssetManager.new()
var tractor_proc = am.crear_tractor_basico()
add_child(tractor_proc)
```

## Sitios Recomendados

| Sitio | Tipo | Licencia | Acceso |
|-------|------|---------|--------|
| ambientcg.com | Texturas | CC0 | Gratis |
| sketchfab.com | Modelos | Varias | Filtrar CC0 |
| quaternius.com | Modelos | CC0 | Gratis |
| opengameart.org | Todo | Varias | Gratis |
| kenney.nl | 3D/2D | CC0 | Gratis |

## Próximas Mejoras

- [ ] Importar modelo tractor realista
- [ ] Texturas campo con variaciones
- [ ] Árboles y vegetación dinámica
- [ ] Efectos particulares (polvo, agua)
