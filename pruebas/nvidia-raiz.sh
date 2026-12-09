#!/bin/sh
# Prueba live/usr/share/lazaro/nvidia/nvidia-raiz sin tarjeta: con un
# /proc falso, qué /dev/nvidia* crea (lo que haría nvidia-modprobe).
#
#   pruebas/nvidia-raiz.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/share/lazaro/nvidia/nvidia-raiz"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# mknod falso: anota "NOMBRE MAYOR MENOR" y crea un archivo vacío.
cat > "$TMP/mknod" <<'EOT'
#!/bin/sh
# mknod -m 666 RUTA c MAYOR MENOR
echo "${3##*/} $5 $6" >> "$LAZARO_ANOTADOS"
: > "$3"
EOT
chmod +x "$TMP/mknod"

fallos=0
n=0

# caso NOMBRE "ESPERADO" GPUS UVM
#   GPUS: cuántas tarjetas hay en /proc/driver/nvidia/gpus (o "sin" si el
#   módulo no está cargado); UVM: mayor de nvidia-uvm, o vacío.
caso() {
	nombre="$1" esperado="$2" gpus="$3" uvm="$4"
	p="$TMP/$n/proc" d="$TMP/$n/dev"
	mkdir -p "$p" "$d"
	printf 'Character devices:\n  1 mem\n195 nvidia\n' > "$p/devices"
	[ -z "$uvm" ] || echo "$uvm nvidia-uvm" >> "$p/devices"
	if [ "$gpus" != sin ]; then
		i=0
		while [ $i -lt "$gpus" ]; do mkdir -p "$p/driver/nvidia/gpus/0000:0$i:00.0"; i=$((i + 1)); done
	fi
	: > "$TMP/$n/anotados"
	LAZARO_PROC="$p" LAZARO_DEV="$d" LAZARO_MKNOD="$TMP/mknod" LAZARO_ANOTADOS="$TMP/$n/anotados" \
		sh "$PROG" dispositivos
	# Una segunda vez no crea nada más.
	LAZARO_PROC="$p" LAZARO_DEV="$d" LAZARO_MKNOD="$TMP/mknod" LAZARO_ANOTADOS="$TMP/$n/anotados" \
		sh "$PROG" dispositivos
	obtenido="$(tr '\n' ';' < "$TMP/$n/anotados")"
	n=$((n + 1))
	if [ "$obtenido" = "$esperado" ]; then
		echo "ok   $n $nombre"
	else
		echo "FALLO $n $nombre: se esperaba '$esperado' y salió '$obtenido'" >&2
		fallos=$((fallos + 1))
	fi
}

caso "sin el módulo cargado" "" sin ""
caso "una tarjeta, sin nvidia-uvm" "nvidia0 195 0;nvidiactl 195 255;nvidia-modeset 195 254;" 1 ""
caso "una tarjeta con nvidia-uvm" "nvidia0 195 0;nvidiactl 195 255;nvidia-modeset 195 254;nvidia-uvm 509 0;nvidia-uvm-tools 509 1;" 1 509
caso "dos tarjetas" "nvidia0 195 0;nvidia1 195 1;nvidiactl 195 255;nvidia-modeset 195 254;" 2 ""

# udev y el servicio a la vez: otro crea el nodo entre la revisión y
# mknod (este mknod lo crea y falla como "File exists"). No es un error.
cat > "$TMP/mknod-carrera" <<'EOT'
#!/bin/sh
: > "$3"
echo "mknod: $3: File exists" >&2
exit 1
EOT
chmod +x "$TMP/mknod-carrera"
p="$TMP/carrera/proc" d="$TMP/carrera/dev"
mkdir -p "$p/driver/nvidia/gpus/0000:01:00.0" "$d"
printf 'Character devices:\n195 nvidia\n' > "$p/devices"
n=$((n + 1))
if LAZARO_PROC="$p" LAZARO_DEV="$d" LAZARO_MKNOD="$TMP/mknod-carrera" sh "$PROG" dispositivos 2>/dev/null \
	&& [ -e "$d/nvidiactl" ]; then
	echo "ok   $n nodo creado por otro a la vez: sigue"
