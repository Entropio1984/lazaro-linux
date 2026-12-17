#!/bin/sh
# Prueba la tabla de live/usr/sbin/lazaro-nvidia: qué controlador le toca
# a cada generación de NVIDIA (docs/nvidia/ARQUITECTURA.md, sección 3).
#
#   pruebas/nvidia.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-nvidia"

fallos=0
n=0

# Una CPU sin IBT, para que la tabla no dependa del equipo que corre la
# prueba (la 470 no vale con IBT activo).
CPU_SIN_IBT="$(mktemp)"
CPU_CON_IBT="$(mktemp)"
TMP="" EU=""
# Desde ya: lo temporal se borra aunque la prueba se corte antes.
trap 'rm -rf "$CPU_SIN_IBT" "$CPU_CON_IBT" ${TMP:+"$TMP"} ${EU:+"$EU"}' EXIT
echo "flags		: fpu vme sse sse2 ssse3" > "$CPU_SIN_IBT"
echo "flags		: fpu vme sse sse2 ssse3 ibt user_shstk" > "$CPU_CON_IBT"
export LAZARO_CPUINFO="$CPU_SIN_IBT"
export LAZARO_CMDLINE=/dev/null

# caso NOMBRE "ESPERADO" GENERACION [OPTIMUS]
#   ESPERADO: CONTROLADOR/MODULO/RAMA/PAQUETE
caso() {
	nombre="$1" esperado="$2"; shift 2
	salida="$(LAZARO_ARCH=x86_64 sh "$PROG" --rama "$@")"
	CONTROLADOR="" MODULO="" RAMA="" PAQUETE=""
	eval "$salida"
	obtenido="$CONTROLADOR/$MODULO/$RAMA/$PAQUETE"
	n=$((n + 1))
	if [ "$obtenido" = "$esperado" ]; then
		echo "ok   $n $nombre"
	else
		echo "FALLO $n $nombre: se esperaba '$esperado' y salió '$obtenido'" >&2
		fallos=$((fallos + 1))
	fi
}

caso "RTX 3060 (Ampere)"          "propietario/abierto/actual/nvidia-open-src" moderna
caso "Turing/Ada/Blackwell igual" "propietario/abierto/actual/nvidia-open-src" moderna no
caso "GTX 1060 (Pascal)"          "propietario/cerrado/580/"               pascal
caso "GTX 970 (Maxwell)"          "propietario/cerrado/580/"               maxwell
caso "Titan V (Volta)"            "propietario/cerrado/580/"               volta
caso "GT 740 (Kepler)"            "propietario/cerrado/470/nvidia-470-src" kepler
caso "GT 540M (Fermi)"            "nouveau///"                             fermi
caso "GeForce 8 (Tesla)"          "nouveau///"                             tesla
caso "anteriores a las GeForce 8" "nouveau///"                             anterior
caso "no identificada"            "nouveau///"                             desconocida
caso "portátil Optimus moderno"   "nouveau///"                             moderna si
caso "sin NVIDIA"                 "ninguno///"                             ninguna
caso "dos modernas"               "propietario/abierto/actual/nvidia-open-src" moderna,moderna
caso "Maxwell y Pascal (580)"     "propietario/cerrado/580/"               maxwell,pascal
caso "Blackwell y Pascal"         "nouveau///"                             moderna,pascal
caso "RTX 3060 y GT 430 (Fermi)"  "nouveau///"                             "moderna fermi"

# Fuera de x86_64 (ISO de 32 bits) no hay controlador de NVIDIA.
eval "$(LAZARO_ARCH=x86 sh "$PROG" --rama moderna)"
n=$((n + 1))
if [ "$CONTROLADOR/$MOTIVO" = nouveau/solo-x86_64 ]; then echo "ok   $n 32 bits: nouveau"; else echo "FALLO $n 32 bits: $CONTROLADOR/$MOTIVO" >&2; fallos=$((fallos + 1)); fi

# Solo la combinación probada en hardware lleva ESTADO=probada.
eval "$(LAZARO_ARCH=x86_64 sh "$PROG" --rama moderna)"
n=$((n + 1))
if [ "$ESTADO" = probada ] && [ -n "$VERSION" ]; then echo "ok   $n moderna: probada y con versión"; else echo "FALLO $n moderna: ESTADO=$ESTADO VERSION=$VERSION" >&2; fallos=$((fallos + 1)); fi
eval "$(LAZARO_ARCH=x86_64 sh "$PROG" --rama kepler)"
n=$((n + 1))
if [ "$ESTADO" = probada ] && [ -n "$VERSION" ]; then echo "ok   $n kepler: probada y con versión"; else echo "FALLO $n kepler: ESTADO=$ESTADO VERSION=$VERSION" >&2; fallos=$((fallos + 1)); fi
eval "$(LAZARO_CPUINFO="$CPU_CON_IBT" LAZARO_ARCH=x86_64 sh "$PROG" --rama kepler)"
n=$((n + 1))
if [ "$CONTROLADOR/$MOTIVO" = nouveau/470-cpu-con-ibt ]; then echo "ok   $n kepler con IBT: nouveau"; else echo "FALLO $n kepler con IBT: $CONTROLADOR/$MOTIVO" >&2; fallos=$((fallos + 1)); fi
eval "$(LAZARO_CPUINFO="$CPU_CON_IBT" LAZARO_ARCH=x86_64 sh "$PROG" --rama moderna)"
n=$((n + 1))
if [ "$CONTROLADOR" = propietario ]; then echo "ok   $n moderna con IBT: propietario (el abierto sí lo soporta)"; else echo "FALLO $n moderna con IBT: $CONTROLADOR" >&2; fallos=$((fallos + 1)); fi

# La versión del paquete nvidia-open es la misma que la tabla.
eval "$(LAZARO_ARCH=x86_64 sh "$PROG" --rama moderna)"
pkgver=$(sed -n 's/^pkgver=//p' "$DIR/paquetes/nvidia-open/APKBUILD")
n=$((n + 1))
if [ "$pkgver" = "$VERSION" ]; then echo "ok   $n APKBUILD y tabla con la misma versión ($pkgver)"; else echo "FALLO $n APKBUILD $pkgver y tabla $VERSION" >&2; fallos=$((fallos + 1)); fi
eval "$(LAZARO_ARCH=x86_64 sh "$PROG" --rama kepler)"
pkgver=$(sed -n 's/^pkgver=//p' "$DIR/paquetes/nvidia-470/APKBUILD")
n=$((n + 1))
if [ "$pkgver" = "$VERSION" ]; then echo "ok   $n APKBUILD de la 470 y tabla con la misma versión ($pkgver)"; else echo "FALLO $n APKBUILD 470 $pkgver y tabla $VERSION" >&2; fallos=$((fallos + 1)); fi
# Las sumas de los .run que --espacio-usuario acepta son las de los APKBUILD.
for pq in nvidia-open nvidia-470; do
	v=$(sed -n 's/^pkgver=//p' "$DIR/paquetes/$pq/APKBUILD")
	en_apkbuild=$(awk -v f="NVIDIA-Linux-x86_64-$v.run" '$2 == f { print $1 }' "$DIR/paquetes/$pq/APKBUILD")
	en_tabla=$(sed -n "s/^[[:space:]]*$v) echo \([0-9a-f]*\) ;;/\1/p" "$PROG")
	n=$((n + 1))
	if [ -n "$en_tabla" ] && [ "$en_tabla" = "$en_apkbuild" ]; then echo "ok   $n suma del .run $v igual en lazaro-nvidia y $pq"; else echo "FALLO $n suma del .run $v distinta en lazaro-nvidia y $pq" >&2; fallos=$((fallos + 1)); fi
