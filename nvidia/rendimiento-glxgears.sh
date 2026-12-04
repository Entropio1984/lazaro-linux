#!/bin/sh
# rendimiento-glxgears.sh: mide glxgears con el controlador de NVIDIA del
# sysroot (Xorg propio en :7/vt7), para compararlo con el escritorio normal
# (nouveau o modo seguro), donde se mide con:
#   vblank_mode=0 timeout 30 glxgears
#
# Uso (como root, desde una consola de texto, con LightDM parado):
#   rc-service lightdm stop
#   sh rendimiento-glxgears.sh [segundos]     (30 por omisión)
#   rc-service lightdm start
# Resultado: /var/log/lazaro-nvidia-rendimiento.txt
set -u
RAIZ=/opt/lazaro-nvidia/raiz
D=7
SEG=${1:-30}
SALIDA=/var/log/lazaro-nvidia-rendimiento.txt

[ "$(id -u)" = 0 ] || { echo "Hay que ejecutarlo como root." >&2; exit 1; }
[ -x "$RAIZ/usr/bin/Xorg" ] || { echo "Falta el sysroot en $RAIZ." >&2; exit 1; }
[ -e /proc/driver/nvidia/version ] || modprobe nvidia-modeset \
	|| { echo "No carga el módulo de NVIDIA." >&2; exit 1; }

# Nodos de dispositivo (lo que haría nvidia-modprobe).
i=0
for _g in /proc/driver/nvidia/gpus/*; do
	[ -e "/dev/nvidia$i" ] || mknod -m 666 "/dev/nvidia$i" c 195 "$i"
	i=$((i + 1))
done
[ -e /dev/nvidiactl ] || mknod -m 666 /dev/nvidiactl c 195 255
[ -e /dev/nvidia-modeset ] || mknod -m 666 /dev/nvidia-modeset c 195 254

montado() { grep -q " $1 " /proc/mounts; }
for d in dev dev/pts proc sys run/udev; do
	mkdir -p "$RAIZ/$d"
	montado "$RAIZ/$d" || mount -o bind "/$d" "$RAIZ/$d"
done
mkdir -p /tmp/.X11-unix "$RAIZ/tmp/.X11-unix"
chmod 1777 /tmp/.X11-unix
montado "$RAIZ/tmp/.X11-unix" || mount -o bind /tmp/.X11-unix "$RAIZ/tmp/.X11-unix"

en_raiz() { chroot "$RAIZ" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root DISPLAY=":$D" "$@"; }

if [ ! -x "$RAIZ/usr/bin/glxgears" ]; then
	echo "Instalando glxgears en el sysroot (mesa-utils)..."
	en_raiz apt-get install -y -q mesa-utils > /dev/null 2>&1 \
		|| { apt_ok=no; echo "No se pudo instalar mesa-utils en el sysroot." >&2; }
fi

rm -f "/tmp/.X11-unix/X$D" "$RAIZ/tmp/.X$D-lock"
en_raiz /usr/bin/Xorg ":$D" "vt$D" -nolisten tcp -noreset \
	-logfile "/var/log/Xorg.$D.log" > /dev/null 2>&1 &
i=0
while [ ! -S "/tmp/.X11-unix/X$D" ] && [ $i -lt 30 ]; do sleep 1; i=$((i + 1)); done

{
	echo "== $(date '+%F %T') =="
	head -n 1 /proc/driver/nvidia/version
	if [ -S "/tmp/.X11-unix/X$D" ]; then
		en_raiz glxinfo -B 2>&1 | grep -E 'renderer string|core profile version'
		en_raiz xdpyinfo 2>/dev/null | grep dimensions
		echo "-- glxgears ventana normal, $SEG s, sin vsync --"
		en_raiz __GL_SYNC_TO_VBLANK=0 timeout "$SEG" glxgears 2>&1 | grep -i fps
		echo "-- glxgears pantalla completa, $SEG s, sin vsync --"
		en_raiz __GL_SYNC_TO_VBLANK=0 timeout "$SEG" glxgears -fullscreen 2>&1 | grep -i fps
	else
		echo "Xorg no arrancó; últimas líneas del registro:"
		grep -E '\(EE\)' "$RAIZ/var/log/Xorg.$D.log" | tail -n 15
	fi
} 2>&1 | tee -a "$SALIDA"

p=$(tr -dc 0-9 < "$RAIZ/tmp/.X$D-lock" 2>/dev/null)
[ -n "$p" ] && kill "$p" 2>/dev/null
sleep 3
for d in tmp/.X11-unix run/udev sys proc dev/pts dev; do
	! montado "$RAIZ/$d" || umount "$RAIZ/$d" || umount -l "$RAIZ/$d" || true
done
echo "Guardado en $SALIDA"
