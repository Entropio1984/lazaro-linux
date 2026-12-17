#!/bin/sh
# Prueba lazaro-nvidia-ventana (botón "Controlador NVIDIA" de la
# Bienvenida) sin ventanas, sin tarjeta NVIDIA y sin ser administrador:
# con un motor de mentira (anota cómo lo llaman) y mount, umount y flatpak
# de mentira:
#   - la parte de administrador: órdenes, candado, USB conectado o .iso
#     (abierto como la persona, montado solo lectura y desmontado siempre),
#     USB sin la firma de Lázaro, la pieza GL.nvidia de Flatpak;
#   - los avisos y cuándo se puede instalar, con estados de ejemplo;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
# El motor (lazaro-nvidia) tiene sus propias pruebas: pruebas/nvidia.sh.
#
#   pruebas/nvidia-ventana.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-nvidia-ventana"
TMP="$(mktemp -d)"
trap '[ -n "${GUARDAR:-}" ] || rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE
export LANG=C

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() {
	n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2
	[ ! -f "$TMP/sal.txt" ] || sed 's/^/    sal: /' "$TMP/sal.txt" | tail -n 15 >&2
}
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# Programas de mentira.
B="$TMP/bin"
mkdir -p "$B"
for p in python3 sh; do ln -s "$(command -v "$p")" "$B/$p"; done
cat > "$B/mount" <<'EOF'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
# mount -t iso9660 -o OPCIONES ARCHIVO CARPETA: copia la ISO de mentira.
echo "$*" >> "$T/mount.log"
eval "d=\${$#}"
[ ! -e "$T/mount-falla" ] || { echo "mount: no se pudo" >&2; exit 32; }
# Un mount que no acepta /proc/self/fd/N (plan B: la ruta).
case "$*" in */proc/self/fd/*) [ ! -e "$T/mount-sin-fd" ] || { echo "mount: fd no" >&2; exit 32; } ;; esac
cp -a "$T/iso/." "$d/"
EOF
cat > "$B/umount" <<'EOF'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
echo "$*" >> "$T/umount.log"
eval "d=\${$#}"
rm -rf "$d"/* "$d"/.alpine-release
EOF
cat > "$B/flatpak" <<'EOF'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
echo "$*" >> "$T/flatpak.log"
case "$1" in
	info) exit 1 ;;
	install) [ ! -e "$T/flatpak-falla" ] || exit 1 ;;
	remotes) [ -e "$T/sin-flathub" ] || echo flathub ;;
esac
exit 0
EOF
cat > "$TMP/motor" <<'EOF'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
echo "$* | $XDG_SESSION_TYPE:$XDG_CURRENT_DESKTOP:$DESKTOP_SESSION" >> "$T/motor.log"
echo "candado=${LAZARO_NVIDIA_CANDADO_TOMADO:-}" >> "$T/motor-candado.log"
echo "$1 apk=${LAZARO_APK_CANDADO_TOMADO:-}" >> "$T/motor-apk.log"
[ "$1" != --desde-usb ] || [ -d "$2/apks" ] || { echo "ERROR=usb"; exit 1; }
echo "PASO=paquetes"
echo "una línea del motor"
if [ -e "$T/motor-error" ]; then echo "ERROR=$(cat "$T/motor-error")"; echo "lazaro-nvidia: falló" >&2; exit 1; fi
exit 0
EOF
chmod +x "$B/mount" "$B/umount" "$B/flatpak" "$TMP/motor"
export T="$TMP"

# Un USB de la Completa: apks/x86_64 con el índice firmado por una llave
# que el equipo conoce, y nvidia/.
LLAVES="$TMP/llaves"
mkdir -p "$LLAVES"
: > "$LLAVES/lazaro.rsa.pub"
usb() { # CARPETA LLAVE
	mkdir -p "$1/apks/x86_64" "$1/nvidia"
	: > "$1/nvidia/lazaro-nvidia-raiz-620.73.04.tar.zst"
	echo 3.25.0 > "$1/.alpine-release"
	python3 - "$1/apks/x86_64/APKINDEX.tar.gz" "$2" <<'EOP'
import io, sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as t:
    for nombre in (".SIGN.RSA." + sys.argv[2], "APKINDEX"):
        datos = b"x"
        i = tarfile.TarInfo(nombre)
        i.size = len(datos)
        t.addfile(i, io.BytesIO(datos))
EOP
}
M="$TMP/media"
usb "$M/persona/LAZARO" lazaro.rsa.pub
usb "$TMP/iso" lazaro.rsa.pub
mkdir -p "$TMP/sistema/opt/lazaro-nvidia/raiz/etc"
echo "VERSION=620.73.04" > "$TMP/sistema/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia"

# El registro de verdad no se toca (cómo estaba antes de las pruebas).
registro_real() { stat -c '%s %Y' /var/log/lazaro-nvidia.log 2>/dev/null || echo no-existe; }
REGISTRO_ANTES="$(registro_real)"

raiz() { # ARGUMENTOS...
	rm -f "$TMP/motor.log" "$TMP/mount.log" "$TMP/umount.log" "$TMP/flatpak.log"
	rc=0
	LAZARO_NVIDIA_LOG="$TMP/nvidia.log" LAZARO_NVIDIA_PATH="$B" LAZARO_NVIDIA_MOTOR="$TMP/motor" LAZARO_NVIDIA_CANDADO="$TMP/candado" \
		LAZARO_NVIDIA_CANDADO_APK="$TMP/candado-apk" LAZARO_NVIDIA_MEDIOS="$M" LAZARO_APK_KEYS="$LLAVES" \
		LAZARO_DESTINO="$TMP/sistema" python3 "$PROG" --raiz "$@" > "$TMP/sal.txt" 2>&1 || rc=$?
}

# 1. Órdenes.
raiz borrar-todo
es "orden desconocida: código 2" '[ "$rc" = 2 ]'
raiz quitar --todo
es "quitar con otra opción: código 2" '[ "$rc" = 2 ]'
if [ "$(id -u)" != 0 ]; then
	rc=0; python3 "$PROG" --raiz reparar > "$TMP/sal.txt" 2>&1 || rc=$?
	es "--raiz sin ser administrador: código 1" '[ "$rc" = 1 ] && grep -q "Hace falta ser administrador" "$TMP/sal.txt"'
fi
rc=0; python3 "$PROG" --comprobar > "$TMP/sal.txt" 2>&1 || rc=$?
es "--comprobar responde" 'grep -q "^nvidia: " "$TMP/sal.txt"'

# 2. Desde el USB conectado (sin decir cuál: lo busca).
raiz --sesion x11:XFCE:xfce instalar
es "instalar desde el USB: termina bien" '[ "$rc" = 0 ]'
es "instalar: el motor recibe la carpeta del USB" 'grep -q "^--desde-usb $M/persona/LAZARO |" "$TMP/motor.log"'
es "instalar: el motor recibe la sesión (pkexec la borra)" 'grep -q "| x11:XFCE:xfce$" "$TMP/motor.log"'
es "instalar: el motor sabe que la ventana ya tiene el candado" 'grep -qx "candado=1" "$TMP/motor-candado.log"'
es "instalar: los pasos del motor llegan traducidos a la ventana" 'grep -q "^#% 20 Instalando lo necesario" "$TMP/sal.txt" && ! grep -q "^PASO=" "$TMP/sal.txt"'
es "instalar: pide la pieza GL.nvidia de la misma versión" 'grep -q "^install --system -y --noninteractive flathub runtime/org.freedesktop.Platform.GL.nvidia-620-73-04/x86_64/1.4$" "$TMP/flatpak.log"'
es "instalar: termina en 100" 'tail -n 1 "$TMP/sal.txt" | grep -q "^#% 100 "'
: > "$TMP/flatpak-falla"
raiz instalar "$M/persona/LAZARO"
rm -f "$TMP/flatpak-falla"
es "sin internet para GL.nvidia: termina bien con un aviso" '[ "$rc" = 0 ] && grep -q "^AVISO=" "$TMP/sal.txt"'
cp "$TMP/sal.txt" "$TMP/sal-sin-red.txt"
raiz instalar "$TMP/iso"
es "una carpeta fuera de los USB: no" '[ "$rc" = 1 ] && [ ! -e "$TMP/motor.log" ]'
usb "$M/persona/OTRA" otra.rsa.pub
raiz instalar "$M/persona/OTRA"
es "USB sin la firma de Lázaro: no, y no llama al motor" '[ "$rc" = 1 ] && grep -q "no está firmado" "$TMP/sal.txt" && [ ! -e "$TMP/motor.log" ]'
rm -rf "$M/persona/OTRA"
echo alpine > "$TMP/motor-error"
raiz instalar "$M/persona/LAZARO"
rm -f "$TMP/motor-error"
es "el motor no puede: el motivo en palabras" '[ "$rc" = 1 ] && grep -q "otra versión de Lázaro" "$TMP/sal.txt"'
es "el motor no puede: sin GL.nvidia" '[ ! -e "$TMP/flatpak.log" ]'

# 3. Desde un archivo .iso.
cp "$M/persona/LAZARO/nvidia/lazaro-nvidia-raiz-620.73.04.tar.zst" "$TMP/lazaro-completa.iso"
raiz instalar "$TMP/lazaro-completa.iso"
es "instalar desde .iso: termina bien" '[ "$rc" = 0 ]'
es ".iso: se monta solo lectura, sin ejecutar nada, el archivo ya abierto" 'grep -q "^-t iso9660 -o loop,ro,nosuid,nodev,noexec /proc/self/fd/[0-9]* " "$TMP/mount.log"'
es ".iso: el motor recibe la carpeta montada" 'grep -q "^--desde-usb .*lazaro-nvidia-iso\." "$TMP/motor.log"'
es ".iso: se desmonta al terminar" '[ -s "$TMP/umount.log" ]'
echo compilar > "$TMP/motor-error"
raiz instalar "$TMP/lazaro-completa.iso"
rm -f "$TMP/motor-error"
es ".iso: si falla, se desmonta igual" '[ "$rc" = 1 ] && [ -s "$TMP/umount.log" ]'
es ".iso: la carpeta montada no queda" '! ls -d "${TMPDIR:-/tmp}"/lazaro-nvidia-iso.* /run/lazaro-nvidia-iso.* >/dev/null 2>&1'
cp "$TMP/lazaro-completa.iso" "$TMP/lazaro-completa.img"
raiz instalar "$TMP/lazaro-completa.img"
es "un archivo que no es .iso: no" '[ "$rc" = 1 ] && [ ! -e "$TMP/mount.log" ]'
: > "$TMP/mount-falla"
raiz instalar "$TMP/lazaro-completa.iso"
rm -f "$TMP/mount-falla"
es ".iso que no se puede montar: no, y no llama al motor" '[ "$rc" = 1 ] && [ ! -e "$TMP/motor.log" ]'
: > "$TMP/mount-sin-fd"
raiz instalar "$TMP/lazaro-completa.iso"
rm -f "$TMP/mount-sin-fd"
es ".iso: si mount no acepta el archivo abierto, prueba con la ruta (el mismo archivo)" \
	'[ "$rc" = 0 ] && [ "$(grep -c . "$TMP/mount.log")" = 2 ] && tail -n 1 "$TMP/mount.log" | grep -q " $TMP/lazaro-completa.iso " && grep -q "^--desde-usb " "$TMP/motor.log"'
if [ "$(id -u)" != 0 ]; then
	chmod 000 "$TMP/lazaro-completa.iso"
	raiz instalar "$TMP/lazaro-completa.iso"
	chmod 644 "$TMP/lazaro-completa.iso"
	es ".iso que la persona no puede leer: no" '[ "$rc" = 1 ] && [ ! -e "$TMP/mount.log" ]'
fi

# 4. Reparar y volver al libre.
raiz reparar
es "reparar: llama a --reparar" '[ "$rc" = 0 ] && grep -q "^--reparar |" "$TMP/motor.log"'
raiz quitar
es "volver al libre: --desactivar (los archivos se quedan)" '[ "$rc" = 0 ] && grep -q "^--desactivar |" "$TMP/motor.log"'
raiz quitar --borrar
es "volver al libre y borrar: --quitar-todo" '[ "$rc" = 0 ] && grep -q "^--quitar-todo |" "$TMP/motor.log"'
# Con el candado de apk en la mano, la ventana se lo dice al motor (si no,
# el motor lo pediría otra vez y se quedarían esperándose).
es "instalar, reparar y borrar: el motor sabe que la ventana tiene el turno de apk" \
	'grep -qx -- "--desde-usb apk=1" "$TMP/motor-apk.log" && grep -qx -- "--reparar apk=1" "$TMP/motor-apk.log" && grep -qx -- "--quitar-todo apk=1" "$TMP/motor-apk.log"'
es "desactivar no toma el turno de apk" 'grep -qx -- "--desactivar apk=" "$TMP/motor-apk.log"'
# Solo la pieza para Flatpak (al instalar no había internet).
raiz flatpak
es "flatpak: instala GL.nvidia sin tocar el motor" '[ "$rc" = 0 ] && grep -q "^install --system .*GL.nvidia-620-73-04/" "$TMP/flatpak.log" && [ ! -e "$TMP/motor.log" ]'
: > "$TMP/flatpak-falla"
raiz flatpak
rm -f "$TMP/flatpak-falla"
es "flatpak: sin internet, falla y lo dice" '[ "$rc" != 0 ] && grep -q "¿Hay internet?" "$TMP/sal.txt"'
: > "$TMP/sin-flathub"
raiz flatpak
rm -f "$TMP/sin-flathub"
es "flatpak: sin Flathub, falla, lo dice y no intenta instalar" '[ "$rc" != 0 ] && grep -q "no tiene Flathub" "$TMP/sal.txt" && ! grep -q "^install" "$TMP/flatpak.log" && ! grep -q "^AVISO=" "$TMP/sal.txt"'
mv "$TMP/sistema/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia" "$TMP/version-guardada"
raiz flatpak
mv "$TMP/version-guardada" "$TMP/sistema/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia"
es "flatpak: sin el controlador instalado, falla (no dice Listo)" '[ "$rc" != 0 ] && ! grep -q "^#% 100 " "$TMP/sal.txt"'
mv "$B/flatpak" "$TMP/flatpak-guardado"
raiz flatpak
mv "$TMP/flatpak-guardado" "$B/flatpak"
es "flatpak: sin Flatpak, falla (no dice Listo)" '[ "$rc" != 0 ] && grep -q "Flatpak no está instalado" "$TMP/sal.txt"'
es "el registro va a LAZARO_NVIDIA_LOG (nada a /var/log)" '[ -s "$TMP/nvidia.log" ] && [ "$(registro_real)" = "$REGISTRO_ANTES" ]'
es "el aviso sin internet lleva al botón que se ve" 'grep "^AVISO=" "$TMP/sal-sin-red.txt" | grep -q "pulsa «Instalar la pieza para Flatpak»" && ! grep -q "Reparar cuando" "$TMP/sal-sin-red.txt"'

# 5. Dos a la vez no se pisan. El otro suelta el candado recién cuando
# esta termina (por las tuberías, sin esperas fijas).
mkfifo "$TMP/tomado" "$TMP/suelta"
python3 - "$TMP/candado" "$TMP/tomado" "$TMP/suelta" <<'EOF' &
import fcntl, sys
f = open(sys.argv[1], "w")
fcntl.flock(f, fcntl.LOCK_EX)
open(sys.argv[2], "w").write("tomado\n")
open(sys.argv[3]).read()
EOF
# Con tiempo límite: si el que toma el candado falla, la prueba no se
# queda esperando para siempre.
timeout 60 sh -c 'read -r _ < "$1"' sh "$TMP/tomado" || { echo "FALLO: el candado de prueba no se tomó" >&2; exit 1; }
raiz reparar
echo > "$TMP/suelta"
wait
es "con otra ventana trabajando: código 75" '[ "$rc" = 75 ] && [ ! -e "$TMP/motor.log" ]'

# 6. Avisos y cuándo se puede instalar, con estados de ejemplo (con el
# flatpak de mentira, que no tiene ninguna pieza).
rc=0
PATH="$B:$PATH" python3 - "$PROG" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import runpy, sys
g = runpy.run_path(sys.argv[1])
base = dict(PCI_ID="10de:2504", MODELO="GeForce RTX 3060", CONTROLADOR_ACTIVO="nouveau",
            RAMA_RECOMENDADA="propietario/actual", ESTADO_RAMA="probada", MOTIVO_RAMA="turing-o-posterior",
            ESCRITORIO_COMPATIBLE="si", ACTIVO_CONFIG="no", SECURE_BOOT="no")
def avisos(**c):
    e = dict(base, **c)
    return [t for t, _ in g["avisos_de"](e)], " ".join(x for _, x in g["avisos_de"](e))
casos = []
casos.append(("RTX 3060 con nouveau y XFCE: se puede instalar", g["puede_instalar"](base)))
casos.append(("sin avisos", avisos()[0] == []))
casos.append(("GNOME: no se puede", not g["puede_instalar"](dict(base, ESCRITORIO_COMPATIBLE="no"))))
casos.append(("GNOME: lo explica", "XFCE, MATE, LXQt" in avisos(ESCRITORIO_COMPATIBLE="no")[1]))
casos.append(("ya con NVIDIA: no se ofrece instalar", not g["puede_instalar"](dict(base, CONTROLADOR_ACTIVO="nvidia"))))
casos.append(("activado, falta reiniciar: no se ofrece instalar",
              not g["puede_instalar"](dict(base, ACTIVO_CONFIG="si"))))
t, x = avisos(ULTIMA_VUELTA_ATRAS="el módulo de NVIDIA no cargó", VUELTA_ATRAS_FECHA="2026-12-15 08:01:02")
casos.append(("vuelta atrás: primero, como error, con motivo, fecha y Reparar",
              t[:1] == ["error"] and "el módulo de NVIDIA no cargó" in x and "Reparar" in x and "15-12-2026 08:01" in x))
inst = dict(base, INSTALADO="620.73.04")
casos.append(("instalado y en el libre: no se instala otra vez, se repara",
              not g["puede_instalar"](inst) and g["puede_reparar"](inst)))
casos.append(("instalado y activo: no se repara", not g["puede_reparar"](dict(inst, ACTIVO_CONFIG="si"))))
casos.append(("en uso y sin GL.nvidia: se ofrece la pieza para Flatpak",
              g["falta_gl"](dict(inst, CONTROLADOR_ACTIVO="nvidia"))))
casos.append(("recién pidió volver al libre (sin reiniciar): no se ofrece la pieza",
              not g["falta_gl"](dict(inst, CONTROLADOR_ACTIVO="nvidia", REINICIO_PENDIENTE="desactivar"))))
import os
log = os.path.join(os.environ["T"], "registro-nuevo", "var", "log", "lazaro-nvidia.log")
g["registrar"].__globals__["LOG"] = log
g["registrar"]("prueba")
casos.append(("el registro crea su carpeta si no existe", os.path.isfile(log)))
open(os.path.join(os.environ["T"], "sin-flathub"), "w").close()
casos.append(("en uso, sin GL.nvidia pero sin Flathub: no se ofrece la pieza",
              not g["falta_gl"](dict(inst, CONTROLADOR_ACTIVO="nvidia"))))
os.remove(os.path.join(os.environ["T"], "sin-flathub"))
casos.append(("sin instalar: no se ofrece la pieza", not g["falta_gl"](dict(base, CONTROLADOR_ACTIVO="nvidia"))))
casos.append(("instalado pero en el libre: no se ofrece la pieza", not g["falta_gl"](inst)))
casos.append(("instalado, con GNOME: no se repara", not g["puede_reparar"](dict(inst, ESCRITORIO_COMPATIBLE="no"))))
casos.append(("reinicio pendiente", "reinicia" in avisos(REINICIO_PENDIENTE="activar")[1]))
casos.append(("Secure Boot", "Secure Boot" in avisos(SECURE_BOOT="si")[1]))
p = dict(RAMA_RECOMENDADA="propietario/580", ESTADO_RAMA="sin-probar", MOTIVO_RAMA="ultima-rama-580")
casos.append(("GTX 1060: no se puede, y lo explica", not g["puede_instalar"](dict(base, **p))
              and "GTX 750 a GTX 1080" in avisos(**p)[1]))
o = dict(RAMA_RECOMENDADA="nouveau", ESTADO_RAMA="", MOTIVO_RAMA="optimus")
casos.append(("portátil híbrido: lo explica", "dos tarjetas" in avisos(**o)[1]))
casos.append(("Kepler con IBT: lo explica", "ibt=off" in avisos(RAMA_RECOMENDADA="nouveau", MOTIVO_RAMA="470-cpu-con-ibt")[1]))
casos.append(("modo seguro: ofrece la resolución", "Resolución de pantalla" in avisos(CONTROLADOR_ACTIVO="seguro")[1]))
casos.append(("nvidia-smi en palabras", g["datos_smi"]("NVIDIA GeForce RTX 3060, 12288, 512, 41")
              == "Memoria de video: 512 MB usados de 12288 MB · Temperatura: 41 °C"))
casos.append(("nvidia-smi raro: nada", g["datos_smi"]("[N/A], x, y") == ""))
casos.append(("controlador en uso", g["controlador_en_palabras"](dict(CONTROLADOR_ACTIVO="nvidia",
              MODULO_CARGADO="620.73.04")) == "Oficial de NVIDIA 620.73.04"))
casos.append(("estado: CLAVE=valor hasta el final de la línea",
              g["leer_estado"]("MODELO=GeForce RTX 3060 = x\nmal\nNVIDIA_SMI=a, b")
              == {"MODELO": "GeForce RTX 3060 = x", "NVIDIA_SMI": "a, b"}))
for nombre, bien in casos:
    print("%s  %s" % ("ok  " if bien else "FALLO", nombre))
sys.exit(0 if all(b for _, b in casos) else 1)
EOF
cat "$TMP/sal.txt"
es "avisos y botones según el estado" '[ "$rc" = 0 ]'
# Cada paso y cada error del motor tiene su texto en la ventana.
for clave in $(sed -n 's/.*paso \([a-z-]*\)$/\1/p' "$DIR/live/usr/sbin/lazaro-nvidia" | sort -u); do
	es "paso del motor con texto: $clave" 'grep -q "\"$clave\": (" "$PROG"'
done
# Los pasos se traducen: traducciones/extraer.py tiene que encontrarlos.
es "los textos de los pasos están para traducir" 'grep -q "^msgid \"Revisando el equipo y el USB…\"$" "$DIR/traducciones/lazaro.pot" && grep -q "^msgid \"Borrando los archivos del controlador oficial…\"$" "$DIR/traducciones/lazaro.pot"'
for clave in $(sed -n 's/.*falla \([a-z-]*\) .*/\1/p' "$DIR/live/usr/sbin/lazaro-nvidia" | sort -u); do
	[ "$clave" = uso ] && continue
	es "error del motor con texto: $clave" 'grep -q "\"$clave\": _(" "$PROG"'
