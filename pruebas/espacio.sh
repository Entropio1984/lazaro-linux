#!/bin/sh
# Prueba lazaro-espacio (botón "Liberar espacio" de la Bienvenida) sin
# ventanas ni ser administrador, con una carpeta personal y un sistema de
# mentira:
#   - qué encuentra para limpiar y cuánto mide cada cosa;
#   - que limpie solo lo marcado, sin tocar documentos ni seguir enlaces;
#   - que no toque la caché de un navegador abierto;
#   - la parte de administrador: solo las categorías permitidas, los
#     registros viejos sí y los que usa el diagnóstico no;
#   - los archivos más grandes y el aviso de disco lleno;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
#
#   pruebas/espacio.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-espacio"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE XDG_CONFIG_HOME XDG_CACHE_HOME
export LANG=C

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# Archivo de N MB.
mb() { mkdir -p "$(dirname "$1")"; dd if=/dev/zero of="$1" bs=1048576 count="$2" 2>/dev/null; }

C="$TMP/casa"
S="$TMP/sistema"
mkdir -p "$TMP/proc" "$TMP/afuera" "$S/var/log/lightdm" "$TMP/bin"
mb "$C/.local/share/Trash/files/viejo.mp4" 3
mkdir -p "$C/.local/share/Trash/info"
echo x > "$C/.local/share/Trash/info/viejo.mp4.trashinfo"
mb "$C/.cache/thumbnails/large/a.png" 2
mb "$C/.cache/mozilla/firefox/perfil/cache2/b" 4
mb "$C/.var/app/org.mozilla.firefox/cache/c" 1
mb "$C/.mozilla/firefox/perfil/places.sqlite" 1
mb "$C/Videos/boda.mp4" 6
mb "$C/Descargas/lazaro.iso" 5
mb "$C/.oculto/grande.bin" 9
mkdir -p "$C/Documentos"
echo hola > "$C/Documentos/carta.odt"
echo importante > "$TMP/afuera/no-borrar"
ln -s "$TMP/afuera" "$C/.cache/thumbnails/enlace"
echo activo > "$S/var/log/messages"
mb "$S/var/log/messages.0" 1
mb "$S/var/log/rc.log.1.gz" 1
echo intento > "$S/var/log/lightdm/lightdm.log.old"
echo intento > "$S/var/log/lightdm/x-0.log.old"
# Samba: un registro por equipo, en uso, que termina en la dirección.
mkdir -p "$S/var/log/samba"
echo conexion > "$S/var/log/samba/log.192.168.1.20"
echo activo > "$S/var/log/lazaro-instalar.log"

export LAZARO_ESPACIO_CASA="$C" LAZARO_ESPACIO_SISTEMA="$S" LAZARO_ESPACIO_PROC="$TMP/proc"
export LAZARO_ESPACIO_LOG="$TMP/espacio.log"
# Sin flatpak: en la máquina de pruebas puede haber uno de verdad.
export PATH="$TMP/bin:$PATH"
esp() { python3 "$PROG" "$@"; }

# 1. Lo básico.
es "sintaxis de Python" 'python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$PROG"'
rc=0
esp --otra > /dev/null 2> "$TMP/otra.txt" || rc=$?
es "una orden desconocida se rechaza" '[ "$rc" = 2 ] && grep -q "^Uso: lazaro-espacio" "$TMP/otra.txt"'

# 2. Qué se puede limpiar.
esp --revisar > "$TMP/revisar.txt"
cuanto() { awk -F'\t' -v c="$1" '$1 == c { print $2 }' "$TMP/revisar.txt"; }
entre() { [ -n "$1" ] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }
es "papelera: unos 3 MB" 'entre "$(cuanto papelera)" 3000000 3400000'
es "miniaturas: unos 2 MB (sin seguir el enlace)" 'entre "$(cuanto miniaturas)" 2000000 2300000'
es "navegadores: caché de Firefox y de su Flatpak (5 MB), no el perfil" 'entre "$(cuanto navegadores)" 5000000 5600000'
es "registros viejos: messages.0 y rc.log.1.gz (2 MB)" 'entre "$(cuanto registros)" 2000000 2300000'
es "registros: es del sistema" 'grep -q "^registros	[0-9]*	sistema" "$TMP/revisar.txt"'
es "sin caché de apk no aparece" '! grep -q "^paquetes" "$TMP/revisar.txt"'
es "sin flatpak no aparece" '! grep -q "^flatpak" "$TMP/revisar.txt"'
mkdir -p "$TMP/cache-apk" "$S/etc/apk"
mb "$TMP/cache-apk/firefox-1.apk" 2
# El índice se queda tras "apk cache purge": no se cuenta.
mb "$TMP/cache-apk/APKINDEX.abc.tar.gz" 1
ln -s "$TMP/cache-apk" "$S/etc/apk/cache"
printf '#!/bin/sh\necho "$@" >> "%s/flatpak.txt"\n' "$TMP" > "$TMP/bin/flatpak"
chmod +x "$TMP/bin/flatpak"
mkdir -p "$S/var/lib/flatpak/runtime/org.gnome.Platform"
esp --revisar > "$TMP/revisar.txt"
es "con caché de apk aparece (2 MB, sin el índice)" 'entre "$(cuanto paquetes)" 2000000 2300000'
es "con Flatpak aparece, sin tamaño" '[ "$(cuanto flatpak)" = "?" ]'

