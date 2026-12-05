#!/bin/sh
# Titulo: El servicio de permisos (polkit) ya no aparece como fallido al encender con GNOME y otras pantallas de inicio
#
# Con Alpine 3.25, la pantalla de inicio de GNOME (gdm) despierta a polkit
# por D-Bus antes de que OpenRC llegue a su servicio. El polkit de OpenRC
# encuentra el nombre ocupado ("Lost the name org.freedesktop.PolicyKit1")
# y queda "failed" (visto en la prueba de GNOME de la ISO con 3.25,
# diciembre de 2026). Es el mismo choque que arregla 004 con
# NetworkManager. Copia de lazaro-instalar: polkit va también antes que
# las pantallas de inicio (gdm, sddm, lightdm, greetd). En un equipo sin
# alguna de ellas, OpenRC ignora el nombre.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"

# Sin el servicio de polkit no hay nada que ordenar; si se instala
# después, se vuelve a mirar.
[ -e "$R/etc/init.d/polkit" ] || exit 11

F="$R/etc/conf.d/polkit"
# Vale la última línea rc_before, como en OpenRC. Si alguien ya puso su
# propio orden (o 004 puso el suyo), se suma.
actual="$(sed -n 's/^rc_before="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$F" 2>/dev/null | tail -n 1)"
falta=""
for n in gdm sddm lightdm greetd; do
	case " $actual " in *" $n "*) ;; *) falta="$falta $n" ;; esac
done
[ -n "$falta" ] || exit 10

mkdir -p "$R/etc/conf.d" || exit 1
printf '%s\nrc_before="%s"\n' \
	'# Lázaro: polkit arranca antes que las pantallas de inicio, que si no lo despiertan por D-Bus y su servicio queda "failed".' \
	"$(echo $actual $falta)" >> "$F" || exit 1
exit 0
