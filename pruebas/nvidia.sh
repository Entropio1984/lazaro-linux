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
trap 'rm -rf "$TMP" "$CPU_SIN_IBT" "$CPU_CON_IBT"' EXIT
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
if PATH=/usr/bin:/bin sh "$PROG" --rama >/dev/null 2>&1; then echo "FALLO $n --rama sin lazaro-graficas no falla" >&2; fallos=$((fallos + 1)); else echo "ok   $n --rama sin lazaro-graficas: falla"; fi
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

echo
if [ "$fallos" -eq 0 ]; then echo "Todo bien ($n casos)."; else echo "$fallos de $n casos fallaron." >&2; exit 1; fi
