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

# Los seis existen en 64 y en 32 bits (x86): si falta uno, el catálogo
# quedaría a medias, así que es un error.
for p in hplip hplip-ppd epson-inkjet-printer-escpr brlaser splix gutenprint-cups; do
	mkdir -p "$t/$p" "$t/apk-$p"
	# Primero se descarga y después se abre: un error de descarga no queda
	# escondido detrás de tar.
	apk fetch -q -o "$t/apk-$p" "$p" ||
		{ echo "ERROR: no se pudo descargar $p" >&2; exit 1; }
	set -- "$t/apk-$p"/*.apk
	[ -f "$1" ] && tar -xzf "$1" -C "$t/$p" 2>/dev/null ||
		{ echo "ERROR: no se pudo abrir el paquete $p" >&2; exit 1; }
done
if ! command -v python3 >/dev/null 2>&1; then
	apk add -q --virtual .lazaro-catalogo python3
	quitar=si
fi
# Gutenprint: sus modelos salen de los PPD ya hechos que trae el paquete
# (su programa "gutenprint.5.3 list" no da nada en Alpine).
: > "$t/gutenprint.txt"
python3 "$DIR/catalogo-impresoras.py" "$t" > "$SALIDA.nuevo"
mv "$SALIDA.nuevo" "$SALIDA"
echo "  impresoras en el catálogo: $(grep -vc '^#' "$SALIDA")"