# Un archivo con dos enlaces duros cuenta una vez.
mb "$C/.cache/thumbnails/duro" 2
ln "$C/.cache/thumbnails/duro" "$C/.cache/thumbnails/duro2"
es "enlaces duros: se cuentan una vez" 'entre "$(esp --revisar | awk -F"\t" "\$1 == \"miniaturas\" { print \$2 }")" 4000000 4400000'
rm -f "$C/.cache/thumbnails/duro" "$C/.cache/thumbnails/duro2"
mb "$C/.cache/thumbnails/afuera" 2
ln "$C/.cache/thumbnails/afuera" "$C/Documentos/copia-con-enlace"
es "enlace duro fuera de la caché: no se cuenta (no se liberaría)" 'entre "$(esp --revisar | awk -F"\t" "\$1 == \"miniaturas\" { print \$2 }")" 2000000 2400000'
rm -f "$C/.cache/thumbnails/afuera" "$C/Documentos/copia-con-enlace"

# 3. Un navegador abierto: su caché no se toca.
mkdir -p "$TMP/proc/4242"
printf '/usr/lib/firefox/firefox\0-P\0perfil\0' > "$TMP/proc/4242/cmdline"
esp --revisar > "$TMP/revisar.txt"
es "con Firefox abierto, la caché dice por qué no" 'grep -q "^navegadores	[0-9]*	persona	Cierra el navegador" "$TMP/revisar.txt"'
esp --limpiar navegadores > "$TMP/limpiar.txt"
es "con Firefox abierto no se limpia (tampoco la de Flathub)" '[ -f "$C/.cache/mozilla/firefox/perfil/cache2/b" ] && [ -f "$C/.var/app/org.mozilla.firefox/cache/c" ] && grep -q "navegador abierto" "$TMP/limpiar.txt"'
rm -rf "$TMP/proc/4242"
mkdir -p "$TMP/proc/4243"
printf '/usr/bin/bwrap\0--args\0flatpak\0run\0org.mozilla.firefox\0' > "$TMP/proc/4243/cmdline"
esp --revisar > "$TMP/revisar.txt"
es "Firefox de Flathub abierto también cuenta" 'grep -q "^navegadores	[0-9]*	persona	Cierra" "$TMP/revisar.txt"'
rm -rf "$TMP/proc/4243"
# Flatpak que no muestra su nombre en cmdline: se ve por XDG_RUNTIME_DIR.
mkdir -p "$TMP/run/.flatpak/1234"
printf '[Application]\nname=org.mozilla.firefox\nruntime=runtime/org.freedesktop.Platform\n' > "$TMP/run/.flatpak/1234/info"
es "Firefox de Flathub visto por .flatpak/*/info" 'XDG_RUNTIME_DIR="$TMP/run" esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
# Cerrado de golpe: la carpeta quedó, pero su proceso ya no está.
printf '{"child-pid": 4250}\n' > "$TMP/run/.flatpak/1234/bwrapinfo.json"
es "Flatpak cerrado de golpe no cuenta como abierto" '! XDG_RUNTIME_DIR="$TMP/run" esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
mkdir -p "$TMP/proc/4250"
es "Flatpak con su proceso vivo sí cuenta" 'XDG_RUNTIME_DIR="$TMP/run" esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
rm -rf "$TMP/proc/4250"
# Con ".ref" se mira el candado de Flatpak (como hace él), no el número de
# proceso, que otro programa puede haber recibido.
mkdir -p "$TMP/proc/4250"
: > "$TMP/run/.flatpak/1234/.ref"
es "Flatpak sin candado en .ref está cerrado aunque el número exista" '! XDG_RUNTIME_DIR="$TMP/run" esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
python3 -c 'import fcntl, sys, time; f = open(sys.argv[1], "rb"); fcntl.lockf(f, fcntl.LOCK_SH); time.sleep(8)' "$TMP/run/.flatpak/1234/.ref" &
tiene=$!
sleep 1
es "Flatpak con candado en .ref está abierto" 'XDG_RUNTIME_DIR="$TMP/run" esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
kill "$tiene" 2>/dev/null || true; wait "$tiene" 2>/dev/null || true
rm -rf "$TMP/proc/4250"
rm -rf "$TMP/run"
mkdir -p "$TMP/proc/4244"
printf '/usr/lib/librewolf/librewolf\0' > "$TMP/proc/4244/cmdline"
es "LibreWolf abierto también cuenta" 'esp --revisar | grep -q "^navegadores	[0-9]*	persona	Cierra"'
rm -rf "$TMP/proc/4244"

