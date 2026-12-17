#!/bin/sh
# Prueba la firma del repositorio del USB (repo/firmar-usb.py lo vuelve
# a firmar con la llave oficial después de compilar; los paquetes propios
# siguen con la llave de la caché):
#   - el instalador quita las llaves que solo servían para la ISO, nunca
#     la oficial (lazaro.rsa.pub) ni nada fuera de /etc/apk/keys;
#   - firmar-usb.py (con xorriso): cambia solo la firma del índice, deja
#     el arranque y el nombre del volumen, rehace el .sha256, borra la
#     llave de prueba y se niega sin la llave oficial cuando hace falta;
#   - en Alpine, con el apk de verdad: un índice firmado por firmar-usb.py
#     con una llave en la que el equipo confía deja instalar un paquete
#     firmado por otra que el equipo no tiene (así un equipo instalado usa
#     el USB), y con una llave desconocida se rechaza.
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

# --- build.sh y el flujo: la llave privada nunca entra a la compilación ---
es "build.sh no recibe LAZARO_APK_KEY" '! grep -q "LAZARO_APK_KEY" "$DIR/build.sh"'
es "build.sh confía en la oficial (repo/lazaro.rsa.pub) al arrancar" 'grep -q "cp \"\$LAZARO_DIR/repo/lazaro.rsa.pub\" /etc/apk/keys/" "$DIR/build.sh" && grep -q -- "--hostkeys" "$DIR/build.sh"'
FLUJO="$DIR/.github/workflows/lazaro-iso.yml"
es "el flujo solo da la llave al paso que firma (ni build.sh, ni env del flujo o del trabajo)" '! awk "/^[^ #]/ || /^  [^ #]/ { paso = \"\" } /^      - / { paso = \$0 } /^ *#/ { next } /LAZARO_APK_KEY/ && paso !~ /name: Firmar el USB\$/ { m = 1 } END { exit !m }" "$FLUJO"'
es "el flujo firma el USB con repo/firmar-usb.py en las tres ISOs" '[ "$(grep -c "python3 repo/firmar-usb.py" "$FLUJO")" -eq 3 ]'
# Cada línea con el secreto tiene que ser exactamente esta (sin otros
# "||" que lo den en otras ramas).
LINEA_LLAVE="LAZARO_APK_KEY: \${{ (github.ref == 'refs/heads/main' || startsWith(github.ref, 'refs/tags/v')) && github.event_name != 'pull_request' && secrets.LAZARO_APK_KEY || '' }}"
es "el flujo solo da la llave en main y versiones, nunca a un PR" \
	'[ "$(grep -c "LAZARO_APK_KEY" "$FLUJO")" -eq "$(grep -cxF "          $LINEA_LLAVE" "$FLUJO")" ] && [ "$(grep -cxF "          $LINEA_LLAVE" "$FLUJO")" -eq 3 ]'

# --- firmar-usb.py con una ISO de mentira --------------------------------
FIRMAR="$DIR/repo/firmar-usb.py"
if ! command -v xorriso >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; then
	echo "(sin xorriso o python3: firmar-usb.py se prueba donde estén)"
else
	ISO="$TMP/iso"
	mkdir -p "$ISO/raiz/apks/x86_64" "$ISO/raiz/boot" "$ISO/salida"
	(umask 077; openssl genrsa -out "$ISO/cache.rsa" 2048 2>/dev/null)
	openssl rsa -in "$ISO/cache.rsa" -pubout -out "$ISO/cache.rsa.pub" 2>/dev/null
	(umask 077; openssl genrsa -out "$ISO/salida/llave-usb-prueba.rsa" 2048 2>/dev/null)
	openssl rsa -in "$ISO/salida/llave-usb-prueba.rsa" -pubout -out "$ISO/salida/llave-usb-prueba.rsa.pub" 2>/dev/null
	# Un índice firmado con la llave "de la caché", como lo deja mkimage.
	python3 - "$FIRMAR" "$ISO" <<'PY'
import importlib.util, io, sys, tarfile, gzip, os
spec = importlib.util.spec_from_file_location("f", sys.argv[1]); f = importlib.util.module_from_spec(spec); spec.loader.exec_module(f)
d = sys.argv[2]
b = io.BytesIO()
with tarfile.open(fileobj=b, mode="w") as t:
    datos = b"C:Q1abc=\nP:hola\nV:1-r0\n\n"
    ti = tarfile.TarInfo("APKINDEX"); ti.size = len(datos); t.addfile(ti, io.BytesIO(datos))
