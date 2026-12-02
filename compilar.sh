#!/bin/bash
# Compilar APK desde cualquier sesión de Claude Code
# Uso: ./compilar.sh [debug|release]

set -e

TIPO="${1:-debug}"
REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$REPO_ROOT/cosecha3d"
OUTPUT_DIR="$PROJECT_DIR/salida"

echo "🔨 Cosecha 3D — Compilar APK"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Tipo: $TIPO"
echo "Repo: $REPO_ROOT"

mkdir -p "$OUTPUT_DIR"

# Opción 1: GitHub Actions (recomendado si no hay SDK local)
if command -v gh &>/dev/null; then
    echo ""
    echo "📡 Disparando GitHub Actions..."
    cd "$REPO_ROOT"

    # Verificar que estamos en un repo git
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        echo "❌ No es un repositorio git"
        exit 1
    fi

    BRANCH=$(git rev-parse --abbrev-ref HEAD)
    echo "   Rama: $BRANCH"

    # Hacer push (dispara el workflow automáticamente)
    echo "   Pusheando cambios..."
    git push origin "$BRANCH" 2>/dev/null || {
        echo "   (Sin cambios nuevos o sin conexión)"
    }

    echo ""
    echo "✅ Workflow de GitHub Actions disparado"
    echo ""
    echo "📥 Descargar APK:"
    echo "   • Desde Actions: https://github.com/u0921985828-arch/Mousedroid/actions"
    echo "   • O desde rama 'apk': git fetch origin apk && git checkout apk"
    echo ""
    exit 0
fi

# Opción 2: Compilar localmente (si existe SDK)
if [ -z "$ANDROID_HOME" ] && [ ! -f "android/local.properties" ]; then
    echo ""
    echo "⚠️  Sin Android SDK configurado"
    echo ""
    echo "Para compilar localmente:"
    echo "  1. Instalar Android SDK (API 34, build-tools 34.0.0)"
    echo "  2. Configurar: echo 'sdk.dir=/path/to/sdk' > android/local.properties"
    echo "  3. O usar GitHub Actions (recomendado)"
    echo ""
    echo "Para GitHub Actions sin SDK local:"
    echo "  • Instalar GitHub CLI: https://cli.github.com/"
    echo "  • Después: ./compilar.sh"
    echo ""
    exit 1
fi

echo ""
echo "🔧 Compilando localmente..."
cd "$REPO_ROOT/android"

if [ "$TIPO" = "debug" ]; then
    ./gradlew --no-daemon assembleDebug
    APK="app/build/outputs/apk/debug/app-debug.apk"
else
    ./gradlew --no-daemon assembleRelease
    APK="app/build/outputs/apk/release/app-release.apk"
fi

if [ ! -f "$APK" ]; then
    echo "❌ Fallo en compilación"
    exit 1
fi

OUTPUT_APK="$OUTPUT_DIR/Cosecha3D-${TIPO}-$(date +%s).apk"
cp "$APK" "$OUTPUT_APK"

echo ""
echo "✅ APK compilado:"
echo "   $OUTPUT_APK"
echo "   $(du -h "$OUTPUT_APK" | cut -f1)"
echo ""
echo "📱 Instalar en móvil:"
echo "   adb install $OUTPUT_APK"
echo ""