done
# ibt=off en la línea del kernel deja usar la 470 aunque la CPU tenga IBT.
CMD_IBT_OFF="$(mktemp)"
echo "BOOT_IMAGE=/boot/vmlinuz-lts root=/dev/sda2 ibt=off quiet" > "$CMD_IBT_OFF"
eval "$(LAZARO_CMDLINE="$CMD_IBT_OFF" LAZARO_CPUINFO="$CPU_CON_IBT" LAZARO_ARCH=x86_64 sh "$PROG" --rama kepler)"
rm -f "$CMD_IBT_OFF"
n=$((n + 1))
if [ "$CONTROLADOR/$PAQUETE" = propietario/nvidia-470-src ]; then echo "ok   $n kepler con IBT e ibt=off: 470"; else echo "FALLO $n kepler con IBT e ibt=off: $CONTROLADOR/$PAQUETE" >&2; fallos=$((fallos + 1)); fi

# --espacio-usuario en un sysroot falso: antes de montar nada ni ejecutar
# el .run, rechaza una versión sin suma conocida y un .run con otra suma
# (lo que prueba que la búsqueda de la suma da un valor y se compara).
EU="$(mktemp -d)"
mkdir -p "$EU/sistema/opt/lazaro-nvidia/raiz/usr/bin" "$EU/sistema/opt/lazaro-nvidia/raiz/root"
: > "$EU/sistema/opt/lazaro-nvidia/raiz/usr/bin/Xorg"; chmod +x "$EU/sistema/opt/lazaro-nvidia/raiz/usr/bin/Xorg"
echo "no es el de NVIDIA" > "$EU/falso.run"
n=$((n + 1))
if LAZARO_DESTINO="$EU/sistema" sh "$PROG" --espacio-usuario 1.2.3 "$EU/falso.run" > "$EU/salida" 2>&1; then
	echo "FALLO $n espacio-usuario con versión sin suma no falla" >&2; fallos=$((fallos + 1))
elif grep -q 'no hay suma SHA-512 conocida' "$EU/salida"; then echo "ok   $n espacio-usuario con versión sin suma: falla por la suma"
else echo "FALLO $n espacio-usuario con versión sin suma: $(cat "$EU/salida")" >&2; fallos=$((fallos + 1)); fi
for v in 470.256.02 620.73.04; do
	n=$((n + 1))
	if LAZARO_DESTINO="$EU/sistema" sh "$PROG" --espacio-usuario "$v" "$EU/falso.run" > "$EU/salida" 2>&1; then
		echo "FALLO $n espacio-usuario $v con un .run falso no falla" >&2; fallos=$((fallos + 1))
	elif grep -q 'no es la esperada' "$EU/salida" && [ ! -e "$EU/sistema/opt/lazaro-nvidia/raiz/root/nvidia-$v.run" ]; then
		echo "ok   $n espacio-usuario $v con un .run falso: lo rechaza por la suma y lo borra"
	else echo "FALLO $n espacio-usuario $v con un .run falso: $(cat "$EU/salida")" >&2; fallos=$((fallos + 1)); fi
done
rm -rf "$EU"

# --activar y --desactivar en una raíz falsa (LAZARO_DESTINO): qué archivos
# deja y que desactivar vuelva a nouveau sin borrar el sysroot.
TMP="$(mktemp -d)"
dest="$TMP/sistema"
mkdir -p "$TMP/raiz/usr/bin" "$TMP/raiz/etc" "$TMP/raiz/usr/lib/x86_64-linux-gnu"
: > "$TMP/raiz/usr/bin/Xorg"; chmod +x "$TMP/raiz/usr/bin/Xorg"
: > "$TMP/raiz/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.$VERSION"
ln -s "libnvidia-ml.so.$VERSION" "$TMP/raiz/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1"
echo "VERSION=$VERSION" > "$TMP/raiz/etc/lazaro-nvidia"
comprobar() { # NOMBRE CONDICION...
	nombre="$1"; shift
	n=$((n + 1))
	if "$@"; then echo "ok   $n $nombre"; else echo "FALLO $n $nombre" >&2; fallos=$((fallos + 1)); fi
}
if command -v zstd >/dev/null 2>&1; then
	tar -C "$TMP/raiz" -cf - . | zstd -q -o "$TMP/raiz.tar.zst"
	LAZARO_DESTINO="$dest" sh "$PROG" --activar "$TMP/raiz.tar.zst" >/dev/null
	comprobar "activar: descomprime el sysroot" [ -x "$dest/opt/lazaro-nvidia/raiz/usr/bin/Xorg" ]
else
	echo "(sin zstd: se prueba --activar con el sysroot ya puesto)"
	mkdir -p "$dest/opt/lazaro-nvidia"
	cp -a "$TMP/raiz" "$dest/opt/lazaro-nvidia/raiz"
	LAZARO_DESTINO="$dest" sh "$PROG" --activar >/dev/null
