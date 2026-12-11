#!/bin/sh
# Arma el catálogo de Lázaro Impresoras (impresoras.tsv): los modelos de
# impresora que saben manejar los controladores de Alpine, con su semáforo
# (ver perfil/catalogo-impresoras.py). Lo usan build.sh (la ISO) y
# repo/herramientas.sh (el paquete lazaro-herramientas, que lleva el
# catálogo a los equipos ya instalados).
#
#   sh perfil/catalogo-impresoras.sh SALIDA     (como root, dentro de Alpine)
#
# Descarga los controladores sin instalarlos; Gutenprint se instala un
# momento (su lista de modelos la da su propio programa) y se quita.

set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
SALIDA="${1:?falta el archivo de salida}"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT

for p in hplip hplip-ppd epson-inkjet-printer-escpr brlaser splix; do
	mkdir -p "$t/$p"
	apk fetch -q --stdout "$p" | tar -xz -C "$t/$p" 2>/dev/null ||
		{ echo "ERROR: no se pudo descargar $p" >&2; exit 1; }
done
quitar=""
if ! ls /usr/lib/cups/driver/gutenprint* >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; then
	apk add -q --virtual .lazaro-catalogo gutenprint-cups python3
	quitar=si
fi
g="$(ls /usr/lib/cups/driver/gutenprint* | head -n1)"
"$g" list > "$t/gutenprint.txt"
python3 "$DIR/catalogo-impresoras.py" "$t" > "$SALIDA.nuevo"
mv "$SALIDA.nuevo" "$SALIDA"
[ -z "$quitar" ] || apk del -q .lazaro-catalogo
echo "  impresoras en el catálogo: $(grep -vc '^#' "$SALIDA")"
