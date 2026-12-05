#!/bin/sh
# Titulo: El servicio de permisos (polkit) ya no queda fallido cuando otro programa lo despierta al encender
#
# OpenRC lanza polkitd y sigue sin esperar a que tome su nombre en D-Bus.
# Si mientras tanto ModemManager o GDM piden polkit, D-Bus lanza otro
# polkitd por su cuenta, que se queda con el nombre; el de OpenRC dice
# "Lost the name org.freedesktop.PolicyKit1", se reinicia en bucle y
# queda "failed" aunque haya arrancado primero (visto en la prueba de
# GNOME con Alpine 3.25, diciembre de 2026). Por eso el orden de 004 y
# 014 no alcanza. Copia de lazaro-instalar: el polkit de OpenRC arranca
# con --replace y le quita el nombre al otro, que se cierra solo.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"

# Sin el servicio de polkit no hay nada que cambiar; si se instala
# después, se vuelve a mirar.
[ -e "$R/etc/init.d/polkit" ] || exit 11

F="$R/etc/conf.d/polkit"
# Vale la última línea POLKIT_OPTS, como en OpenRC: si ya trae
# --replace, no hace falta.
case "$(grep '^[[:space:]]*POLKIT_OPTS=' "$F" 2>/dev/null | tail -n 1)" in
*--replace* | *" -r"*) exit 10 ;;
esac

# conf.d se lee como shell: la línea nueva suma --replace a las opciones
# que haya (con las comillas que sean) o, sin ninguna, a las de Alpine.
mkdir -p "$R/etc/conf.d" || exit 1
printf '%s\n%s\n' \
	'# Lázaro: si D-Bus lanzó otro polkit antes que OpenRC, este le quita el nombre; si no, su servicio queda "failed".' \
	'POLKIT_OPTS="${POLKIT_OPTS:---no-debug} --replace"' >> "$F" || exit 1

# Si polkit ya quedó fallido en este arranque, se enciende de nuevo (con
# --replace le quita el nombre al otro). Si está andando no se toca: el
# cambio vale desde el próximo arranque.
if [ -z "$R" ] && ls /etc/runlevels/*/polkit >/dev/null 2>&1 \
	&& ! rc-service polkit status >/dev/null 2>&1; then
	rc-service polkit start >/dev/null 2>&1 || true
fi
exit 0