sin = gzip.compress(b.getvalue())
open(os.path.join(d, "sin"), "wb").write(sin)
firmado = f.firmar_indice(sin, os.path.join(d, "cache.rsa"), os.path.join(d, "cache.rsa.pub"), "lazaro-linux.rsa.pub", d)
# Como el tar de Alpine (abuild-sign): la firma con cabecera PAX y sin cierre.
z = __import__("zlib").decompressobj(16 + 15); firma_tar = z.decompress(firmado)
firma = firma_tar[512:512 + 256]
ti = tarfile.TarInfo(".SIGN.RSA.lazaro-linux.rsa.pub"); ti.size = len(firma)
ti.pax_headers = {"mtime": "1765497600.5"}
pax = ti.tobuf(format=tarfile.PAX_FORMAT) + firma
pax += b"\0" * (-len(pax) % 512)
assert not pax[:100].split(b"\0")[0].startswith(b".SIGN.")
open(os.path.join(d, "raiz/apks/x86_64/APKINDEX.tar.gz"), "wb").write(gzip.compress(pax) + z.unused_data)
PY
	# Como la Completa de 64 bits: nvidia/ con el sysroot y el .run de la 470.
	mkdir -p "$ISO/raiz/nvidia"
	echo sysroot > "$ISO/raiz/nvidia/lazaro-nvidia-raiz-620.73.04.tar.zst"
	echo run > "$ISO/raiz/nvidia/NVIDIA-Linux-x86_64-470.256.02.run"
	dd if=/dev/zero of="$ISO/raiz/boot/arranque.img" bs=2048 count=4 2>/dev/null
	echo hola > "$ISO/raiz/apks/.boot_repository"
	xorriso -as mkisofs -quiet -V "alpine-lazaro 0.3 x86_64" -R -J -b boot/arranque.img -no-emul-boot \
		-o "$ISO/salida/lazaro.iso" "$ISO/raiz" 2>/dev/null
	(cd "$ISO/salida" && sha256sum lazaro.iso > lazaro.iso.sha256)
	cp "$ISO/salida/lazaro.iso" "$ISO/original.iso"

	es "sin llave y con LAZARO_FIRMA_USB=oficial, se niega" \
		'! env -u LAZARO_APK_KEY LAZARO_FIRMA_USB=oficial python3 "$FIRMAR" "$ISO/salida/lazaro.iso" 2>/dev/null'
	es "con una llave que no es la oficial, se niega" \
		'! LAZARO_APK_KEY="$(cat "$ISO/cache.rsa")" python3 "$FIRMAR" "$ISO/salida/lazaro.iso" 2>/dev/null'
	es "la ISO no cambió tras negarse" 'cmp -s "$ISO/salida/lazaro.iso" "$ISO/original.iso"'
	es "con la llave de prueba, firma" \
		'env -u LAZARO_APK_KEY -u LAZARO_FIRMA_USB python3 "$FIRMAR" "$ISO/salida/lazaro.iso" >/dev/null'
	xorriso -osirrox on -indev "$ISO/salida/lazaro.iso" -extract /apks/x86_64/APKINDEX.tar.gz "$ISO/nuevo.tar.gz" >/dev/null 2>&1 || :
	es "queda solo la firma nueva" \
		'[ "$(tar -tzf "$ISO/nuevo.tar.gz" | grep "^\.SIGN\." | tr "\n" " ")" = ".SIGN.RSA256.lazaro-usb-prueba.rsa.pub " ]'
	python3 - "$ISO" <<'PY' && ok "la firma vale y el índice es el mismo" || mal "la firma vale y el índice es el mismo"
import sys, zlib, subprocess, os
d = sys.argv[1]
datos = open(os.path.join(d, "nuevo.tar.gz"), "rb").read()
z = zlib.decompressobj(16 + zlib.MAX_WBITS); tar = z.decompress(datos)
resto = z.unused_data
firma = tar[512:512 + int(tar[124:136].strip(b"\0 ") or b"0", 8)]
assert resto == open(os.path.join(d, "sin"), "rb").read()
open(os.path.join(d, "firma"), "wb").write(firma); open(os.path.join(d, "resto"), "wb").write(resto)
subprocess.run(["openssl", "dgst", "-sha256", "-verify", os.path.join(d, "salida/llave-usb-prueba.rsa.pub"),
                "-signature", os.path.join(d, "firma"), os.path.join(d, "resto")], check=True, stdout=subprocess.DEVNULL)
