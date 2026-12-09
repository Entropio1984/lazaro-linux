#!/bin/sh
# Titulo: Con NVIDIA y LightDM (XFCE, MATE) el escritorio vuelve a arrancar con Alpine 3.25
#
# LightDM 1.33 (Alpine 3.25) pone sus argumentos de Xorg antes de los de
# xserver-command. Con "xserver-command=nvidia-raiz xorg" la palabra
# "xorg" quedaba al final, nvidia-raiz salía con error, LightDM se
# cerraba y el equipo volvía al modo gráfico seguro (GT 740 con XFCE,
# 9 de diciembre de 2026). Copia de la instalación: LightDM llama a
# nvidia-xorg, el mismo programa con otro nombre y sin argumentos
# propios (como SDDM). El nvidia-raiz nuevo ya acepta la forma vieja;
# esto deja la configuración como la de un equipo recién instalado.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"
F="$R/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf"
VIEJO='xserver-command=/usr/libexec/lazaro/nvidia-raiz xorg'

# Sin NVIDIA activado con LightDM, o ya cambiado: nada que hacer. Si se
# activa después, lazaro-nvidia --activar ya pone la forma nueva.
grep -qx "$VIEJO" "$F" 2>/dev/null || exit 10

ln -sf nvidia-raiz "$R/usr/libexec/lazaro/nvidia-xorg" || exit 1
sed -i "s|^$VIEJO\$|xserver-command=/usr/libexec/lazaro/nvidia-xorg|" "$F" || exit 1
exit 0