fi
comprobar "activar: servicio en el arranque" [ -L "$dest/etc/runlevels/default/lazaro-nvidia" ]
comprobar "activar: nvidia-raiz instalado" [ -x "$dest/usr/libexec/lazaro/nvidia-raiz" ]
comprobar "activar: LightDM usa el Xorg del sysroot" grep -q 'xserver-command=/usr/libexec/lazaro/nvidia-xorg' "$dest/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf"
comprobar "activar: SDDM usa el Xorg del sysroot" grep -qx 'ServerPath=/usr/libexec/lazaro/nvidia-xorg' "$dest/etc/sddm.conf.d/60-lazaro-nvidia.conf"
comprobar "activar: SDDM avisa con nvidia-listo" grep -qx 'DisplayCommand=/usr/libexec/lazaro/nvidia-listo' "$dest/etc/sddm.conf.d/60-lazaro-nvidia.conf"
comprobar "activar: nvidia-xorg y nvidia-listo apuntan a nvidia-raiz" sh -c '[ "$(readlink "$1/usr/libexec/lazaro/nvidia-xorg")" = nvidia-raiz ] && [ "$(readlink "$1/usr/libexec/lazaro/nvidia-listo")" = nvidia-raiz ]' _ "$dest"
comprobar "activar: nouveau en la lista negra" grep -qx 'blacklist nouveau' "$dest/etc/modprobe.d/lazaro-nvidia.conf"
comprobar "activar: regla de udev" [ -f "$dest/etc/udev/rules.d/60-lazaro-nvidia.rules" ]
# btop: libnvidia-ml del sysroot con los dos nombres que busca.
ML=/opt/lazaro-nvidia/raiz/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1
comprobar "activar: btop encuentra libnvidia-ml.so.1 y libnvidia-ml.so" sh -c '[ "$(readlink "$1/usr/local/lib/libnvidia-ml.so.1")" = "$2" ] && [ "$(readlink "$1/usr/local/lib/libnvidia-ml.so")" = "$2" ]' _ "$dest" "$ML"
comprobar "activar: el enlace de libnvidia-ml lleva a la biblioteca" [ -e "$dest/$ML" ]
# Uno de la persona en /usr/local/lib (no apunta al sysroot) se queda.
ln -sfn /otra/libnvidia-ml.so.1 "$dest/usr/local/lib/libnvidia-ml.so"
LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null
comprobar "desactivar: quita el enlace de libnvidia-ml al sysroot" [ ! -L "$dest/usr/local/lib/libnvidia-ml.so.1" ]
comprobar "desactivar: deja un libnvidia-ml que no es del sysroot" [ "$(readlink "$dest/usr/local/lib/libnvidia-ml.so")" = /otra/libnvidia-ml.so.1 ]
# Activar tampoco lo cambia.
LAZARO_DESTINO="$dest" sh "$PROG" --activar >/dev/null 2>&1
comprobar "activar: no cambia un libnvidia-ml que no es del sysroot" [ "$(readlink "$dest/usr/local/lib/libnvidia-ml.so")" = /otra/libnvidia-ml.so.1 ]
comprobar "activar: pone el otro nombre igual" [ "$(readlink "$dest/usr/local/lib/libnvidia-ml.so.1")" = "$ML" ]
LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null
comprobar "desactivar: sigue sin tocar el de la persona" [ "$(readlink "$dest/usr/local/lib/libnvidia-ml.so")" = /otra/libnvidia-ml.so.1 ]
rm -f "$dest/usr/local/lib/libnvidia-ml.so"
sin_rastro() {
	[ ! -e "$dest/etc/runlevels/default/lazaro-nvidia" ] &&
		[ ! -e "$dest/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf" ] &&
		[ ! -e "$dest/etc/sddm.conf.d/60-lazaro-nvidia.conf" ] &&
		[ ! -e "$dest/etc/modprobe.d/lazaro-nvidia.conf" ]
}
comprobar "desactivar: sin servicio ni LightDM ni lista negra" sin_rastro
comprobar "desactivar: el sysroot sigue" [ -x "$dest/opt/lazaro-nvidia/raiz/usr/bin/Xorg" ]
# El nombre anterior del archivo de LightDM (50-) no queda: perdería
# contra 50-pantalla-inicio.conf.
mkdir -p "$dest/etc/lightdm/lightdm.conf.d"
: > "$dest/etc/lightdm/lightdm.conf.d/50-lazaro-nvidia.conf"
LAZARO_DESTINO="$dest" sh "$PROG" --activar >/dev/null
comprobar "activar: quita 50-lazaro-nvidia.conf" [ ! -e "$dest/etc/lightdm/lightdm.conf.d/50-lazaro-nvidia.conf" ]
comprobar "activar: 60-lazaro-nvidia.conf avisa con nvidia-raiz listo" grep -qx 'display-setup-script=/usr/libexec/lazaro/nvidia-raiz listo' "$dest/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf"
LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null
# Con carpetas todavía montadas dentro del sysroot, no lo borra para
# poner el nuevo (rm -rf borraría /dev o /run del sistema).
if command -v zstd >/dev/null 2>&1; then
	mkdir -p "$TMP/proc"
	echo "/dev/sda1 $dest/opt/lazaro-nvidia/raiz/run ext4 rw 0 0" > "$TMP/proc/mounts"
	: > "$dest/opt/lazaro-nvidia/raiz/testigo"
	n=$((n + 1))
	if LAZARO_PROC="$TMP/proc" LAZARO_DESTINO="$dest" sh "$PROG" --activar "$TMP/raiz.tar.zst" >/dev/null 2>&1; then
		echo "FALLO $n activar con montajes dentro del sysroot no falla" >&2; fallos=$((fallos + 1))
	else
		echo "ok   $n activar con montajes dentro del sysroot: falla"
	fi
	comprobar "activar con montajes: el sysroot anterior sigue" [ -e "$dest/opt/lazaro-nvidia/raiz/testigo" ]
	comprobar "activar con montajes: no deja la copia nueva" [ ! -e "$dest/opt/lazaro-nvidia/raiz.nuevo" ]
fi
# Sin lazaro-graficas (sistema instalado) --rama sin generación falla en
# vez de decir que no hay NVIDIA.
n=$((n + 1))
if LAZARO_GRAFICAS_PROG= PATH=/usr/bin:/bin sh "$PROG" --rama >/dev/null 2>&1; then echo "FALLO $n --rama sin lazaro-graficas no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n --rama sin lazaro-graficas: falla"; fi
n=$((n + 1))
if LAZARO_DESTINO="$TMP/vacio" sh "$PROG" --activar >/dev/null 2>&1; then echo "FALLO $n activar sin sysroot no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n activar sin sysroot: falla"; fi

# --parches en un sysroot falso, con chroot falso (anota lo que se corre)
# y todo ya montado (no se monta nada de verdad).
PA="$TMP/parches"
RN="$PA/sistema/opt/lazaro-nvidia/raiz"
mkdir -p "$RN/usr/bin" "$RN/etc/apt/sources.list.d" "$PA/proc"
: > "$RN/usr/bin/apt-get"; chmod +x "$RN/usr/bin/apt-get"
printf 'VERSION=%s\nDEBIAN=trixie\n' "$VERSION" > "$RN/etc/lazaro-nvidia"
echo "deb http://deb.debian.org/debian trixie main" > "$RN/etc/apt/sources.list"
echo "Types: deb" > "$RN/etc/apt/sources.list.d/debian.sources"
echo "root:x:0:0:root:/root:/bin/sh" > "$RN/etc/passwd"
for d in dev dev/pts proc; do echo "x $RN/$d x rw 0 0"; done > "$PA/proc/mounts"
echo "nameserver 192.0.2.1" > "$PA/resolv.conf"
cat > "$PA/chroot" <<'EOT'
#!/bin/sh
shift
while [ "$1" = /usr/bin/env ] || [ "$1" = env ] || [ "$1" = -i ] || case "$1" in *=*) true ;; *) false ;; esac; do shift; done
echo "$*" >> "$LLAMADAS"
case "$1 $*" in
	*" update"*) [ ! -e "$SIN_RED" ] ;;
	useradd*) [ -e "$SIN_USERADD" ] || echo "nvidia-persistenced:x:101:101::/nonexistent:/usr/sbin/nologin" >> "$PASSWD" ;;
esac
EOT
chmod +x "$PA/chroot"
parches() {
	: > "$PA/llamadas"
	LLAMADAS="$PA/llamadas" SIN_RED="$PA/sin-red" SIN_USERADD="$PA/sin-useradd" PASSWD="$RN/etc/passwd" LAZARO_CHROOT="$PA/chroot" LAZARO_PROC="$PA/proc" \
		LAZARO_RESOLV="$PA/resolv.conf" LAZARO_DESTINO="$PA/sistema" sh "$PROG" --parches > "$PA/salida" 2>&1
}
r=0; parches || r=$?
comprobar "parches: termina bien" [ "$r" = 0 ]
comprobar "parches: stable, -updates y -security de Debian" sh -c '[ "$(cat "$1")" = "deb http://deb.debian.org/debian trixie main
deb http://deb.debian.org/debian trixie-updates main
deb http://deb.debian.org/debian-security trixie-security main" ]' _ "$RN/etc/apt/sources.list"
comprobar "parches: sin las fuentes viejas duplicadas" [ ! -e "$RN/etc/apt/sources.list.d/debian.sources" ]
comprobar "parches: el resolv.conf del sistema" grep -q 192.0.2.1 "$RN/etc/resolv.conf"
comprobar "parches: update y después upgrade, nunca full-upgrade" sh -c 'grep -n "" "$1" | grep -q "^1:apt-get .* update$" && grep -q "^apt-get .*--with-new-pkgs.*upgrade$" "$1" && ! grep -q "full-upgrade\|dist-upgrade" "$1"' _ "$PA/llamadas"
comprobar "parches: agrega el usuario de nvidia-persistenced" grep -q "^useradd .*nvidia-persistenced$" "$PA/llamadas"
parches || true
comprobar "parches: el usuario ya está, no lo agrega otra vez" sh -c '! grep -q useradd "$1"' _ "$PA/llamadas"
: > "$PA/sin-red"
n=$((n + 1))
if parches; then echo "FALLO $n parches sin internet no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n parches sin internet: falla"; fi
comprobar "parches sin internet: no intenta el upgrade" sh -c '! grep -q " upgrade$" "$1"' _ "$PA/llamadas"
rm -f "$PA/sin-red"
# Si no se puede crear el usuario, no dice que todo salió bien (el
# demonio seguiría como root).
echo "root:x:0:0:root:/root:/bin/sh" > "$RN/etc/passwd"
: > "$PA/sin-useradd"
n=$((n + 1))
if parches; then echo "FALLO $n parches sin poder crear el usuario no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n parches sin poder crear el usuario: falla"; fi
rm -f "$PA/sin-useradd"
echo "DEBIAN=testing;rm" > "$RN/etc/lazaro-nvidia"
n=$((n + 1))
if parches; then echo "FALLO $n parches con una versión de Debian rara no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n parches con una versión de Debian rara: falla"; fi
echo "DEBIAN=testing" > "$RN/etc/lazaro-nvidia"
n=$((n + 1))
if parches; then echo "FALLO $n parches con Debian testing no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n parches con Debian testing: falla (solo estable)"; fi
n=$((n + 1))
if LAZARO_DESTINO="$TMP/vacio" sh "$PROG" --parches >/dev/null 2>&1; then echo "ok   $n parches sin sysroot: nada que hacer"; else echo "FALLO $n parches sin sysroot falla" >&2; fallos=$((fallos + 1)); fi

