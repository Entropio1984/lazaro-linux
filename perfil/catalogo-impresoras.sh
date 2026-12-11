#!/bin/sh
# Arma el catálogo de Lázaro Impresoras (impresoras.tsv): los modelos de
# impresora que saben manejar los controladores de Alpine, con su semáforo
# (ver perfil/catalogo-impresoras.py). Lo usan build.sh (la ISO) y
# repo/herramientas.sh (el paquete lazaro-herramientas, que lleva el
# catálogo a los equipos ya instalados).
#
#   sh perfil/catalogo-impresoras.sh SALIDA     (como root, dentro de Alpine)
#
# Descarga los controladores sin instalarlos (solo se leen sus archivos).

set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
SALIDA="${1:?falta el archivo de salida}"
t="$(mktemp -d)"
quitar=""
# Al salir (también si algo falla): sin restos en el sistema que compila.
trap 'rm -rf "$t"; [ -z "$quitar" ] || apk del -q .lazaro-catalogo' EXIT

for p in hplip hplip-ppd epson-inkjet-printer-escpr brlaser splix gutenprint-cups; do
	mkdir -p "$t/$p"
	apk fetch -q --stdout "$p" | tar -xz -C "$t/$p" 2>/dev/null ||
		{ echo "ERROR: no se pudo descargar $p" >&2; exit 1; }
done
# Gutenprint: Alpine trae sus PPD ya hechos (se leen del paquete); si
# además trae su programa de CUPS, su lista se suma.
if ! command -v python3 >/dev/null 2>&1; then
	apk add -q --virtual .lazaro-catalogo python3
	quitar=si
fi
: > "$t/gutenprint.txt"
for g in /usr/lib/cups/driver/gutenprint*; do
	[ -x "$g" ] && "$g" list > "$t/gutenprint.txt" 2>/dev/null || true
done
python3 "$DIR/catalogo-impresoras.py" "$t" > "$SALIDA.nuevo"
mv "$SALIDA.nuevo" "$SALIDA"
echo "  impresoras en el catálogo: $(grep -vc '^#' "$SALIDA")"
