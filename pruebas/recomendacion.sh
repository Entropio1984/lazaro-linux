#!/bin/sh
# Prueba las recomendaciones de live/usr/sbin/lazaro-recomendar sin
# hardware: arma un /sys, un /proc/meminfo y un /proc/mounts falsos para
# cada caso y revisa lo que queda en las configuraciones de Calamares.
#
#   pruebas/recomendacion.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-recomendar"
CONF="$DIR/live/etc/calamares/modules"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fallos=0
fallo() {
	echo "FALLO $nombre: $*"
	fallos=$((fallos + 1))
}

# caso NOMBRE MEMORIA_MB CONTROLADOR DECISION_NVIDIA DISCO_GB
#   CONTROLADOR: el de la pantalla (i915, qxl...)
#   DECISION_NVIDIA: lo que dejó lazaro-graficas (sin-nvidia, activa, seguro)
#   DISCO_GB: disco interno; además hay un USB montado de 16 GB.
#   GENERACION (opcional): la de la NVIDIA (moderna, kepler, pascal...)
#   EDICION (opcional): ligera (por omisión) o completa
caso() {
	nombre="$1"; mb="$2"; drv="$3"; nv="$4"; gb="$5"; gen="${6:-}"; edicion="${7:-ligera}"; cmdline="${8:-}"
	d="$TMP/$nombre"
	mkdir -p "$d/sys/class/drm" "$d/sys/bus/pci/drivers/$drv" "$d/sys/devices/pci0/0000:00:02.0" \
		"$d/sys/block/sda" "$d/sys/block/sdb" "$d/sys/block/loop0" "$d/calamares"
	ln -s "$d/sys/bus/pci/drivers/$drv" "$d/sys/devices/pci0/0000:00:02.0/driver"
	mkdir -p "$d/sys/class/drm/card0"
	ln -s "$d/sys/devices/pci0/0000:00:02.0" "$d/sys/class/drm/card0/device"
	echo $((gb * 1000000000 / 512)) > "$d/sys/block/sda/size"
	echo 0 > "$d/sys/block/sda/removable"
	echo $((16 * 1000000000 / 512)) > "$d/sys/block/sdb/size"
	echo 1 > "$d/sys/block/sdb/removable"
	echo 2000000 > "$d/sys/block/loop0/size"
	printf 'MemTotal:       %d kB\nMemFree:  1000 kB\n' $((mb * 1024)) > "$d/meminfo"
	echo "/dev/sdb1 /media/sdb vfat ro 0 0" > "$d/mounts"
	printf 'DECISION=%s\nMOTIVO=generacion\nGENERACION=%s\nGENERACIONES="%s"\nOPTIMUS=no\n' \
		"$nv" "${gen:-ninguna}" "$gen" > "$d/graficas"
	echo "LAZARO_EDICION=$edicion" > "$d/version.env"
	echo "$cmdline" > "$d/cmdline"
	cp "$CONF/packagechooser-escritorio.conf" "$CONF/netinstall.conf" "$d/calamares/"
	# Dos veces: la segunda no debe acumular cambios.
	for _vez in 1 2; do
		LAZARO_SYS="$d/sys" LAZARO_MEMINFO="$d/meminfo" LAZARO_MOUNTS="$d/mounts" \
			LAZARO_GRAFICAS="$d/graficas" LAZARO_CALAMARES="$d/calamares" \
			LAZARO_RECOMENDACION="$d/run/recomendacion" LAZARO_VERSION_ENV="$d/version.env" \
			LAZARO_NVIDIA_PROG="$DIR/live/usr/sbin/lazaro-nvidia" LAZARO_ARCH=x86_64 \
			LAZARO_CPUINFO=/dev/null LAZARO_CMDLINE="$d/cmdline" sh "$PROG" > "$d/salida"
	done
	ESC="$d/calamares/packagechooser-escritorio.conf"
	NET="$d/calamares/netinstall.conf"
}

# espera ESCRITORIO 3D(si/no) FLATPAK(true/false)
espera() {
	grep -qx "default: $1" "$ESC" || fallo "por defecto $(grep '^default:' "$ESC"), se esperaba $1"
	n=$(grep -c '(recomendado para tu equipo)"$' "$ESC")
	[ "$n" = 1 ] || fallo "$n opciones dicen 'recomendado para tu equipo'"
	awk -v id="$1" '/^    - id:/ { e = ($3 == id) } e && /name\[es\]:.*recomendado para tu equipo/ { f = 1 } END { exit !f }' "$ESC" \
		|| fallo "la opción $1 no dice 'recomendado para tu equipo'"
	# Opciones que llevan el aviso de "No recomendado", en orden.
	avisados=$(awk '/^    - id:/ { id = $3 } /description\[es\]:.*No recomendado para este equipo/ { printf "%s ", id }' "$ESC")
	if [ "$2" = no ] && [ "${ocultos_esperados:-no}" = no ]; then
		[ "$avisados" = "xfce-wayland gnome plasma sway " ] \
			|| fallo "sin 3D se esperaba el aviso en xfce-wayland gnome plasma sway y está en: $avisados"
	fi
	sel=$(awk '/- name: "Flatpak/ { f = 1; next } f && /selected:/ { print $2; exit }' "$NET")
	[ "$sel" = "$3" ] || fallo "Flatpak marcado=$sel, se esperaba $3"
	n=$(grep -c 'Recomendado para tu equipo' "$ESC")
	[ "$n" = 1 ] || fallo "la frase de recomendación aparece $n veces"
	grep -q 'disco=' "$d/salida" || fallo "no hay resumen: $(cat "$d/salida")"
	echo "$( [ "$fallos" = "${antes:-0}" ] && echo 'OK   ' || echo '     ') $nombre: $(cat "$d/salida")"
	antes=$fallos
}