# 4. Limpiar lo de la persona.
rc=0
esp --limpiar registros > /dev/null 2>&1 || rc=$?
es "--limpiar no acepta lo del sistema" '[ "$rc" = 2 ] && [ -f "$S/var/log/messages.0" ]'
esp --limpiar papelera miniaturas navegadores > /dev/null
es "papelera vacía (la carpeta queda)" '[ -d "$C/.local/share/Trash/files" ] && [ -z "$(ls -A "$C/.local/share/Trash/files")" ] && [ -z "$(ls -A "$C/.local/share/Trash/info")" ]'
es "miniaturas vacías" '[ -z "$(ls -A "$C/.cache/thumbnails")" ]'
es "un enlace se borra a él, no a lo que apunta" '[ -f "$TMP/afuera/no-borrar" ]'
es "caché de los navegadores vacía" '[ ! -e "$C/.cache/mozilla/firefox" ] && [ ! -e "$C/.var/app/org.mozilla.firefox/cache/c" ]'
es "el perfil del navegador queda" '[ -f "$C/.mozilla/firefox/perfil/places.sqlite" ]'
es "los documentos quedan" '[ -f "$C/Documentos/carta.odt" ] && [ -f "$C/Videos/boda.mp4" ] && [ -f "$C/Descargas/lazaro.iso" ]'

# Con XDG_CACHE_HOME y XDG_DATA_HOME en otro lugar, se usan esos.
X="$TMP/xdg"
mb "$X/cache/thumbnails/x.png" 1
mb "$X/datos/Trash/files/y" 1
XDG_CACHE_HOME="$X/cache" XDG_DATA_HOME="$X/datos" esp --limpiar papelera miniaturas > /dev/null
es "respeta XDG_CACHE_HOME y XDG_DATA_HOME" '[ ! -e "$X/cache/thumbnails/x.png" ] && [ ! -e "$X/datos/Trash/files/y" ]'
# Lo que no se pudo borrar se avisa (no como administrador: root borra todo).
if [ "$(id -u)" != 0 ]; then
	mkdir -p "$C/.cache/thumbnails/fija"
	echo x > "$C/.cache/thumbnails/fija/z"
	chmod 555 "$C/.cache/thumbnails/fija"
	esp --limpiar miniaturas > "$TMP/fallas.txt"
	chmod 755 "$C/.cache/thumbnails/fija"
	es "lo que no se pudo borrar se avisa" 'grep -q "no se pudieron borrar" "$TMP/fallas.txt"'
	rm -rf "$C/.cache/thumbnails/fija"
fi

# 5. La parte de administrador.
if [ "$(id -u)" != 0 ]; then
	rc=0
	esp --raiz limpiar registros > /dev/null 2>&1 || rc=$?
	es "--raiz sin ser administrador se niega" '[ "$rc" = 1 ] && [ -f "$S/var/log/messages.0" ]'