# --- --estado, --motivo, --desde-usb, --reparar y --quitar-todo ------------
# Con un /sys de mentira (LAZARO_SYS) y programas de mentira en el PATH:
# lspci, modinfo, apk, akms, mkinitfs, depmod, uname y zstd.
F="$TMP/falsos"
mkdir -p "$F/bin"
cp "$DIR/live/usr/sbin/lazaro-graficas" "$F/bin/lazaro-graficas"
cat > "$F/bin/lspci" <<'EOT'
#!/bin/sh
# lspci -mm -s RANURA
r="$3"
[ -f "$FALSOS/lspci-$r" ] && cat "$FALSOS/lspci-$r"
exit 0
EOT
cat > "$F/bin/modinfo" <<'EOT'
#!/bin/sh
cat "$FALSOS/modver" 2>/dev/null
exit 0
EOT
cat > "$F/bin/apk" <<'EOT'
#!/bin/sh
echo "$*" >> "$FALSOS/apk.log"
# apk-falla-paq: paquetes que este repositorio no tiene (falla si se piden).
if [ -f "$FALSOS/apk-falla-paq" ]; then
	for a in "$@"; do ! grep -qxF -- "$a" "$FALSOS/apk-falla-paq" || exit 1; done
fi
exit "$(cat "$FALSOS/apk-rc" 2>/dev/null || echo 0)"
EOT
cat > "$F/bin/akms" <<'EOT'
#!/bin/sh
echo "$*" >> "$FALSOS/akms.log"
[ ! -e "$FALSOS/akms-falla" ] || exit 1
case "$1" in install) cat "$FALSOS/akms-version" > "$FALSOS/modver" 2>/dev/null ;; esac
exit 0
EOT
cat > "$F/bin/mkinitfs" <<'EOT'
#!/bin/sh
echo "$*" >> "$FALSOS/mkinitfs.log"
EOT
cat > "$F/bin/depmod" <<'EOT'
#!/bin/sh
echo "$*" >> "$FALSOS/depmod.log"
EOT
cat > "$F/bin/uname" <<'EOT'
#!/bin/sh
case "${1:-}" in -r) echo 6.18.66-0-lts ;; -m) echo x86_64 ;; *) echo Linux ;; esac
EOT
cat > "$F/bin/zstd" <<'EOT'
#!/bin/sh
# zstd -dc ARCHIVO: los de las pruebas son tar sin comprimir.
cat "$2"
EOT
chmod +x "$F/bin/"*
export FALSOS="$F"
PATH_PRUEBA="$F/bin:$PATH"

# Un /sys con tarjetas: tarjeta RANURA VENDOR DEVICE CLASE [CONTROLADOR] [PRINCIPAL]
nuevo_sys() { rm -rf "$TMP/sys"; mkdir -p "$TMP/sys/bus/pci/devices" "$TMP/sys/class/dmi/id" "$TMP/sys/module" "$TMP/sys/bus/pci/drivers"; }
tarjeta() {
	d="$TMP/sys/bus/pci/devices/$1"
	mkdir -p "$d"
	echo "$2" > "$d/vendor"; echo "$3" > "$d/device"; echo "$4" > "$d/class"
	echo "${6:-0}" > "$d/boot_vga"
	if [ -n "${5:-}" ]; then mkdir -p "$TMP/sys/bus/pci/drivers/$5"; ln -sfn "../../../bus/pci/drivers/$5" "$d/driver"; fi
}
estado() { # CLAVE [VARIABLES...]: el valor de CLAVE en --estado
	clave="$1"; shift
	env PATH="$PATH_PRUEBA" LAZARO_SYS="$TMP/sys" LAZARO_PROC="$TMP/procx" LAZARO_DESTINO="$dest" \
		LAZARO_EFI="$TMP/efi" LAZARO_NVIDIA_MEDIOS="$TMP/medios" LAZARO_CMDLINE=/dev/null \
		XDG_SESSION_TYPE= XDG_CURRENT_DESKTOP= DESKTOP_SESSION= "$@" sh "$PROG" --estado | sed -n "s/^$clave=//p"
}
# El sysroot de la versión actual (el de arriba puede ser de otra).
VA=$(sed -n 's/^VERSION_ACTUAL=//p' "$PROG")
mkdir -p "$TMP/raiz-va"
cp -a "$TMP/raiz/." "$TMP/raiz-va/"
echo "VERSION=$VA" > "$TMP/raiz-va/etc/lazaro-nvidia"
mkdir -p "$TMP/procx" "$TMP/efi" "$TMP/medios"
: > "$TMP/procx/mounts"
rm -rf "$dest"; mkdir -p "$dest/opt" "$dest/etc"

nuevo_sys
tarjeta 0000:00:02.0 0x8086 0x3e92 0x030000 i915 1
comprobar "estado sin NVIDIA: generación ninguna" [ "$(estado GENERACION LAZARO_ARCH=x86_64)" = ninguna ]
comprobar "estado sin NVIDIA: controlador ninguno" [ "$(estado CONTROLADOR_ACTIVO LAZARO_ARCH=x86_64)" = ninguno ]
comprobar "estado sin NVIDIA: rama ninguno" [ "$(estado RAMA_RECOMENDADA LAZARO_ARCH=x86_64)" = ninguno ]