antes=0
caso portatil-viejo-1gb 1000 i915 sin-nvidia 120
espera lxqt si true
[ "$avisados" = "xfce-wayland gnome plasma sway " ] \
	|| fallo "con 1 GB se esperaba el aviso en xfce-wayland gnome plasma sway y está en: $avisados"

caso portatil-2gb 1750 i915 sin-nvidia 160
espera xfce si true
[ "$avisados" = "xfce-wayland gnome plasma sway " ] \
	|| fallo "con 2 GB se esperaba el aviso en xfce-wayland gnome plasma sway y está en: $avisados"

caso k53sv-4gb 3800 i915 activa 500
espera xfce si true
grep -q 'equipo: 4 GB de RAM' "$ESC" || fallo "la memoria no aparece en el texto"

caso maquina-virtual 4000 qxl sin-nvidia 20
espera xfce no false
grep -q 'Tu disco es pequeño (20 GB)' "$NET" || fallo "falta el aviso de disco pequeño"

# NVIDIA en modo seguro (una Fermi o una Kepler que nouveau cuelga): los
# escritorios Wayland ni se ofrecen.
ocultos() { # SI/NO
	for e in xfce-wayland gnome plasma sway; do
		if grep -q "^    - id: $e$" "$ESC"; then
			[ "$1" = no ] || fallo "$e se ofrece y tenía que quedar oculto"
		else
			[ "$1" = si ] || fallo "$e quedó oculto"
		fi
	done
	for e in xfce mate lxqt ninguno; do
		grep -q "^    - id: $e$" "$ESC" || fallo "falta la opción $e"
	done
}

ocultos_esperados=si
caso fermi-sola 8000 nouveau seguro 250 fermi
espera xfce no true
ocultos si
grep -q 'no se ofrecen GNOME, Plasma, Sway ni XFCE Wayland' "$ESC" || fallo "no explica por qué faltan los escritorios Wayland"
if grep -q 'controlador oficial' "$ESC"; then fallo "una Fermi no tiene controlador oficial"; fi

caso gt740-modo-seguro 3800 simpledrm seguro 500 kepler completa
espera xfce no true
ocultos si
grep -q 'Con XFCE, MATE o LXQt se instala el controlador oficial' "$ESC" || fallo "no dice que con XFCE, MATE o LXQt tendría el oficial"

# Una RTX con la live en modo gráfico seguro: el instalador deja nouveau
# (solo la 470 se instala desde el modo seguro), así que no se promete.
caso rtx3060-modo-seguro 32000 simpledrm seguro 1000 moderna completa "quiet nomodeset"
espera xfce si true
ocultos si
if grep -q 'controlador oficial' "$ESC"; then fallo "desde el modo seguro una RTX no recibe el oficial"; fi
caso rtx3060-nvidia-seguro 32000 nouveau seguro 1000 moderna completa "lazaro.nvidia=seguro"
ocultos si
if grep -q 'controlador oficial' "$ESC"; then fallo "con lazaro.nvidia=seguro una RTX no recibe el oficial"; fi
caso gt740-nomodeset 3800 simpledrm seguro 500 kepler completa "nomodeset"
grep -q 'Con XFCE, MATE o LXQt se instala el controlador oficial' "$ESC" || fallo "la 470 sí se instala desde el modo seguro"
ocultos_esperados=no

caso gt740-nouveau-completa 8000 nouveau activa 500 kepler completa
espera xfce si true
ocultos no
avisados=$(awk '/^    - id:/ { id = $3 } /description\[es\]:.*Kepler, el controlador libre va lento. Con XFCE, MATE o LXQt/ { printf "%s ", id }' "$ESC")
[ "$avisados" = "xfce-wayland gnome plasma sway " ] || fallo "el aviso de Kepler está en: $avisados"

caso gtx1060-ligera 16000 nouveau activa 500 pascal
espera xfce si true
ocultos no
avisados=$(awk '/^    - id:/ { id = $3 } /description\[es\]:.*No recomendado para este equipo. Con tu NVIDIA \(Maxwell, Pascal o Volta\)/ { printf "%s ", id }' "$ESC")
[ "$avisados" = "xfce-wayland gnome plasma sway " ] || fallo "el aviso de Pascal está en: $avisados"

caso rtx3060-completa 32000 nouveau activa 1000 moderna completa
espera xfce si true
ocultos no
avisados=$(awk '/^    - id:/ { id = $3 } /description\[es\]:.*controlador libre \(nouveau\). Con XFCE, MATE o LXQt se instala el controlador oficial/ { printf "%s ", id }' "$ESC")
[ "$avisados" = "xfce-wayland gnome plasma sway " ] || fallo "la nota de la RTX está en: $avisados"
if grep -q 'No recomendado para este equipo' "$ESC"; then fallo "con una RTX y 32 GB no se desaconseja nada"; fi

caso rtx3060-ligera 32000 nouveau activa 1000 moderna
espera xfce si true
if grep -q 'controlador oficial' "$ESC"; then fallo "la Ligera no trae el controlador oficial"; fi

caso ryzen-rtx 32000 nouveau activa 1000
espera xfce si true
grep -q 'también puede con cualquiera' "$ESC" || fallo "con 32 GB y 3D debería decir que puede con cualquiera"
if grep -q 'No recomendado para este equipo' "$ESC"; then fallo "con 32 GB y 3D no se desaconseja nada"; fi

caso disco-32gb 2048 amdgpu sin-nvidia 32
espera xfce si false

if [ "$fallos" -gt 0 ]; then
	echo "$fallos fallo(s)."
	exit 1
fi
echo "Todas las recomendaciones salieron como se esperaba."