fi
printf '#!/bin/sh\necho "$@" >> "%s/apk.txt"\n' "$TMP" > "$TMP/bin/apk"
chmod +x "$TMP/bin/apk"
raiz() { LAZARO_ESPACIO_PATH="$TMP/bin:/usr/bin:/bin" python3 "$PROG" --raiz "$@"; }
rc=0
raiz limpiar papelera > /dev/null 2>&1 || rc=$?
es "--raiz no limpia lo de la persona" '[ "$rc" = 2 ]'
rc=0
raiz limpiar registros /etc > /dev/null 2>&1 || rc=$?
es "--raiz rechaza lo que no está en la lista" '[ "$rc" = 2 ] && [ -f "$S/var/log/messages.0" ]'
rc=0
raiz --idioma 'es;rm' limpiar registros > /dev/null 2>&1 || rc=$?
es "--raiz con un idioma raro sigue en español y no rompe" '[ "$rc" = 0 ]'
es "registros rotados borrados" '[ ! -e "$S/var/log/messages.0" ] && [ ! -e "$S/var/log/rc.log.1.gz" ]'
es "registros activos y los .old del diagnóstico quedan" '[ -f "$S/var/log/messages" ] && [ -f "$S/var/log/lazaro-instalar.log" ] && [ -f "$S/var/log/lightdm/lightdm.log.old" ] && [ -f "$S/var/log/lightdm/x-0.log.old" ]'
es "el registro de Samba en uso (log.192.168.1.20) queda" '[ -f "$S/var/log/samba/log.192.168.1.20" ]'
es "queda escrito en el registro" 'grep -q "borrado .*messages.0" "$TMP/espacio.log"'
# Otro programa tiene el candado de apk: no se espera para siempre.
# Solo si se puede tomar el candado (si existe y es de otro, no se prueba).
if command -v flock > /dev/null 2>&1 && [ -w /run ] && { [ ! -e /run/lazaro-apk.lock ] || [ -w /run/lazaro-apk.lock ]; }; then
	flock /run/lazaro-apk.lock sleep 12 &
	sleep 1
	rc=0
	rm -f "$TMP/flatpak.txt"
	LAZARO_ESPACIO_ESPERA_CANDADO=3 raiz limpiar flatpak paquetes > "$TMP/candado.txt" 2>&1 || rc=$?
	es "con el candado ocupado se rinde" '[ "$rc" != 0 ] && ! grep -q "cache purge" "$TMP/apk.txt" 2>/dev/null && [ ! -s "$TMP/flatpak.txt" ]'
	es "el motivo llega a la ventana" 'grep -q "Otro programa de Lázaro" "$TMP/candado.txt"'
	# Cada espera vencida deja el aviso una vez: con una sola espera, uno.
	es "no espera dos veces (flatpak y paquetes)" '[ "$(grep -c "Otro programa de Lázaro" "$TMP/candado.txt")" = 1 ]'
	wait
fi
# Si apk no se puede correr no es "contraseña cancelada" (126/127 son de pkexec).
mkdir -p "$TMP/vacio"
rc=0
LAZARO_ESPACIO_PATH="$TMP/vacio" python3 "$PROG" --raiz limpiar paquetes > "$TMP/sin-apk.txt" 2>&1 || rc=$?
es "un error de apk no se confunde con la contraseña" '[ "$rc" != 0 ] && [ "$rc" != 126 ] && [ "$rc" != 127 ] && [ -s "$TMP/sin-apk.txt" ]'
raiz limpiar flatpak paquetes > "$TMP/raiz.txt" 2>&1
es "paquetes: apk cache purge (vacía lo que se midió)" 'grep -qx "cache purge" "$TMP/apk.txt"'
es "flatpak: solo lo que no se usa, del sistema" 'grep -qx "uninstall --system --unused -y --noninteractive" "$TMP/flatpak.txt"'
es "--raiz avisa cada paso" 'grep -q "^# " "$TMP/raiz.txt"'

# 6. Archivos grandes.
for i in $(seq 1 22); do mb "$C/Musica/tema$i.mp3" 1; done
esp --grandes > "$TMP/grandes.txt"
es "los más grandes primero" '[ "$(head -n 1 "$TMP/grandes.txt" | cut -f2)" = "$C/Videos/boda.mp4" ] && [ "$(sed -n 2p "$TMP/grandes.txt" | cut -f2)" = "$C/Descargas/lazaro.iso" ]'
es "a lo sumo 20" '[ "$(wc -l < "$TMP/grandes.txt")" = 20 ]'
es "sin carpetas ocultas" '! grep -q "/\.oculto/" "$TMP/grandes.txt"'