nuevo_sys
tarjeta 0000:01:00.0 0x10de 0x2504 0x030000 nouveau 1
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GA106 [GeForce RTX 3060 Lite Hash Rate]" -ra1 "" ""' > "$F/lspci-0000:01:00.0"
comprobar "estado RTX 3060: modelo" [ "$(estado MODELO LAZARO_ARCH=x86_64)" = "GeForce RTX 3060 Lite Hash Rate" ]
comprobar "estado RTX 3060: PCI" [ "$(estado PCI_ID LAZARO_ARCH=x86_64)" = 10de:2504 ]
comprobar "estado RTX 3060: generación moderna" [ "$(estado GENERACION LAZARO_ARCH=x86_64)" = moderna ]
comprobar "estado RTX 3060: con nouveau" [ "$(estado CONTROLADOR_ACTIVO LAZARO_ARCH=x86_64)" = nouveau ]
comprobar "estado RTX 3060: le toca el oficial (actual, probada)" [ "$(estado RAMA_RECOMENDADA LAZARO_ARCH=x86_64)/$(estado ESTADO_RAMA LAZARO_ARCH=x86_64)" = propietario/actual/probada ]
comprobar "estado RTX 3060: sin reinicio pendiente" [ -z "$(estado REINICIO_PENDIENTE LAZARO_ARCH=x86_64)" ]
comprobar "estado 32 bits: solo x86_64" [ "$(estado MOTIVO_RAMA LAZARO_ARCH=x86)" = solo-x86_64 ]
mkdir -p "$dest/etc/modprobe.d"; echo "blacklist nouveau" > "$dest/etc/modprobe.d/lazaro-nvidia.conf"
comprobar "estado: activado y todavía con nouveau, falta reiniciar" [ "$(estado REINICIO_PENDIENTE LAZARO_ARCH=x86_64)" = activar ]
rm -f "$dest/etc/modprobe.d/lazaro-nvidia.conf"
tarjeta 0000:01:00.0 0x10de 0x2504 0x030000 nvidia 1
comprobar "estado: NVIDIA cargado" [ "$(estado CONTROLADOR_ACTIVO LAZARO_ARCH=x86_64)" = nvidia ]
comprobar "estado: desactivado y todavía con NVIDIA, falta reiniciar" [ "$(estado REINICIO_PENDIENTE LAZARO_ARCH=x86_64)" = desactivar ]
rm -f "$TMP/sys/bus/pci/devices/0000:01:00.0/driver"
comprobar "estado: NVIDIA sin controlador es el modo seguro" [ "$(estado CONTROLADOR_ACTIVO LAZARO_ARCH=x86_64)" = seguro ]

nuevo_sys
tarjeta 0000:01:00.0 0x10de 0x0fc8 0x030000 "" 1
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GK107 [GeForce GT 740]" "" ""' > "$F/lspci-0000:01:00.0"
comprobar "estado GT 740: 470 probada" [ "$(estado RAMA_RECOMENDADA LAZARO_ARCH=x86_64 LAZARO_CPUINFO="$CPU_SIN_IBT")/$(estado ESTADO_RAMA LAZARO_ARCH=x86_64 LAZARO_CPUINFO="$CPU_SIN_IBT")" = propietario/470/probada ]
comprobar "estado GT 740 con IBT: motivo" [ "$(estado MOTIVO_RAMA LAZARO_ARCH=x86_64 LAZARO_CPUINFO="$CPU_CON_IBT")" = 470-cpu-con-ibt ]
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GP106 [GeForce GTX 1060 6GB]" "" ""' > "$F/lspci-0000:01:00.0"
comprobar "estado GTX 1060: 580 sin probar" [ "$(estado RAMA_RECOMENDADA LAZARO_ARCH=x86_64)/$(estado ESTADO_RAMA LAZARO_ARCH=x86_64)" = propietario/580/sin-probar ]
# Portátil con Intel y NVIDIA: híbrido.
nuevo_sys
tarjeta 0000:00:02.0 0x8086 0x3e9b 0x030000 i915 1
tarjeta 0000:01:00.0 0x10de 0x1f91 0x030200 nouveau 0
echo 10 > "$TMP/sys/class/dmi/id/chassis_type"
echo '01:00.0 "3D controller" "NVIDIA Corporation" "TU117M [GeForce GTX 1650 Mobile / Max-Q]" "" ""' > "$F/lspci-0000:01:00.0"
comprobar "estado portátil Intel + NVIDIA: híbrido" [ "$(estado HIBRIDA LAZARO_ARCH=x86_64)" = si ]
comprobar "estado portátil híbrido: queda nouveau (optimus)" [ "$(estado MOTIVO_RAMA LAZARO_ARCH=x86_64)" = optimus ]

# Escritorio de la sesión.
nuevo_sys
tarjeta 0000:01:00.0 0x10de 0x2504 0x030000 nouveau 1
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GA106 [GeForce RTX 3060]" "" ""' > "$F/lspci-0000:01:00.0"
esc() { echo "$(estado ESCRITORIO_COMPATIBLE "$@") $(estado ESCRITORIO_NOMBRE "$@")"; }
comprobar "escritorio: XFCE en Xorg sirve" [ "$(esc XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE)" = "si XFCE" ]
comprobar "escritorio: LXQt sirve" [ "$(esc XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=LXQt)" = "si LXQt" ]
comprobar "escritorio: MATE sirve" [ "$(esc XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=MATE)" = "si MATE" ]
comprobar "escritorio: IceWM sin XDG_CURRENT_DESKTOP, por DESKTOP_SESSION" [ "$(esc XDG_SESSION_TYPE=x11 DESKTOP_SESSION=icewm-session)" = "si IceWM" ]
comprobar "escritorio: XFCE Wayland no" [ "$(estado ESCRITORIO_COMPATIBLE XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=XFCE)" = no ]
comprobar "escritorio: Plasma (Xorg) no" [ "$(estado ESCRITORIO_COMPATIBLE XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=KDE)" = no ]
comprobar "escritorio: GNOME no" [ "$(estado ESCRITORIO_COMPATIBLE XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=GNOME)" = no ]
mkdir -p "$dest/etc/runlevels/default" "$dest/usr/share/xsessions"
ln -sfn /etc/init.d/gdm "$dest/etc/runlevels/default/gdm"
comprobar "escritorio: con GDM no, aunque la sesión diga XFCE" [ "$(esc XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE)" = "no gdm" ]
rm -f "$dest/etc/runlevels/default/gdm"
: > "$dest/usr/share/xsessions/lxqt.desktop"
comprobar "escritorio: sin sesión (consola), LXQt instalado sirve" [ "$(esc)" = "si LXQt" ]
: > "$dest/usr/share/xsessions/plasmax11.desktop"
comprobar "escritorio: sin sesión, con Plasma instalado no" [ "$(estado ESCRITORIO_COMPATIBLE)" = no ]
rm -rf "$dest/usr/share/xsessions"

# Secure Boot y el USB de la Completa.
mkdir -p "$TMP/efi/efivars"
printf '\007\000\000\000\001' > "$TMP/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
comprobar "Secure Boot encendido" [ "$(estado SECURE_BOOT)" = si ]
printf '\007\000\000\000\000' > "$TMP/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
comprobar "Secure Boot apagado" [ "$(estado SECURE_BOOT)" = no ]
comprobar "sin USB de la Completa" [ -z "$(estado USB_COMPLETA)" ]
USB="$TMP/medios/persona/LAZARO"
mkdir -p "$USB/nvidia" "$USB/apks/x86_64"
: > "$USB/nvidia/lazaro-nvidia-raiz-$VA.tar.zst"
comprobar "encuentra el USB de la Completa" [ "$(estado USB_COMPLETA)" = "$USB" ]

# --motivo: solo si la vuelta atrás es lo último y NVIDIA no está cargado.
REG="$dest/var/log/lazaro-nvidia.log"
mkdir -p "${REG%/*}"
motivo() { env PATH="$PATH_PRUEBA" LAZARO_SYS="$TMP/sys" LAZARO_DESTINO="$dest" sh "$PROG" --motivo; }
printf '2026-12-10 10:00:00 activado %s\n2026-12-15 08:01:02 vuelta atrás: el módulo de NVIDIA no cargó\nVuelve nouveau en el próximo arranque.\n' "$VA" > "$REG"
comprobar "motivo: la última vuelta atrás, con su fecha" [ "$(motivo)" = "$(printf '2026-12-15 08:01:02\tel módulo de NVIDIA no cargó')" ]
comprobar "estado: trae el motivo" [ "$(estado ULTIMA_VUELTA_ATRAS)" = "el módulo de NVIDIA no cargó" ]
# Lo que hace lazaro-nvidia.initd al volver: --desactivar con AUTO=1.
mkdir -p "$dest/etc/modprobe.d"
LAZARO_NVIDIA_AUTO=1 LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null
comprobar "motivo: la desactivación automática no lo tapa" [ -n "$(motivo)" ]
comprobar "el servicio de arranque desactiva con AUTO=1" grep -q 'LAZARO_NVIDIA_AUTO=1 "$p" --desactivar' "$DIR/live/usr/share/lazaro/nvidia/lazaro-nvidia.initd"
mkdir -p "$TMP/sys/module/nvidia"
comprobar "motivo: con NVIDIA cargado, nada" [ -z "$(motivo)" ]
rmdir "$TMP/sys/module/nvidia"
LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null
comprobar "motivo: después de desactivar a mano, nada" [ -z "$(motivo)" ]
comprobar "desactivar a mano queda anotado" grep -q ' desactivado$' "$REG"