done

# 7. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas, con lazaro-graficas" 'grep -qw "lazaro-nvidia-ventana" "$DIR/repo/herramientas.sh" && grep -qw "lazaro-graficas" "$DIR/repo/herramientas.sh"'
es "el paquete pide pciutils (lspci)" 'grep -q "^depends=.*pciutils" "$DIR/paquetes/lazaro-herramientas/APKBUILD"'
es "pciutils va en el sistema instalado" 'grep -qx pciutils "$DIR/live/usr/share/lazaro/paquetes-base"'
es "menú con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-nvidia-ventana|Exec=/usr/local/sbin/lazaro-nvidia-ventana|" "$DIR/repo/herramientas.sh" && grep -q "s|^Exec=lazaro-nvidia-ventana|Exec=/usr/local/sbin/lazaro-nvidia-ventana|" "$DIR/live/usr/sbin/lazaro-instalar"'
es "menú solo en 64 bits (paquete)" 'grep -q "\"\$arch\" = x86_64.*lazaro-nvidia.desktop" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-install" && grep -q "\"\$arch\" = x86_64.*lazaro-nvidia.desktop" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-upgrade"'
es "el instalador copia ventana, motor y lazaro-graficas" 'grep -q "for nv_p in lazaro-nvidia lazaro-nvidia-ventana lazaro-graficas; do" "$DIR/live/usr/sbin/lazaro-instalar"'
es "menú: Controlador NVIDIA" 'grep -qx "Name=Controlador NVIDIA" "$DIR/live/usr/share/lazaro/lazaro-nvidia.desktop" && grep -qx "Exec=lazaro-nvidia-ventana" "$DIR/live/usr/share/lazaro/lazaro-nvidia.desktop"'
C37="$DIR/live/usr/share/lazaro/bienvenida/funciones/37-nvidia.conf"
es "botón de la Bienvenida: 37, Orden 370, solo con NVIDIA y en el sistema instalado" 'grep -qx "Orden=370" "$C37" && grep -qx "Condicion=nvidia" "$C37" && grep -qx "Donde=instalado" "$C37" && grep -qx "Ejecutar=lazaro-nvidia-ventana" "$C37"'
es "el diagnóstico junta su registro" 'grep -q "lazaro-nvidia.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "Liberar espacio no toca el controlador" 'grep -q "/opt/lazaro-nvidia" "$DIR/live/usr/sbin/lazaro-espacio"'
es "la ventana corre el programa de verdad (también llamado por nombre)" 'grep -q "os.path.realpath(__file__)" "$PROG"'
es "capturas para el manual" 'grep -q "foto nvidia " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