# 7. Uso del disco y aviso.
es "semáforo rojo (más del 95 %)" 'LAZARO_ESPACIO_USO=96 esp --uso | grep -q "	96%	rojo$"'
es "semáforo amarillo (más del 85 %)" 'LAZARO_ESPACIO_USO=90 esp --uso | grep -q "	amarillo$"'
es "semáforo verde" 'LAZARO_ESPACIO_USO=40 esp --uso | grep -q "	verde$"'
es "sin disco lleno no avisa" '! LAZARO_ESPACIO_USO=80 esp --aviso --sin-ventana > /dev/null'
# Al iniciar sesión, sin nada que avisar termina enseguida (no espera 40 s
# ni carga GTK; el "gi" falso hace como si GTK estuviera).
mkdir -p "$TMP/gi-falso/gi"
printf 'def require_version(*a):\n    pass\n' > "$TMP/gi-falso/gi/__init__.py"
es "sin nada que avisar no se queda esperando" 'LAZARO_ESPACIO_USO=80 LAZARO_ESPACIO_ESPERA=30 PYTHONPATH="$TMP/gi-falso" timeout 3 python3 "$PROG" --aviso'
es "con más del 90 % avisa" 'LAZARO_ESPACIO_USO=93 esp --aviso --sin-ventana > /dev/null'
mkdir -p "$C/.cache/lazaro"
date +%F > "$C/.cache/lazaro/espacio-aviso"
es "una vez al día" '! LAZARO_ESPACIO_USO=93 esp --aviso --sin-ventana > /dev/null'
echo 2000-01-01 > "$C/.cache/lazaro/espacio-aviso"
mkdir -p "$C/.config/lazaro"
: > "$C/.config/lazaro/espacio-sin-aviso"
es "\"No volver a avisar\" se respeta" '! LAZARO_ESPACIO_USO=99 esp --aviso --sin-ventana > /dev/null'

# 8. Tamaños en palabras.
tam() { LANG="$1" python3 -c 'import importlib.machinery as m, importlib.util as u, sys
cargador = m.SourceFileLoader("esp", sys.argv[1])
mod = u.module_from_spec(u.spec_from_loader("esp", cargador))
cargador.exec_module(mod)
print(mod.tamano(int(sys.argv[2])))' "$PROG" "$2"; }
es "1,5 GB en español" '[ "$(tam es_CO.UTF-8 1610612736)" = "1,5 GB" ]'
es "1.5 GB en inglés" '[ "$(tam en_US.UTF-8 1610612736)" = "1.5 GB" ]'
es "12 MB" '[ "$(tam es_CO.UTF-8 12582912)" = "12 MB" ]'

# 9. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas" 'grep -qw "lazaro-espacio" "$DIR/repo/herramientas.sh"'
es "menú y aviso con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-espacio|Exec=/usr/local/sbin/lazaro-espacio|" "$DIR/repo/herramientas.sh" && grep -c "s|^Exec=lazaro-espacio|Exec=/usr/local/sbin/lazaro-espacio|" "$DIR/live/usr/sbin/lazaro-instalar" | grep -qx 2 && grep -A3 "s|^Exec=lazaro-espacio|" "$DIR/repo/herramientas.sh" | grep -q "lazaro-espacio-aviso.desktop"'
es "el paquete lleva el menú y el aviso" 'grep -q "lazaro-espacio.desktop" "$DIR/repo/herramientas.sh" && grep -q "lazaro-espacio-aviso.desktop" "$DIR/repo/herramientas.sh"'
es "el instalador lo copia, con su aviso" 'grep -q "install -Dm755 /usr/sbin/lazaro-espacio" "$DIR/live/usr/sbin/lazaro-instalar" && grep -q "etc/xdg/autostart/lazaro-espacio.desktop" "$DIR/live/usr/sbin/lazaro-instalar"'
es "los equipos instalados reciben el aviso (instalar y actualizar el paquete)" \
	'grep -q "lazaro-espacio-aviso.desktop\" /etc/xdg/autostart/lazaro-espacio.desktop" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-install" && grep -q "lazaro-espacio-aviso.desktop\" /etc/xdg/autostart/lazaro-espacio.desktop" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-upgrade"'
es "menú: Liberar espacio" 'grep -qx "Name=Liberar espacio" "$DIR/live/usr/share/lazaro/lazaro-espacio.desktop" && grep -qx "Exec=lazaro-espacio" "$DIR/live/usr/share/lazaro/lazaro-espacio.desktop"'
es "aviso al iniciar sesión, fuera del menú" 'grep -qx "Exec=lazaro-espacio --aviso" "$DIR/live/usr/share/lazaro/lazaro-espacio-aviso.desktop" && grep -qx "NoDisplay=true" "$DIR/live/usr/share/lazaro/lazaro-espacio-aviso.desktop"'
es "botón de la Bienvenida, solo en el sistema instalado" 'grep -qx "Ejecutar=lazaro-espacio" "$DIR/live/usr/share/lazaro/bienvenida/funciones/31-espacio.conf" && grep -qx "Donde=instalado" "$DIR/live/usr/share/lazaro/bienvenida/funciones/31-espacio.conf"'
es "el diagnóstico junta su registro" 'grep -q "lazaro-espacio.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "capturas para el manual" 'grep -q "foto espacio " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