# --activar anota y empieza con la cuenta de intentos en cero.
mkdir -p "$dest/var/lib/lazaro-nvidia"
echo 1 > "$dest/var/lib/lazaro-nvidia/intentos-xorg"
mkdir -p "$dest/opt/lazaro-nvidia"
[ -d "$dest/opt/lazaro-nvidia/raiz" ] || cp -a "$TMP/raiz-va" "$dest/opt/lazaro-nvidia/raiz"
LAZARO_DESTINO="$dest" sh "$PROG" --activar >/dev/null
comprobar "activar: borra la cuenta de intentos del Xorg" [ ! -e "$dest/var/lib/lazaro-nvidia/intentos-xorg" ]
comprobar "activar: queda anotado" sh -c 'tail -n 1 "$1" | grep -q " activado $2$"' _ "$REG" "$VA"
LAZARO_DESTINO="$dest" sh "$PROG" --desactivar >/dev/null

# --desde-usb en un sistema de mentira.
rm -rf "$dest"
mkdir -p "$dest/opt" "$dest/etc" "$dest/lib/apk/db" "$dest/usr/share/kernel/lts" "$dest/lib/modules/6.18.66-0-lts" "$dest/usr/src/nvidia-open-$VA"
echo 3.25.1 > "$dest/etc/alpine-release"
echo 6.18.66-0-lts > "$dest/usr/share/kernel/lts/kernel.release"
: > "$dest/lib/modules/6.18.66-0-lts/modules.dep"
printf 'C:Q1\nP:linux-lts\nV:6.18.66-r0\n\nC:Q2\nP:nvidia-open-src\nV:%s-r0\n\n' "$VA" > "$dest/lib/apk/db/installed"
: > "$dest/usr/src/nvidia-open-$VA/AKMBUILD"
echo 3.25.0 > "$USB/.alpine-release"
tar -C "$TMP/raiz-va" -cf "$USB/nvidia/lazaro-nvidia-raiz-$VA.tar.zst" .
echo "$VA" > "$F/akms-version"
# La lista de sumas firmada (repo/firmar-usb.py) con una llave en la que
# confía el equipo (LAZARO_APK_KEYS) y otra que no.
mkdir -p "$TMP/llaves"
openssl genrsa -out "$TMP/llave.rsa" 2048 2>/dev/null
openssl rsa -in "$TMP/llave.rsa" -pubout -out "$TMP/llaves/lazaro.rsa.pub" 2>/dev/null
openssl genrsa -out "$TMP/ajena.rsa" 2048 2>/dev/null
firmar_sumas() { # LLAVE
	(cd "$USB/nvidia" && sha256sum "lazaro-nvidia-raiz-$VA.tar.zst" > SHA256SUMS)
	openssl dgst -sha256 -sign "$1" -out "$USB/nvidia/SHA256SUMS.sig" "$USB/nvidia/SHA256SUMS"
}
firmar_sumas "$TMP/llave.rsa"
desde_usb() { # [VARIABLES...]
	rm -f "$F/modver" "$F/apk.log" "$F/akms.log"
	rc=0
	env PATH="$PATH_PRUEBA" LAZARO_SYS="$TMP/sys" LAZARO_PROC="$TMP/procx" LAZARO_DESTINO="$dest" \
		LAZARO_CMDLINE=/dev/null LAZARO_CPUINFO="$CPU_SIN_IBT" LAZARO_ARCH=x86_64 LAZARO_NVIDIA_MINIMO=1 \
		LAZARO_APK_KEYS="$TMP/llaves" LAZARO_NVIDIA_CANDADO="$TMP/candado" \
		XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE DESKTOP_SESSION= "$@" sh "$PROG" --desde-usb "$USB" > "$TMP/salida" 2>&1 || rc=$?
}
sin_cambios() { [ ! -e "$dest/etc/modprobe.d/lazaro-nvidia.conf" ] && [ ! -e "$dest/opt/lazaro-nvidia/raiz" ] && [ ! -s "$F/apk.log" ]; }
echo 3.24.2 > "$USB/.alpine-release"
desde_usb
comprobar "desde-usb: otra rama de Alpine, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=alpine "$2"' _ "$rc" "$TMP/salida"
comprobar "desde-usb: otra rama de Alpine, sin cambios" sin_cambios
echo 3.25.0 > "$USB/.alpine-release"
desde_usb XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=GNOME
comprobar "desde-usb: escritorio no compatible, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=escritorio "$2"' _ "$rc" "$TMP/salida"
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GP106 [GeForce GTX 1060]" "" ""' > "$F/lspci-0000:01:00.0"
desde_usb
comprobar "desde-usb: GTX 1060 (sin rama lista), no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=rama "$2"' _ "$rc" "$TMP/salida"
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GA106 [GeForce RTX 3060]" "" ""' > "$F/lspci-0000:01:00.0"
desde_usb LAZARO_NVIDIA_MINIMO=999999999999
comprobar "desde-usb: sin espacio, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=espacio "$2"' _ "$rc" "$TMP/salida"
echo 6.18.70-0-lts > "$dest/usr/share/kernel/lts/kernel.release"
desde_usb
comprobar "desde-usb: kernel actualizado sin reiniciar, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=reiniciar "$2"' _ "$rc" "$TMP/salida"
echo 6.18.66-0-lts > "$dest/usr/share/kernel/lts/kernel.release"
rm -f "$USB/nvidia/SHA256SUMS.sig"
desde_usb
comprobar "desde-usb: sin la lista de sumas firmada, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=firma "$2"' _ "$rc" "$TMP/salida"
comprobar "desde-usb: sin firma, sin cambios" sin_cambios
firmar_sumas "$TMP/ajena.rsa"
desde_usb
comprobar "desde-usb: sumas firmadas con otra llave, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=firma "$2"' _ "$rc" "$TMP/salida"
firmar_sumas "$TMP/llave.rsa"
echo "0000000000000000000000000000000000000000000000000000000000000000  otra.tar.zst" >> "$USB/nvidia/SHA256SUMS"
desde_usb
comprobar "desde-usb: sumas cambiadas después de firmar, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=firma "$2"' _ "$rc" "$TMP/salida"
firmar_sumas "$TMP/llave.rsa"
echo dañado >> "$USB/nvidia/lazaro-nvidia-raiz-$VA.tar.zst"
desde_usb
comprobar "desde-usb: sysroot que no coincide con su suma firmada, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=suma "$2"' _ "$rc" "$TMP/salida"
comprobar "desde-usb: sysroot dañado, sin cambios" sin_cambios
tar -C "$TMP/raiz-va" -cf "$USB/nvidia/lazaro-nvidia-raiz-$VA.tar.zst" .
firmar_sumas "$TMP/llave.rsa"
# Otra ventana o terminal ya está cambiando el controlador.
if command -v flock >/dev/null 2>&1; then
	: > "$TMP/candado"
	mkfifo "$TMP/candado-listo" "$TMP/candado-suelta"
	( exec 8>>"$TMP/candado"; flock 8; echo > "$TMP/candado-listo"; read -r _ < "$TMP/candado-suelta" ) &
	# Con tiempo límite: si el que toma el candado falla, la prueba no se
	# queda esperando para siempre.
	timeout 60 sh -c 'read -r _ < "$1"' sh "$TMP/candado-listo" || { echo "FALLO: el candado de prueba no se tomó" >&2; exit 1; }
	desde_usb
	echo > "$TMP/candado-suelta"
	wait
	comprobar "desde-usb: con el candado tomado, 75 sin cambios" sh -c '[ "$1" = 75 ] && grep -qx ERROR=candado "$2"' _ "$rc" "$TMP/salida"
	comprobar "desde-usb: candado ocupado, sin cambios" sin_cambios