else
	echo "FALLO $n nodo creado por otro a la vez: falló" >&2; fallos=$((fallos + 1))
fi
# Si mknod falla de verdad (el nodo no queda), sí es un error.
printf '#!/bin/sh\nexit 1\n' > "$TMP/mknod-roto"; chmod +x "$TMP/mknod-roto"
rm -f "$d"/*
n=$((n + 1))
if LAZARO_PROC="$p" LAZARO_DEV="$d" LAZARO_MKNOD="$TMP/mknod-roto" sh "$PROG" dispositivos 2>/dev/null; then
	echo "FALLO $n mknod roto: no falla" >&2; fallos=$((fallos + 1))
else
	echo "ok   $n mknod roto: falla"
fi

# listo: borra la cuenta de intentos y corre el script de pantalla-inicio.
: > "$TMP/intentos"
printf '#!/bin/sh\n: > "%s/aplicado"\n' "$TMP" > "$TMP/aplicar"; chmod +x "$TMP/aplicar"
n=$((n + 1))
if LAZARO_NVIDIA_ESTADO="$TMP/intentos" LAZARO_PANTALLA_APLICAR="$TMP/aplicar" sh "$PROG" listo \
	&& [ ! -e "$TMP/intentos" ] && [ -e "$TMP/aplicado" ]; then
	echo "ok   $n listo: borra los intentos y aplica la resolución"
else
	echo "FALLO $n listo" >&2; fallos=$((fallos + 1))
fi
: > "$TMP/intentos"
n=$((n + 1))
if LAZARO_NVIDIA_ESTADO="$TMP/intentos" LAZARO_PANTALLA_APLICAR="$TMP/no-existe" sh "$PROG" listo && [ ! -e "$TMP/intentos" ]; then
	echo "ok   $n listo sin pantalla-inicio"
else
	echo "FALLO $n listo sin pantalla-inicio" >&2; fallos=$((fallos + 1))
fi

# nvidia-listo (SDDM): lo mismo, con el DisplayCommand de
# 50-pantalla-inicio.conf de SDDM.
mkdir -p "$TMP/sddm.conf.d" "$TMP/bin"
printf '#!/bin/sh\n: > "%s/aplicado-sddm"\n' "$TMP" > "$TMP/aplicar-sddm"; chmod +x "$TMP/aplicar-sddm"
printf '[X11]\nDisplayCommand=%s\n' "$TMP/aplicar-sddm" > "$TMP/sddm.conf.d/50-pantalla-inicio.conf"
ln -sf "$PROG" "$TMP/bin/nvidia-listo"
: > "$TMP/intentos"
n=$((n + 1))
if LAZARO_NVIDIA_ESTADO="$TMP/intentos" LAZARO_SDDM_CONF="$TMP/sddm.conf.d" LAZARO_SDDM_PRINCIPAL="$TMP/sddm.conf" sh "$TMP/bin/nvidia-listo" \
	&& [ ! -e "$TMP/intentos" ] && [ -e "$TMP/aplicado-sddm" ]; then
	echo "ok   $n nvidia-listo (SDDM): borra los intentos y corre el de pantalla-inicio"
else
	echo "FALLO $n nvidia-listo (SDDM)" >&2; fallos=$((fallos + 1))
fi
# Un DisplayCommand propio en /etc/sddm.conf (que va después de
# sddm.conf.d) también se corre; el de 60-lazaro-nvidia.conf no cuenta.
printf '#!/bin/sh\n: > "%s/aplicado-propio"\n' "$TMP" > "$TMP/aplicar-propio"; chmod +x "$TMP/aplicar-propio"
printf '[X11]\nServerPath=/x\nDisplayCommand=/usr/libexec/lazaro/nvidia-listo\n' > "$TMP/sddm.conf.d/60-lazaro-nvidia.conf"
printf '[Autologin]\nUser=a\n[X11]\nDisplayCommand = %s\n[Wayland]\nDisplayCommand=/no\n' "$TMP/aplicar-propio" > "$TMP/sddm.conf"
rm -f "$TMP/aplicado-sddm"; : > "$TMP/intentos"
n=$((n + 1))
if LAZARO_NVIDIA_ESTADO="$TMP/intentos" LAZARO_SDDM_CONF="$TMP/sddm.conf.d" LAZARO_SDDM_PRINCIPAL="$TMP/sddm.conf" \
	sh "$TMP/bin/nvidia-listo" && [ -e "$TMP/aplicado-propio" ] && [ ! -e "$TMP/aplicado-sddm" ]; then
	echo "ok   $n nvidia-listo (SDDM): corre el DisplayCommand de /etc/sddm.conf"
else
	echo "FALLO $n nvidia-listo (SDDM) con DisplayCommand propio" >&2; fallos=$((fallos + 1))
fi
# Sin otro DisplayCommand que el nuestro: el Xsetup de SDDM (aquí no
# existe, así que solo borra los intentos y no se llama a sí mismo).
rm -f "$TMP/sddm.conf" "$TMP/sddm.conf.d/50-pantalla-inicio.conf"; : > "$TMP/intentos"
n=$((n + 1))
if LAZARO_NVIDIA_ESTADO="$TMP/intentos" LAZARO_SDDM_CONF="$TMP/sddm.conf.d" LAZARO_SDDM_PRINCIPAL="$TMP/sddm.conf" \
	timeout 10 sh "$TMP/bin/nvidia-listo" && [ ! -e "$TMP/intentos" ]; then
	echo "ok   $n nvidia-listo (SDDM): sin otro DisplayCommand, no se llama a sí mismo"
else
	echo "FALLO $n nvidia-listo (SDDM) sin otro DisplayCommand" >&2; fallos=$((fallos + 1))
fi
# nvidia-xorg: es "nvidia-raiz xorg"; sin sysroot falla con ese mensaje.
ln -sf "$PROG" "$TMP/bin/nvidia-xorg"
n=$((n + 1))
if LAZARO_NVIDIA_RAIZ="$TMP/no-hay-raiz" sh "$TMP/bin/nvidia-xorg" -auth x 2>&1 | grep -q 'no está el sysroot'; then
	echo "ok   $n nvidia-xorg (SDDM): va a nvidia-raiz xorg"
else
	echo "FALLO $n nvidia-xorg (SDDM)" >&2; fallos=$((fallos + 1))
fi
# LightDM 1.33 (Alpine 3.25) con la configuración vieja
# ("xserver-command=nvidia-raiz xorg") llama con "xorg" al final: igual
# tiene que ir a Xorg, no salir con 2 (GT 740, 9 de diciembre de 2026).
n=$((n + 1))
if LAZARO_NVIDIA_RAIZ="$TMP/no-hay-raiz" sh "$PROG" :0 -seat seat0 -auth /var/run/lightdm/root/:0 \
	-nolisten tcp vt7 -novtswitch xorg 2>&1 | grep -q 'no está el sysroot'; then
	echo "ok   $n LightDM 1.33: \"xorg\" al final también va a Xorg"
else
	echo "FALLO $n LightDM 1.33: \"xorg\" al final no va a Xorg" >&2; fallos=$((fallos + 1))
fi
# La configuración de LightDM usa nvidia-xorg, sin argumentos propios.
n=$((n + 1))
if grep -qx 'xserver-command=/usr/libexec/lazaro/nvidia-xorg' "$DIR/live/usr/share/lazaro/nvidia/60-lazaro-nvidia.conf"; then
	echo "ok   $n LightDM: xserver-command es nvidia-xorg"
else
	echo "FALLO $n LightDM: xserver-command no es nvidia-xorg" >&2; fallos=$((fallos + 1))
fi

# El uso sin argumentos devuelve 2.
n=$((n + 1))
if sh "$PROG" >/dev/null 2>&1; then echo "FALLO $n sin argumentos no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n sin argumentos: uso"; fi

echo
if [ "$fallos" -eq 0 ]; then echo "Todo bien ($n casos)."; else echo "$fallos de $n casos fallaron." >&2; exit 1; fi