PY
	es "el arranque sigue en la ISO" \
		'xorriso -indev "$ISO/salida/lazaro.iso" -report_el_torito plain 2>/dev/null | grep -q "/boot/arranque.img"'
	es "el nombre del volumen no cambió" \
		'xorriso -indev "$ISO/salida/lazaro.iso" -pvd_info 2>/dev/null | grep -q "^Volume Id *: alpine-lazaro 0.3 x86_64"'
	es "el resto de los archivos sigue igual" \
		'xorriso -osirrox on -indev "$ISO/salida/lazaro.iso" -extract /apks/.boot_repository "$ISO/br" >/dev/null 2>&1 && cmp -s "$ISO/br" "$ISO/raiz/apks/.boot_repository"'
	es "el .sha256 es el de la ISO nueva" '(cd "$ISO/salida" && sha256sum -c lazaro.iso.sha256 >/dev/null 2>&1)'
	sacar() { xorriso -osirrox on -indev "$ISO/salida/lazaro.iso" -extract "/nvidia/$1" "$ISO/$1" >/dev/null 2>&1; }
	es "nvidia/: escribe SHA256SUMS y su firma" 'sacar SHA256SUMS && sacar SHA256SUMS.sig'
	es "nvidia/SHA256SUMS: la suma de cada archivo" \
		'[ "$(cat "$ISO/SHA256SUMS")" = "$(cd "$ISO/raiz/nvidia" && sha256sum NVIDIA-Linux-x86_64-470.256.02.run lazaro-nvidia-raiz-620.73.04.tar.zst)" ]'
	es "nvidia/SHA256SUMS.sig: firmada con la misma llave" \
		'openssl dgst -sha256 -verify "$ISO/salida/llave-usb-prueba.rsa.pub" -signature "$ISO/SHA256SUMS.sig" "$ISO/SHA256SUMS" >/dev/null'
	# La comprobación de lazaro-nvidia --desde-usb (Python, sin openssl).
	mkdir -p "$ISO/llaves"
	cp "$ISO/salida/llave-usb-prueba.rsa.pub" "$ISO/llaves/"
	sed -n '/^firma_valida()/,/^}/p' "$DIR/live/usr/sbin/lazaro-nvidia" > "$ISO/firma.sh"
	es "lazaro-nvidia acepta esa firma" \
		'(. "$ISO/firma.sh"; LAZARO_APK_KEYS="$ISO/llaves" DESTINO="" firma_valida "$ISO/SHA256SUMS" "$ISO/SHA256SUMS.sig")'
	cp "$ISO/cache.rsa.pub" "$ISO/llaves/llave-usb-prueba.rsa.pub"
	es "lazaro-nvidia la rechaza con otra llave" \
		'! (. "$ISO/firma.sh"; LAZARO_APK_KEYS="$ISO/llaves" DESTINO="" firma_valida "$ISO/SHA256SUMS" "$ISO/SHA256SUMS.sig")'
	es "borró la llave privada de prueba" '[ ! -e "$ISO/salida/llave-usb-prueba.rsa" ]'

	# Si xorriso falla a mitad (p. ej. disco lleno), no queda la copia a
	# medias, se ve el motivo y la ISO sigue como estaba.
	mkdir -p "$ISO/bin"
	cat > "$ISO/bin/xorriso" <<'XO'
#!/bin/sh
anterior=""
for a in "$@"; do
	if [ "$anterior" = "-outdev" ]; then
		echo parcial > "$a"
		printf "xorriso: \\377 sin espacio en el disco (de mentira)\\n" >&2
		exit 5
	fi
	anterior="$a"