fi
: > "$F/akms-falla"
desde_usb
rm -f "$F/akms-falla"
comprobar "desde-usb: si no compila, falla" sh -c '[ "$1" != 0 ] && grep -qx ERROR=compilar "$2"' _ "$rc" "$TMP/salida"
comprobar "desde-usb: si no compila, queda nouveau" [ ! -e "$dest/etc/modprobe.d/lazaro-nvidia.conf" ]
comprobar "desde-usb: si no compila, queda anotado" grep -q ' falló la instalación$' "$dest/var/log/lazaro-nvidia.log"
# Sin /opt (todavía no hubo nada ahí): cuenta el disco de /.
rmdir "$dest/opt"
desde_usb
comprobar "desde-usb: sin /opt, termina bien" sh -c '[ "$1" = 0 ]' _ "$rc"
[ "$rc" = 0 ] || cat "$TMP/salida" >&2
rm -rf "$dest/opt/lazaro-nvidia"
VERSION_470=$(sed -n 's/^VERSION_470=\([0-9.]*\).*/\1/p' "$PROG")
# Kepler (470): si no se puede poner su espacio de usuario, no queda el
# sysroot de la actual a medias.
rm -f "$dest/etc/modprobe.d/lazaro-nvidia.conf"
printf 'C:Q1\nP:linux-lts\nV:6.18.66-r0\n\nC:Q2\nP:nvidia-470-src\nV:%s-r0\n\n' "$VERSION_470" >> "$dest/lib/apk/db/installed"
mkdir -p "$dest/usr/src/nvidia-470-$VERSION_470"
: > "$dest/usr/src/nvidia-470-$VERSION_470/AKMBUILD"
echo "$VERSION_470" > "$F/akms-version"
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GK107 [GeForce GT 740]" "" ""' > "$F/lspci-0000:01:00.0"
# Un .run dañado en el USB (no coincide con su SHA-512): no se ejecuta.
echo dañado > "$USB/nvidia/NVIDIA-Linux-x86_64-$VERSION_470.run"
desde_usb
rm -f "$USB/nvidia/NVIDIA-Linux-x86_64-$VERSION_470.run"
echo '01:00.0 "VGA compatible controller" "NVIDIA Corporation" "GA106 [GeForce RTX 3060]" "" ""' > "$F/lspci-0000:01:00.0"
echo "$VA" > "$F/akms-version"
comprobar "desde-usb: Kepler sin la 470, ERROR=espacio-usuario" sh -c '[ "$1" != 0 ] && grep -qx ERROR=espacio-usuario "$2"' _ "$rc" "$TMP/salida"
comprobar "desde-usb: Kepler sin la 470, no deja el sysroot de la actual" [ ! -e "$dest/opt/lazaro-nvidia/raiz" ]
comprobar "desde-usb: Kepler sin la 470, queda nouveau" [ ! -e "$dest/etc/modprobe.d/lazaro-nvidia.conf" ]
desde_usb
comprobar "desde-usb: termina bien" sh -c '[ "$1" = 0 ]' _ "$rc"
[ "$rc" = 0 ] || cat "$TMP/salida" >&2
comprobar "desde-usb: cabeceras de la versión exacta del kernel" grep -q "build-base linux-lts-dev=6.18.66-r0" "$F/apk.log"
comprobar "desde-usb: el módulo desde el USB" grep -q -- "--repository $USB/apks nvidia-open-src~$VA zstd" "$F/apk.log"
comprobar "desde-usb: sysroot instalado" [ -x "$dest/opt/lazaro-nvidia/raiz/usr/bin/Xorg" ]
comprobar "desde-usb: activado" grep -qx 'blacklist nouveau' "$dest/etc/modprobe.d/lazaro-nvidia.conf"
comprobar "desde-usb: queda anotado" grep -q " instalado desde $USB$" "$dest/var/log/lazaro-nvidia.log"
comprobar "desde-usb: avisa los pasos a la ventana" sh -c 'grep -qx PASO=paquetes "$1" && grep -qx PASO=compilar "$1" && grep -qx PASO=activar "$1"' _ "$TMP/salida"
# Otro kernel instalado (el Kernel Lázaro junto al LTS) cuyas cabeceras
# el USB no trae: no frena la instalación, solo avisa.
mkdir -p "$dest/usr/share/kernel/lazaro"
echo 7.3.8-0-lazaro > "$dest/usr/share/kernel/lazaro/kernel.release"
printf 'C:Q3\nP:linux-lazaro\nV:7.3.8-r0\n\n' >> "$dest/lib/apk/db/installed"
echo "linux-lazaro-dev@lazaro" > "$F/apk-falla-paq"
desde_usb
rm -f "$F/apk-falla-paq"
comprobar "desde-usb: sin las cabeceras de otro kernel, termina bien" sh -c '[ "$1" = 0 ]' _ "$rc"
comprobar "desde-usb: las del kernel en uso, obligatorias y aparte" sh -c 'grep -q "build-base linux-lts-dev=6.18.66-r0$" "$1" && grep -q " linux-lazaro-dev@lazaro$" "$1"' _ "$F/apk.log"
# Primero solo con el USB (sin internet); el kernel Lázaro, con su etiqueta.
comprobar "desde-usb: primero solo con el USB" grep -q -- "--no-network --repositories-file /dev/null --repository $USB/apks build-base" "$F/apk.log"
comprobar "desde-usb: avisa del otro kernel" grep -q "aviso: no se pudieron instalar linux-lazaro-dev" "$TMP/salida"
echo "linux-lts-dev=6.18.66-r0" > "$F/apk-falla-paq"
desde_usb
rm -f "$F/apk-falla-paq"
comprobar "desde-usb: sin las cabeceras del kernel en uso, falla" sh -c '[ "$1" != 0 ]' _ "$rc"
rm -rf "$dest/usr/share/kernel/lazaro"
desde_usb

