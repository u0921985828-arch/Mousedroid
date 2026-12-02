#!/bin/bash
# Compilar Cosecha3D APK - detección automática de métodos

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/cosecha3d" && pwd)"
OUTPUT_DIR="$PROJECT_DIR/salida"
mkdir -p "$OUTPUT_DIR"

echo "🔨 COMPILANDO COSECHA3D"
echo "📁 Proyecto: $PROJECT_DIR"
echo "💾 Salida: $OUTPUT_DIR"
echo ""

# Método 1: GitHub Actions (si gh CLI está disponible)
if command -v gh &> /dev/null; then
    echo "✅ GitHub CLI detectado"
    echo "📡 Despachando a GitHub Actions..."

    cd "$PROJECT_DIR"
    gh workflow run apk-build.yml --ref apk 2>/dev/null || {
        echo "⚠️  Workflow no disponible, intentando método alternativo..."
        METHOD=1
    }

    if [ -z "$METHOD" ]; then
        echo "⏳ Compilación despachada a GitHub Actions"
        echo "📌 Verifica el progreso en: https://github.com/u0921985828-arch/Mousedroid/actions"
        exit 0
    fi
fi

# Método 2: Godot CLI (si está instalado)
if command -v godot &> /dev/null; then
    echo "✅ Godot detectado"
    echo "🎮 Exportando a Android..."

    cd "$PROJECT_DIR"

    # Configurar export template si es necesario
    if [ ! -d ~/.local/share/godot/export_templates/4.4.stable ]; then
        echo "📥 Descargando export templates..."
        godot --headless --export-templates-print || true
    fi

    # Exportar APK
    godot --headless \
        --export-release "Android" \
        "$OUTPUT_DIR/Cosecha3D.apk" \
        2>&1 || {
        echo "⚠️  Exportación falló"
        exit 1
    }

    if [ -f "$OUTPUT_DIR/Cosecha3D.apk" ]; then
        SIZE=$(du -h "$OUTPUT_DIR/Cosecha3D.apk" | cut -f1)
        echo "✅ APK compilado: $SIZE"
        echo "📦 Ubicación: $OUTPUT_DIR/Cosecha3D.apk"
        exit 0
    fi
fi

# Método 3: Gradle local (si SDK Android está disponible)
if [ -n "$ANDROID_SDK_ROOT" ] && command -v gradle &> /dev/null; then
    echo "✅ Android SDK + Gradle detectados"
    echo "🔨 Compilando con Gradle..."

    cd "$PROJECT_DIR/android"

    gradle assembleRelease -x lint \
        -Dorg.gradle.jvmargs="-Xmx4g" \
        2>&1 || {
        echo "⚠️  Gradle build falló"
        exit 1
    }

    APK=$(find . -name "*.apk" -type f -mmin -5 | head -1)
    if [ -n "$APK" ]; then
        cp "$APK" "$OUTPUT_DIR/"
        echo "✅ APK compilado desde Gradle"
        exit 0
    fi
fi

echo "❌ No hay método de compilación disponible"
echo "   • Instala GitHub CLI (gh)"
echo "   • O instala Godot 4.4+"
echo "   • O configura Android SDK + Gradle"
exit 1