done
exec /usr/bin/xorriso "$@"
XO
	sed -i "s|/usr/bin/xorriso|$(command -v xorriso)|" "$ISO/bin/xorriso"
	chmod +x "$ISO/bin/xorriso"
	(umask 077; openssl genrsa -out "$ISO/salida/llave-usb-prueba.rsa" 2048 2>/dev/null)
	openssl rsa -in "$ISO/salida/llave-usb-prueba.rsa" -pubout -out "$ISO/salida/llave-usb-prueba.rsa.pub" 2>/dev/null
	cp "$ISO/salida/lazaro.iso" "$ISO/antes.iso"
	es "si xorriso falla, firmar falla" \
		'! env -u LAZARO_APK_KEY -u LAZARO_FIRMA_USB PATH="$ISO/bin:$PATH" python3 "$FIRMAR" "$ISO/salida/lazaro.iso" >/dev/null 2>"$ISO/error"'
	es "muestra el motivo que dio xorriso" 'grep -q "sin espacio en el disco" "$ISO/error"'
	es "no deja la copia a medias" '[ -z "$(ls "$ISO/salida" | grep firmando)" ]'
	es "la ISO sigue como estaba" 'cmp -s "$ISO/salida/lazaro.iso" "$ISO/antes.iso"'
fi

# --- apk de verdad (solo en Alpine) --------------------------------------
if ! command -v apk >/dev/null 2>&1; then
	echo "(sin apk: la parte de apk se prueba dentro de Alpine)"
else
	# Solo lo que falte (y solo como root: en un equipo propio no se instala nada).
	{ command -v openssl && command -v python3; } >/dev/null 2>&1 || [ "$(id -u)" -ne 0 ] || apk add -q openssl python3
	for h in openssl python3; do
		command -v "$h" >/dev/null 2>&1 || { echo "Falta $h para estas pruebas (como root se instala solo)." >&2; exit 1; }
	done
	ARCH="$(apk --print-arch)"
	mkdir -p "$TMP/repo/$ARCH" "$TMP/confia" "$TMP/otra"
	# Un paquete de Alpine (firmado por Alpine, llave que el equipo de
	# prueba no tendrá) dentro de un índice firmado por "lazaro" con
	# firmar-usb.py.
	apk fetch -q -o "$TMP/repo/$ARCH" alpine-baselayout-data
	(cd "$TMP/repo/$ARCH" && apk index -q -o "$TMP/sin.tar.gz" --rewrite-arch "$ARCH" ./*.apk)
	(umask 077; openssl genrsa -out "$TMP/lazaro.rsa" 2048 2>/dev/null)
	openssl rsa -in "$TMP/lazaro.rsa" -pubout -out "$TMP/confia/lazaro.rsa.pub" 2>/dev/null
	(umask 077; openssl genrsa -out "$TMP/otra.rsa" 2048 2>/dev/null)
	openssl rsa -in "$TMP/otra.rsa" -pubout -out "$TMP/otra/lazaro.rsa.pub" 2>/dev/null
	python3 - "$FIRMAR" "$TMP" "$ARCH" <<'PY'
import importlib.util, sys, os
spec = importlib.util.spec_from_file_location("f", sys.argv[1]); f = importlib.util.module_from_spec(spec); spec.loader.exec_module(f)
d, arch = sys.argv[2], sys.argv[3]
nuevo = f.firmar_indice(open(os.path.join(d, "sin.tar.gz"), "rb").read(), os.path.join(d, "lazaro.rsa"),
                        os.path.join(d, "confia/lazaro.rsa.pub"), "lazaro.rsa.pub", d)
open(os.path.join(d, "repo", arch, "APKINDEX.tar.gz"), "wb").write(nuevo)
PY
	instalar() { # LLAVES RAIZ
		apk add -q --root "$2" --initdb --no-network --no-scripts --no-cache \
			--keys-dir "$1" --repositories-file /dev/null --repository "$TMP/repo" \
			alpine-baselayout-data
	}
	es "confiando solo en la llave del índice, instala el paquete" \
		'instalar "$TMP/confia" "$TMP/r1" 2>"$TMP/r1.err"'
	[ ! -s "$TMP/r1.err" ] || cat "$TMP/r1.err" >&2
	es "el paquete quedó instalado" '[ -f "$TMP/r1/etc/fstab" ] || [ -f "$TMP/r1/etc/hostname" ]'
	es "con otra llave del mismo nombre, se rechaza" \
		'! instalar "$TMP/otra" "$TMP/r2" 2>/dev/null'
fi

echo "$n pruebas, $fallos fallos"
[ "$fallos" -eq 0 ]