# --reparar
reparar() {
	rm -f "$F/modver" "$F/apk.log" "$F/akms.log"
	rc=0
	env PATH="$PATH_PRUEBA" LAZARO_SYS="$TMP/sys" LAZARO_PROC="$TMP/procx" LAZARO_DESTINO="$dest" LAZARO_NVIDIA_CANDADO="$TMP/candado" \
		XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE DESKTOP_SESSION= "$@" \
		sh "$PROG" --reparar > "$TMP/salida" 2>&1 || rc=$?
}
reparar XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=XFCE
comprobar "reparar: XFCE en Wayland, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=escritorio "$2" && [ ! -s "$3" ]' _ "$rc" "$TMP/salida" "$F/akms.log"
reparar XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=GNOME
comprobar "reparar: GNOME en Xorg, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=escritorio "$2" && [ ! -s "$3" ]' _ "$rc" "$TMP/salida" "$F/akms.log"
cp "$dest/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia" "$TMP/lazaro-nvidia.conf"
: > "$dest/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia"
reparar
cp "$TMP/lazaro-nvidia.conf" "$dest/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia"
comprobar "reparar: sin VERSION en el sysroot, no" sh -c '[ "$1" != 0 ] && grep -qx ERROR=sysroot "$2"' _ "$rc" "$TMP/salida"
rm -f "$F/mkinitfs.log"
reparar LAZARO_NVIDIA_INITRAMFS_PRUEBA=1
comprobar "reparar: termina bien" [ "$rc" = 0 ]
comprobar "reparar: mkinitfs una sola vez por kernel" sh -c '[ "$(cat "$1")" = 6.18.66-0-lts ]' _ "$F/mkinitfs.log"
[ "$rc" = 0 ] || cat "$TMP/salida" >&2
comprobar "reparar: vuelve a compilar con akms" grep -q "^install -k all -r $dest/usr/src/nvidia-open-$VA$" "$F/akms.log"
comprobar "reparar: queda anotado" grep -q " reparado $VA$" "$dest/var/log/lazaro-nvidia.log"
: > "$F/akms-falla"
reparar
rm -f "$F/akms-falla"
comprobar "reparar: si no compila, falla" sh -c '[ "$1" != 0 ] && grep -qx ERROR=compilar "$2"' _ "$rc" "$TMP/salida"

# --quitar-todo
mkdir -p "$dest/lib/modules/6.18.66-0-lts/extra/nvidia" "$dest/etc/init.d"
: > "$dest/lib/modules/6.18.66-0-lts/extra/nvidia/nvidia.ko"
quitar() {
	rm -f "$F/apk.log" "$F/akms.log"
	rc=0
	env PATH="$PATH_PRUEBA" LAZARO_SYS="$TMP/sys" LAZARO_PROC="$TMP/procx" LAZARO_DESTINO="$dest" LAZARO_NVIDIA_CANDADO="$TMP/candado" "$@" \
		sh "$PROG" --quitar-todo > "$TMP/salida" 2>&1 || rc=$?
}
LAZARO_DESTINO="$dest" sh "$PROG" --activar >/dev/null
echo "x $dest/opt/lazaro-nvidia/raiz/dev devtmpfs rw 0 0" > "$TMP/procx/mounts"
quitar
comprobar "quitar-todo: con el sysroot montado, no borra" sh -c '[ "$1" != 0 ] && grep -qx ERROR=montado "$2" && [ -x "$3/opt/lazaro-nvidia/raiz/usr/bin/Xorg" ]' _ "$rc" "$TMP/salida" "$dest"
comprobar "quitar-todo: con el sysroot montado, sigue activado" grep -qx 'blacklist nouveau' "$dest/etc/modprobe.d/lazaro-nvidia.conf"
: > "$TMP/procx/mounts"
echo 1 > "$F/apk-rc"
rm -f "$F/mkinitfs.log"
quitar LAZARO_NVIDIA_INITRAMFS_PRUEBA=1
rm -f "$F/apk-rc"
comprobar "quitar-todo: si apk no puede quitar, el initramfs se rehace igual (sin la lista negra)" grep -qx "6.18.66-0-lts" "$F/mkinitfs.log"
comprobar "quitar-todo: si apk no puede quitar, falla" sh -c '[ "$1" != 0 ] && grep -qx ERROR=quitar "$2"' _ "$rc" "$TMP/salida"
comprobar "quitar-todo: si apk no puede quitar, el sysroot sigue" [ -x "$dest/opt/lazaro-nvidia/raiz/usr/bin/Xorg" ]
comprobar "quitar-todo: si apk no puede quitar, no anota quitado" sh -c '! tail -n 1 "$1" | grep -q " quitado$"' _ "$dest/var/log/lazaro-nvidia.log"
rm -f "$F/mkinitfs.log"
quitar LAZARO_NVIDIA_INITRAMFS_PRUEBA=1
comprobar "quitar-todo: termina bien" [ "$rc" = 0 ]
comprobar "quitar-todo: mkinitfs una sola vez por kernel" sh -c '[ "$(cat "$1")" = 6.18.66-0-lts ]' _ "$F/mkinitfs.log"
comprobar "quitar-todo: sin sysroot" [ ! -e "$dest/opt/lazaro-nvidia" ]
comprobar "quitar-todo: sin el módulo que compiló el instalador" [ ! -e "$dest/lib/modules/6.18.66-0-lts/extra/nvidia" ]
comprobar "quitar-todo: sin servicios ni regla de udev" sh -c '[ ! -e "$1/etc/init.d/lazaro-nvidia" ] && [ ! -e "$1/etc/init.d/nvidia-persistenced" ] && [ ! -e "$1/etc/udev/rules.d/60-lazaro-nvidia.rules" ] && [ ! -e "$1/usr/libexec/lazaro/nvidia-raiz" ]' _ "$dest"
comprobar "quitar-todo: nouveau vuelve" [ ! -e "$dest/etc/modprobe.d/lazaro-nvidia.conf" ]
comprobar "quitar-todo: akms antes que apk" sh -c 'grep -q "^uninstall -k all nvidia-open/all$" "$1"' _ "$F/akms.log"
comprobar "quitar-todo: quita los paquetes instalados" grep -qx "del --no-progress nvidia-open-src nvidia-470-src" "$F/apk.log"
comprobar "quitar-todo: queda anotado" sh -c 'tail -n 1 "$1" | grep -q " quitado$"' _ "$dest/var/log/lazaro-nvidia.log"

# Turno de apk: si la ventana ya lo tiene (LAZARO_APK_CANDADO_TOMADO=1),
# el motor no lo pide otra vez (se quedarían esperándose para siempre).
if command -v flock >/dev/null 2>&1 && command -v timeout >/dev/null 2>&1; then
	AT="$TMP/apk-turno"
	mkdir -p "$AT/bin"
	printf '#!/bin/sh\necho "apk $*" >> "%s/apk.log"\n' "$AT" > "$AT/bin/apk"
	chmod +x "$AT/bin/apk"
	{ echo 'DESTINO=""'; sed -n '/^apk_turno() {/,/^}/p' "$PROG" | sed "s|/run/lazaro-apk.lock|$AT/candado|g; s|\[ -w /run \]|true|"; echo 'apk_turno add algo'; } > "$AT/turno.sh"
	flock "$AT/candado" sleep 20 &
	at_pid=$!
	sleep 0.5
	rc=0; PATH="$AT/bin:$PATH" LAZARO_APK_CANDADO_TOMADO=1 timeout 5 sh "$AT/turno.sh" || rc=$?
	comprobar "turno de apk: con el candado ya tomado por la ventana, no lo espera" [ "$rc" = 0 ]
	# (El código de timeout cambia: 124 en GNU, 143 en busybox. Lo que
	# importa es que apk no llegó a correr.)
	rm -f "$AT/apk.log"
	rc=0; PATH="$AT/bin:$PATH" timeout 2 sh "$AT/turno.sh" || rc=$?
	comprobar "turno de apk: sin eso, espera a quien lo tiene" sh -c '[ "$1" != 0 ] && [ ! -e "$2" ]' _ "$rc" "$AT/apk.log"
	# El timeout de busybox solo mata a sh: la subshell que espera el
	# candado queda; se termina antes de soltarlo.
	pkill -f "$AT/turno.sh" 2>/dev/null || true
	kill "$at_pid" 2>/dev/null; wait "$at_pid" 2>/dev/null || true
fi

echo
if [ "$fallos" -eq 0 ]; then echo "Todo bien ($n casos)."; else echo "$fallos de $n casos fallaron." >&2; exit 1; fi
