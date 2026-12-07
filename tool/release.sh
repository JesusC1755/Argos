#!/usr/bin/env bash
# Prepara un release de Argos: sube la versión, comprueba, compila, verifica la firma y deja
# dist/v<versión>/ con el APK, SHA256SUMS.txt y un borrador de las notas.
#
#   tool/release.sh <versión> [número de compilación] [--no-build]
#
#   tool/release.sh 0.2.1          sube el número de compilación (el que sigue a «+») en uno
#   tool/release.sh 0.3.0 10       fija el número de compilación
#   tool/release.sh 0.2.1 --no-build   no compila: usa el APK que ya hay en build/ (si es de esa versión)
#
# NO hace commit, etiqueta ni subida: eso lo haces tú (la firma y la cuenta de GitHub son tuyas).
# Variables: DIST_DIR (carpeta de entregables, por defecto «dist»), EXPECTED_CERT_SHA256 (huella
# de la clave de firma; si no coincide, se aborta).
set -euo pipefail

cd "$(dirname "$0")/.."

EXPECTED_CERT_SHA256="${EXPECTED_CERT_SHA256:-75e860d1656587d43f3cfe399e6b2bda51480a56990b759e8ec188602d93bf8b}"
DIST_DIR="${DIST_DIR:-dist}"
APK_BUILT="build/app/outputs/flutter-apk/app-release.apk"

version=""
build_number=""
build=1
for arg in "$@"; do
  case "$arg" in
    --no-build) build=0 ;;
    *)
      if [ -z "$version" ]; then version="$arg"; else build_number="$arg"; fi
      ;;
  esac
done

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Uso: tool/release.sh <X.Y.Z> [número de compilación] [--no-build]" >&2
  exit 64
fi
if [ -n "$build_number" ] && [[ ! "$build_number" =~ ^[0-9]+$ ]]; then
  echo "El número de compilación debe ser un entero: $build_number" >&2
  exit 64
fi

out="$DIST_DIR/v$version"
if [ -e "$out" ]; then
  echo "Ya existe $out: bórralo a mano si quieres rehacer ese release." >&2
  exit 1
fi

# --- versión en pubspec.yaml ---
current=$(sed -n 's/^version: *//p' pubspec.yaml | head -1)
current_build="${current#*+}"
if [ -z "$build_number" ]; then build_number=$((current_build + 1)); fi
new="$version+$build_number"
if [ "$new" != "$current" ]; then
  sed -i "s/^version: .*/version: $new/" pubspec.yaml
fi
echo "==> Versión: $current -> $new"

if [ -n "$(git status --porcelain -- . ':!pubspec.yaml' ':!dist' 2>/dev/null)" ]; then
  echo "AVISO: hay cambios sin commitear además de pubspec.yaml; el APK los incluirá." >&2
fi

# --- comprobaciones ---
echo "==> flutter analyze"
flutter analyze
echo "==> flutter test"
flutter test

# --- compilación ---
if [ "$build" -eq 1 ]; then
  echo "==> flutter build apk --release"
  flutter build apk --release
else
  echo "==> --no-build: se usa $APK_BUILT"
fi
[ -f "$APK_BUILT" ] || { echo "No existe $APK_BUILT" >&2; exit 1; }

# --- herramientas del SDK de Android ---
build_tools() {
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
  local tool
  tool=$(ls -d "$sdk"/build-tools/*/"$1" 2>/dev/null | sort -V | tail -1 || true)
  [ -n "$tool" ] || { echo "No encuentro $1 en $sdk/build-tools" >&2; exit 1; }
  echo "$tool"
}
apksigner=$(build_tools apksigner)
aapt=$(build_tools aapt)

# --- verificación del APK ---
echo "==> Verificando firma y versión"
cert=$("$apksigner" verify --print-certs "$APK_BUILT" | sed -n 's/^Signer #1 certificate SHA-256 digest: //p')
if [ "$cert" != "$EXPECTED_CERT_SHA256" ]; then
  echo "La firma del APK no es la de Argos." >&2
  echo "  esperada: $EXPECTED_CERT_SHA256" >&2
  echo "  obtenida: ${cert:-ninguna}" >&2
  echo "Sin la misma clave nadie podrá actualizar encima de lo instalado. Revisa android/key.properties." >&2
  exit 1
fi
badging=$("$aapt" dump badging "$APK_BUILT" | sed -n '1p')
case "$badging" in
  *"versionName='$version'"*"versionCode='$build_number'"* | *"versionCode='$build_number'"*"versionName='$version'"*) ;;
  *)
    echo "El APK no es de la versión $new: $badging" >&2
    exit 1
    ;;
esac

# --- entregables ---
apk="Argos-$version-Android-arm64.apk"
mkdir -p "$out"
cp "$APK_BUILT" "$out/$apk"
(cd "$out" && sha256sum "$apk" > SHA256SUMS.txt && sha256sum -c SHA256SUMS.txt)

last_tag=$(git describe --tags --abbrev=0 2>/dev/null || true)
range="${last_tag:+$last_tag..}HEAD"
{
  echo "## Argos $version"
  echo
  echo "<!-- Borrador: reescribe las novedades en lenguaje de usuario. Commits desde ${last_tag:-el principio}: -->"
  echo
  echo "### Novedades"
  git log --no-merges --pretty='- %s' "$range" | grep -v '^- \(chore\|docs\|test\|refactor\)' || true
  echo
  echo "### Descargas"
  echo
  echo "| Archivo | Para |"
  echo "|---|---|"
  echo "| \`$apk\` | Android 7.0 o superior, teléfonos de 64 bits (casi todos desde 2017) |"
  echo "| \`SHA256SUMS.txt\` | Suma para comprobar que el archivo no se dañó al descargarlo |"
  echo
  echo "### Instalación"
  echo
  echo "Descarga el APK, ábrelo y permite instalar apps de origen desconocido cuando te lo pida. Si ya tienes una versión anterior, se actualiza encima sin perder tus suscripciones ni tu historial (la firma es la misma). Después de instalar, abre Argos de nuevo."
} > "$out/NOTAS-v$version.md"

echo
echo "Listo: $out"
ls -la "$out"
cat <<MSG

Siguientes pasos (a mano):
  1. Reescribe las novedades en $out/NOTAS-v$version.md y prueba el APK en el teléfono.
  2. git add pubspec.yaml && git commit -m "chore: versión $new" && git tag v$version
  3. git push origin main --tags
  4. En GitHub, crea el release v$version con esas notas y adjunta el APK y SHA256SUMS.txt.
MSG
