#!/bin/sh
# Revisa, dentro de Alpine y con su apk, que el repositorio del USB de
# una ISO ya firmada (repo/firmar-usb.py) se acepte confiando solo en la
# llave que lo firmó, como en un equipo ya instalado (que no tiene la
# llave de la caché): la oficial (repo/lazaro.rsa.pub) o, fuera de main y
# las versiones, la de prueba que dejó build.sh junto a la ISO. Con
# LAZARO_FIRMA_USB=oficial (main y versiones) solo vale la oficial.
#
#   pruebas/usb-iso.sh salida/lazaro-linux-*.iso   (como root, en Alpine)

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -gt 0 ] || { echo "uso: $0 ISO..." >&2; exit 2; }
# Solo lo que falte (y solo como root).
{ command -v xorriso && command -v python3; } >/dev/null 2>&1 || [ "$(id -u)" -ne 0 ] || apk add -q xorriso python3
for h in xorriso python3; do
	command -v "$h" >/dev/null 2>&1 || { echo "Falta $h para estas pruebas (como root se instala solo)." >&2; exit 1; }
done

TODO="$(mktemp -d)"
trap 'rm -rf "$TODO"' EXIT
n=0
for iso in "$@"; do
	n=$((n + 1))
	TMP="$TODO/$n"
	arq=""
	for a in x86_64 x86; do
		mkdir -p "$TMP/repo/$a"
		if xorriso -osirrox on -indev "$iso" -extract "/apks/$a/APKINDEX.tar.gz" \
			"$TMP/repo/$a/APKINDEX.tar.gz" >/dev/null 2>&1; then
			arq=$a
			break
		fi
	done
	[ -n "$arq" ] || { echo "ERROR: $iso no tiene apks/<arquitectura>/APKINDEX.tar.gz" >&2; exit 1; }
	firmas="$(tar -tzf "$TMP/repo/$arq/APKINDEX.tar.gz" | grep '^\.SIGN\.' | tr '\n' ' ')" || firmas=""
	mkdir -p "$TMP/llaves"
	case "$firmas" in
	".SIGN.RSA256.lazaro.rsa.pub ") cp "$DIR/repo/lazaro.rsa.pub" "$TMP/llaves/" ;;
	".SIGN.RSA256.lazaro-usb-prueba.rsa.pub ")
		if [ "${LAZARO_FIRMA_USB:-}" = oficial ]; then
			echo "ERROR: $iso: el USB está firmado con la llave de prueba y esta ISO tiene que llevar la oficial" >&2
			exit 1
		fi
		cp "$(dirname "$iso")/llave-usb-prueba.rsa.pub" "$TMP/llaves/lazaro-usb-prueba.rsa.pub" ;;
	*) echo "ERROR: $iso: el USB no está firmado con la llave de Lázaro (firmas: ${firmas:-ninguna})" >&2; exit 1 ;;
	esac
	llave="${firmas#.SIGN.RSA256.}"
	# Un sistema vacío que confía solo en esa llave (como uno instalado,
	# sin la de la caché) y que ve solo el repositorio del USB.
	mkdir -p "$TMP/raiz"
	apkr() {
		apk --root "$TMP/raiz" --arch "$arq" --no-network --no-cache --keys-dir "$TMP/llaves" \
			--repositories-file /dev/null --repository "$TMP/repo" "$@"
	}
	if ! { apkr add --initdb && apkr add --simulate calamares; } >"$TMP/apk.txt" 2>&1; then
		cat "$TMP/apk.txt" >&2
		echo "ERROR: $iso: apk no acepta el USB confiando solo en $llave" >&2
		exit 1
	fi
	echo "ok: $(basename "$iso"): apk acepta el USB ($arq) con $llave"

	# La Completa de 64 bits: nvidia/SHA256SUMS firmada con la misma
	# llave, comprobada como lo hace lazaro-nvidia --desde-usb.
	if xorriso -indev "$iso" -find /nvidia -type f 2>/dev/null | grep -q "^'/nvidia/lazaro-nvidia-raiz-"; then
		mkdir -p "$TMP/nvidia"
		for f in SHA256SUMS SHA256SUMS.sig; do
			xorriso -osirrox on -indev "$iso" -extract "/nvidia/$f" "$TMP/nvidia/$f" >/dev/null 2>&1 \
				|| { echo "ERROR: $iso: falta nvidia/$f (repo/firmar-usb.py)" >&2; exit 1; }
		done
		grep -q "  lazaro-nvidia-raiz-.*\.tar\.zst$" "$TMP/nvidia/SHA256SUMS" \
			|| { echo "ERROR: $iso: nvidia/SHA256SUMS no tiene el sysroot" >&2; exit 1; }
		sed -n '/^firma_valida()/,/^}/p' "$DIR/live/usr/sbin/lazaro-nvidia" > "$TMP/firma.sh"
		# shellcheck disable=SC1091
		. "$TMP/firma.sh"
		LAZARO_APK_KEYS="$TMP/llaves" DESTINO="" firma_valida "$TMP/nvidia/SHA256SUMS" "$TMP/nvidia/SHA256SUMS.sig" \
			|| { echo "ERROR: $iso: la firma de nvidia/SHA256SUMS no vale con $llave" >&2; exit 1; }
		echo "ok: $(basename "$iso"): nvidia/SHA256SUMS firmada con $llave"
	fi
done
