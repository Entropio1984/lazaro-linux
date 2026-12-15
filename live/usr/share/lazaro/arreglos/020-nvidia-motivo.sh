#!/bin/sh
# Titulo: La ventana del controlador NVIDIA explica por qué volvió al controlador libre
#
# Cuando el controlador de NVIDIA no arranca, el servicio lazaro-nvidia
# vuelve solo a nouveau y anota el motivo en /var/log/lazaro-nvidia.log.
# Ahora llama a lazaro-nvidia --desactivar con LAZARO_NVIDIA_AUTO=1, para
# que esa desactivación no se anote encima del motivo que muestra la
# ventana "Controlador NVIDIA" (diciembre de 2026). El servicio lo copia
# lazaro-nvidia --activar a /etc/init.d una sola vez: en los equipos que
# ya tenían NVIDIA queda el viejo. Este arreglo pone el nuevo, que trae
# lazaro-herramientas. No se reinicia: el cambio vale en el próximo
# arranque, que es cuando el servicio actúa.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"
NUEVO="$R/usr/share/lazaro/nvidia/lazaro-nvidia.initd"
PUESTO="$R/etc/init.d/lazaro-nvidia"

# Sin el servicio no hay nada que cambiar; si se activa después,
# --activar ya pone el nuevo.
[ -e "$PUESTO" ] || exit 10
# El paquete todavía no trae el servicio nuevo: se vuelve a mirar.
[ -f "$NUEVO" ] || exit 11
grep -q 'LAZARO_NVIDIA_AUTO=1' "$NUEVO" || exit 11
cmp -s "$NUEVO" "$PUESTO" && exit 10

install -m755 "$NUEVO" "$PUESTO.nuevo" && mv -f "$PUESTO.nuevo" "$PUESTO" || exit 1
exit 0
