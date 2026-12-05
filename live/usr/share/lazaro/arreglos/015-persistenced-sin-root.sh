#!/bin/sh
# Titulo: El servicio de NVIDIA que mantiene lista la tarjeta ya no corre como administrador
#
# nvidia-persistenced ahora pasa al usuario nvidia-persistenced del
# sysroot (--user) en vez de seguir como root (diciembre de 2026). El
# servicio lo copia lazaro-nvidia --activar a /etc/init.d una sola vez:
# en los equipos que ya tenían NVIDIA activado queda el viejo. Este
# arreglo pone el nuevo, que trae lazaro-herramientas. El usuario del
# sysroot lo crea lazaro-nvidia --parches, que "Actualizar el sistema"
# corre antes de los arreglos; si todavía no está, el servicio nuevo
# sigue como root y lo avisa.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"
NUEVO="$R/usr/share/lazaro/nvidia/nvidia-persistenced.initd"
PUESTO="$R/etc/init.d/nvidia-persistenced"

# Sin NVIDIA activado no hay servicio que cambiar; si se activa después,
# --activar ya pone el nuevo.
[ -e "$PUESTO" ] || exit 10
# El paquete todavía no trae el servicio nuevo: se vuelve a mirar.
[ -f "$NUEVO" ] || exit 11
grep -q -- '--user nvidia-persistenced' "$NUEVO" || exit 11
cmp -s "$NUEVO" "$PUESTO" && exit 10

install -m755 "$NUEVO" "$PUESTO.nuevo" && mv -f "$PUESTO.nuevo" "$PUESTO" || exit 1
# Si está corriendo, se reinicia para que deje de ser root ya.
if [ -z "$R" ] && rc-service nvidia-persistenced status >/dev/null 2>&1; then
	rc-service nvidia-persistenced restart >/dev/null 2>&1 || true
fi
exit 0
