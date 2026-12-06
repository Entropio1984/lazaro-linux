#!/bin/sh
# Titulo: Al cerrar sesión en Plasma vuelve la pantalla de inicio, en vez de quedar en negro
#
# Con Alpine 3.25, al cerrar la sesión de Plasma (Wayland) la pantalla de
# inicio de SDDM a veces no volvía: su Xorg nuevo esperaba para siempre
# pasar a su consola, porque la de la sesión que se cerró seguía en modo
# gráfico (visto en la prueba de Plasma de la ISO, diciembre de 2026).
# Copia de lazaro-instalar (paso_sddm_consola): SDDM corre sddm-consola
# (viene en lazaro-herramientas) al cerrar su Xorg, y este deja la
# consola lista antes de arrancar el siguiente.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"

# Sin SDDM no hace falta; si se instala después, se vuelve a mirar.
[ -e "$R/usr/bin/sddm" ] || exit 11
# El programa llega con lazaro-herramientas: sin él, en la próxima.
[ -x "$R/usr/share/lazaro/sddm-consola" ] || exit 1

# El archivo es solo de Lázaro: si no está igual, se escribe entero.
F="$R/etc/sddm.conf.d/40-lazaro-consola.conf"
CONTENIDO='# Lázaro: deja la consola lista para que la pantalla de inicio vuelva al cerrar sesión.
[X11]
DisplayStopCommand=/usr/share/lazaro/sddm-consola'
[ "$(cat "$F" 2>/dev/null)" = "$CONTENIDO" ] && exit 10

mkdir -p "$R/etc/sddm.conf.d" || exit 1
printf '%s\n' "$CONTENIDO" > "$F" || exit 1
exit 0
