# Compilar APK de Cosecha 3D

## Requisitos

- **Godot 4.4.1** (compatible con la versión del proyecto)
- **Android SDK** (API level 34)
- **Gradle 8.7+** (el wrapper se baja automáticamente)
- **Java 17+** (se recomienda Temurin)
- **Git**

## Opción 1: Compilar localmente (con Android SDK)

### 1. Instalar dependencias

#### En Ubuntu/Debian:
```bash
sudo apt-get install -y openjdk-17-jdk
```

#### Instalar Android SDK:
```bash
# Descargar cmdline-tools desde https://developer.android.com/studio#command-line-tools
# O usar sdkmanager si ya está disponible:
sdkmanager --install "platform-tools" "platforms;android-34" "build-tools;34.0.0"
```

#### Configurar SDK en el proyecto:
```bash
cd /home/user/Mousedroid/android
echo "sdk.dir=/path/to/android/sdk" > local.properties
```

### 2. Compilar desde Godot

**Opción A: Exportar directamente desde Godot**
1. Abrir proyecto en Godot 4.4.1
2. `Proyecto → Configuración de exportación`
3. Crear preset Android (si no existe)
4. Configurar:
   - **APK Output Path**: `../cosecha3d/salida/`
   - **Package Name**: `com.cosecha.three`
   - **Debuggable**: activado (debug) o desactivado (release)
5. Exportar → `Compilar y ejecutar` o `Compilar`

El APK sin firmar se genera en `cosecha3d/salida/`.

### 3. Firmar el APK (opcional, para Google Play o distribución)

```bash
cd /home/user/Mousedroid

# Si no tienes keystore:
keytool -genkey -v -keystore cosecha.keystore -keyalg RSA -keysize 2048 \
  -validity 10000 -alias cosecha-key

# Firmar APK:
jarsigner -verbose -sigalg SHA256withRSA -digestalg SHA-256 \
  -keystore cosecha.keystore \
  cosecha3d/salida/Cosecha3D-unsigned.apk cosecha-key

# Zipalign (alineación para Google Play):
zipalign -v 4 cosecha3d/salida/Cosecha3D-unsigned.apk \
  cosecha3d/salida/Cosecha3D-signed.apk
```

---

## Opción 2: GitHub Actions (sin SDK local)

### Requisitos
- Push a la rama `claude/new-session-si5x20` (o cualquier rama)
- El workflow se dispara automáticamente al tocar archivos en `android/`

### Pasos
1. Hacer cambios en `android/app/src/` o en esta rama
2. Hacer commit y push:
   ```bash
   git add .
   git commit -m "Cambios"
   git push origin claude/new-session-si5x20
   ```
3. GitHub Actions compila automáticamente
4. Descargar APK de:
   - **Artefactos de Actions**: `UsbMouse-apk`
   - **Rama `apk`**: `git fetch origin apk && git checkout apk && ls UsbMouse.apk`

---

## Opción 3: Compilar desde línea de comandos (Godot)

```bash
cd /home/user/Mousedroid/cosecha3d

# Exportar APK sin firmar:
godot --path . --export-debug android \
  salida/Cosecha3D-unsigned.apk

# O compilar release:
godot --path . --export-release android \
  salida/Cosecha3D-release.apk
```

---

## Troubleshooting

### "SDK location not found"
```bash
cd android
echo "sdk.dir=$HOME/Android/Sdk" > local.properties
# O donde esté tu SDK
```

### "Could not download kotlin-stdlib"
Esperar unos minutos (rate limit de Maven) e intentar de nuevo:
```bash
cd android && ./gradlew assembleDebug --no-daemon
```

### APK no se instala en Android 11+
El APK debe estar zipalineado. Usar:
```bash
zipalign -v 4 input.apk output-aligned.apk
```

---

## Verificar compilación

```bash
# Verificar que el APK está firmado (release):
jarsigner -verify -verbose cosecha3d/salida/Cosecha3D-signed.apk

# Instalar en móvil/emulador:
adb install cosecha3d/salida/Cosecha3D-signed.apk
```

---

## Archivos de salida esperados

- `cosecha3d/salida/Cosecha3D-unsigned.apk` → APK sin firmar (debug)
- `cosecha3d/salida/Cosecha3D-signed.apk` → APK firmado (distribución)
- `cosecha3d/salida/UsbMouse.apk` → Alias para servidor

Tamaño típico: **59 MB** (debug)
