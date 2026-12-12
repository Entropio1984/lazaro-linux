#!/bin/sh
# Prueba la firma del repositorio del USB (build.sh lo firma con la llave
# oficial de Lázaro; los paquetes propios siguen con la llave de la caché):
#   - el instalador quita las llaves que solo servían para la ISO, nunca
#     la oficial (lazaro.rsa.pub) ni nada fuera de /etc/apk/keys;
#   - en Alpine, con el apk de verdad: un índice firmado por una llave en
#     la que el equipo confía deja instalar un paquete firmado por otra
#     que el equipo no tiene (así un equipo instalado usa el USB), y un
#     índice firmado por una llave desconocida se rechaza.
#
#   pruebas/firma-usb.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# --- El instalador: qué llaves quita -------------------------------------
sed -n '/^repos_definitivos()/,/^}/p' "$DIR/live/usr/sbin/lazaro-instalar" > "$TMP/funcion.sh"
es "el instalador tiene repos_definitivos" '[ -s "$TMP/funcion.sh" ]'
escribir_repos() { :; }
. "$TMP/funcion.sh"

nueva_raiz() {
	rm -rf "$TMP/raiz"
	mkdir -p "$TMP/raiz/etc/apk/keys" "$TMP/raiz/etc/lazaro"
	for k in alpine-devel.rsa.pub lazaro.rsa.pub lazaro-linux.rsa.pub lazaro-usb-prueba.rsa.pub; do
		: > "$TMP/raiz/etc/apk/keys/$k"
	done
	: > "$TMP/raiz/etc/lazaro/importante"
}
llave() { [ -f "$TMP/raiz/etc/apk/keys/$1" ]; }

nueva_raiz
LAZARO_LLAVE="lazaro-linux.rsa.pub"
repos_definitivos "$TMP/raiz"
es "ISO oficial: fuera la llave de la caché" '! llave lazaro-linux.rsa.pub'
es "ISO oficial: la oficial se queda" 'llave lazaro.rsa.pub'
es "ISO oficial: las de Alpine se quedan" 'llave alpine-devel.rsa.pub'

nueva_raiz
LAZARO_LLAVE="lazaro-linux.rsa.pub lazaro-usb-prueba.rsa.pub"
repos_definitivos "$TMP/raiz"
es "ISO de prueba: fuera las dos llaves de la ISO" '! llave lazaro-linux.rsa.pub && ! llave lazaro-usb-prueba.rsa.pub'
es "ISO de prueba: la oficial se queda" 'llave lazaro.rsa.pub'

nueva_raiz
LAZARO_LLAVE="lazaro.rsa.pub ../../lazaro/importante"
repos_definitivos "$TMP/raiz"
es "nunca quita la oficial aunque venga en la lista" 'llave lazaro.rsa.pub'
es "nunca borra fuera de /etc/apk/keys" '[ -f "$TMP/raiz/etc/lazaro/importante" ]'

nueva_raiz
LAZARO_LLAVE=""
repos_definitivos "$TMP/raiz"
es "sin LAZARO_LLAVE no quita nada" 'llave lazaro-linux.rsa.pub && llave lazaro.rsa.pub'

# --- build.sh: la llave del USB ------------------------------------------
es "build.sh pasa LAZARO_APK_KEY al contenedor" 'grep -q -- "-e LAZARO_APK_KEY" "$DIR/build.sh"'
es "build.sh saca LAZARO_APK_KEY del entorno" 'grep -q "^unset LAZARO_APK_KEY" "$DIR/build.sh"'
es "build.sh exige que la clave sea la de repo/lazaro.rsa.pub" 'grep -q "cmp -s \"\$LLAVE_ISO.pub\" \"\$LAZARO_DIR/repo/lazaro.rsa.pub\"" "$DIR/build.sh"'
es "build.sh firma el índice del USB con la llave de la ISO" 'grep -q "ABUILD_USERCONF=" "$DIR/build.sh"'

# --- apk de verdad (solo en Alpine) --------------------------------------
if ! command -v apk >/dev/null 2>&1; then
	echo "(sin apk: la parte de apk se prueba dentro de Alpine)"
else
	apk add -q abuild openssl
	mkdir -p "$TMP/repo/$(apk --print-arch)" "$TMP/confia" "$TMP/otra"
	ARCH="$(apk --print-arch)"
	# Un paquete de Alpine (firmado por Alpine, llave que el equipo de
	# prueba no tendrá) dentro de un índice firmado por "lazaro".
	apk fetch -q -o "$TMP/repo/$ARCH" alpine-baselayout-data
	(cd "$TMP/repo/$ARCH" && apk index -q -o APKINDEX.tar.gz --rewrite-arch "$ARCH" ./*.apk)
	(umask 077; openssl genrsa -out "$TMP/lazaro.rsa" 2048 2>/dev/null)
	openssl rsa -in "$TMP/lazaro.rsa" -pubout -out "$TMP/lazaro.rsa.pub" 2>/dev/null
	(umask 077; openssl genrsa -out "$TMP/otra.rsa" 2048 2>/dev/null)
	openssl rsa -in "$TMP/otra.rsa" -pubout -out "$TMP/otra/otra.rsa.pub" 2>/dev/null
	abuild-sign -q -k "$TMP/lazaro.rsa" -p lazaro.rsa.pub "$TMP/repo/$ARCH/APKINDEX.tar.gz"
	cp "$TMP/lazaro.rsa.pub" "$TMP/confia/"
	es "el índice lleva la firma de lazaro.rsa.pub" \
		'tar -tzf "$TMP/repo/$ARCH/APKINDEX.tar.gz" | grep -q "^\.SIGN\.[A-Z0-9]*\.lazaro\.rsa\.pub$"'

	instalar() { # LLAVES RAIZ
		apk add -q --root "$2" --initdb --no-network --no-scripts --no-cache \
			--keys-dir "$1" --repositories-file /dev/null --repository "$TMP/repo" \
			alpine-baselayout-data
	}
	es "confiando solo en la llave del índice, instala el paquete" \
		'instalar "$TMP/confia" "$TMP/r1" 2>"$TMP/r1.err"'
	[ ! -s "$TMP/r1.err" ] || cat "$TMP/r1.err" >&2
	es "el paquete quedó instalado" '[ -f "$TMP/r1/etc/hostname" ] || [ -f "$TMP/r1/etc/fstab" ]'
	es "con una llave desconocida, se rechaza" \
		'! instalar "$TMP/otra" "$TMP/r2" 2>/dev/null'
fi

echo "$n pruebas, $fallos fallos"
[ "$fallos" -eq 0 ]
