#!/bin/sh
# Prueba las mejoras para equipos ya instalados sin tocar el equipo:
#   - lazaro-arreglos: corre cada arreglo una sola vez y en orden, anota
#     lo hecho, reintenta lo que falló y no corre nada en un sistema
#     recién instalado;
#   - lazaro-actualizar-raiz: repositorio, actualización y arreglos, en
#     ese orden, con programas falsos;
#   - los arreglos de verdad (live/usr/share/lazaro/arreglos): bien
#     escritos, y el de la tienda en un sistema de mentira;
#   - la ventana del Actualizador reconoce las mejoras aplicadas.
#
#   pruebas/arreglos.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-arreglos"
RAIZ_PROG="$DIR/live/usr/sbin/lazaro-actualizar-raiz"
REALES="$DIR/live/usr/share/lazaro/arreglos"
TMP="$(mktemp -d)"
[ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }
igual() { if [ "$2" = "$3" ]; then ok "$1"; else mal "$1: salió [$2], se esperaba [$3]"; fi; }

# --- lazaro-arreglos con arreglos de mentira --------------------------------
A="$TMP/arreglos"
mkdir -p "$A"
export LAZARO_ARREGLOS_DIR="$A" LAZARO_ARREGLOS_ESTADO="$TMP/estado/arreglos" \
	LAZARO_ARREGLOS_LOG="$TMP/arreglos.log" LAZARO_ARREGLOS_CANDADO="$TMP/candado"
arreglo() { # NOMBRE TÍTULO CUERPO
	printf '#!/bin/sh\n# Titulo: %s\necho "%s" >> "%s/corridos"\n%s\n' "$2" "$1" "$TMP" "$3" > "$A/$1.sh"
}
arreglo 002-segundo "Segundo arreglo" "exit 10"
arreglo 001-primero "Primer arreglo" "exit 0"
arreglo 003-tercero "Tercer arreglo" '[ -e "'"$TMP"'/hay-internet" ] || exit 1'
: > "$A/LEEME.md"
: > "$A/sin-numero.sh"

igual "al principio, todos pendientes" "$(sh "$PROG" --listar | cut -f1,2 | tr '\t\n' ' ;')" \
	"001-primero pendiente;002-segundo pendiente;003-tercero pendiente;"
igual "la lista trae el título" "$(sh "$PROG" --listar | sed -n 1p | cut -f3)" "Primer arreglo"

sh "$PROG" --aplicar > "$TMP/sal1.txt"
igual "corren en orden, y solo los que son arreglos" "$(tr '\n' ' ' < "$TMP/corridos")" "001-primero 002-segundo 003-tercero "
es "el aplicado se anuncia a la ventana" 'grep -qx "# Mejora aplicada: Primer arreglo" "$TMP/sal1.txt"'
es "el que no hacía falta no se anuncia" '! grep -q "Segundo" "$TMP/sal1.txt"'
es "el que falló no se anuncia como aplicado, y se avisa" '! grep -q "Tercer" "$TMP/sal1.txt" && grep -q "^# Quedaron 1 mejoras" "$TMP/sal1.txt"'
igual "queda anotado lo hecho y lo que no hizo falta" "$(sh "$PROG" --listar | cut -f1,2 | tr '\t\n' ' ;')" \
	"001-primero hecho;002-segundo sin-falta;003-tercero pendiente;"
es "el detalle queda en el registro" 'grep -q "003-tercero: Tercer arreglo" "$TMP/arreglos.log" && grep -q "no se pudo (código 1)" "$TMP/arreglos.log"'

: > "$TMP/corridos"
sh "$PROG" --aplicar > "$TMP/sal2.txt"
igual "la segunda vez solo se reintenta el que falló" "$(tr '\n' ' ' < "$TMP/corridos")" "003-tercero "
: > "$TMP/hay-internet"
: > "$TMP/corridos"
sh "$PROG" --aplicar > "$TMP/sal3.txt"
es "cuando ya puede, se aplica y se anuncia" 'grep -qx "# Mejora aplicada: Tercer arreglo" "$TMP/sal3.txt"'
: > "$TMP/corridos"
sh "$PROG" --aplicar > "$TMP/sal4.txt"
es "con todo hecho no corre nada ni dice nada" '[ ! -s "$TMP/corridos" ] && [ ! -s "$TMP/sal4.txt" ]'

# Un arreglo que hoy no aplica (11) no se anota ni cuenta como falla.
arreglo 007-despues "Para después" "exit 11"
: > "$TMP/corridos"
sh "$PROG" --aplicar > "$TMP/sal7.txt"
sh "$PROG" --aplicar >> "$TMP/sal7.txt"
es "el que hoy no aplica se vuelve a mirar cada vez, sin avisos" '[ "$(grep -c 007 "$TMP/corridos")" = 2 ] && [ ! -s "$TMP/sal7.txt" ] && sh "$PROG" --listar | grep -q "^007-despues	pendiente"'
rm "$A/007-despues.sh"
: > "$TMP/corridos"

# Un arreglo nuevo que llega con una actualización.
arreglo 004-nuevo "Arreglo que llegó después" "exit 0"
sh "$PROG" --aplicar > "$TMP/sal5.txt"
igual "un arreglo nuevo corre solo él" "$(tr '\n' ' ' < "$TMP/corridos")" "004-nuevo "

# Otro lazaro-arreglos trabajando: este no hace nada.
arreglo 005-otro "Otro" "exit 0"
mkdir "$TMP/candado"; echo $$ > "$TMP/candado/pid"
: > "$TMP/corridos"
sh "$PROG" --aplicar > /dev/null
es "con otro en curso no corre nada" '[ ! -s "$TMP/corridos" ]'
# Un candado que quedó de un apagón no estorba.
echo 999999 > "$TMP/candado/pid"
sh "$PROG" --aplicar > /dev/null
es "un candado viejo no estorba, y se quita al terminar" '[ "$(cat "$TMP/corridos")" = 005-otro ] && [ ! -e "$TMP/candado" ]'

# Un arreglo que se queda colgado se corta.
arreglo 006-colgado "Colgado" "sleep 30"
LAZARO_ARREGLOS_PLAZO=1 sh "$PROG" --aplicar > "$TMP/sal6.txt"
es "un arreglo colgado se corta y queda pendiente" 'sh "$PROG" --listar | grep -q "^006-colgado	pendiente"'
rm "$A/006-colgado.sh"

# Sistema recién instalado: todo anotado sin correr.
unset LAZARO_ARREGLOS_DIR LAZARO_ARREGLOS_ESTADO LAZARO_ARREGLOS_LOG
R="$TMP/raiz"
mkdir -p "$R/usr/share/lazaro"
cp -r "$A" "$R/usr/share/lazaro/arreglos"
: > "$TMP/corridos"
igual "--marcar con --raiz" "$(sh "$PROG" --marcar --raiz "$R")" "LAZARO-ARREGLOS-MARCADOS 5"
es "al instalar no corre ninguno y quedan anotados" '[ ! -s "$TMP/corridos" ] && [ "$(grep -c " instalacion " "$R/var/lib/lazaro/arreglos")" = 5 ]'
sh "$PROG" --marcar --raiz "$R" > /dev/null
es "marcar dos veces no repite" '[ "$(wc -l < "$R/var/lib/lazaro/arreglos")" = 5 ]'
# Con "# Instalacion: pendiente" el sistema nuevo también lo necesita: no se
# anota y corre en el primer arranque con internet.
printf '#!/bin/sh\n# Titulo: Del repositorio\n# Instalacion: pendiente\nexit 0\n' > "$R/usr/share/lazaro/arreglos/090-repositorio.sh"
igual "--marcar deja pendiente el que también es para sistemas nuevos" \
	"$(sh "$PROG" --marcar --raiz "$R") $(sh "$PROG" --listar --raiz "$R" | grep pendiente | cut -f1)" "LAZARO-ARREGLOS-MARCADOS 5 090-repositorio"
rc=0; sh "$PROG" --otra 2>/dev/null || rc=$?
igual "una orden desconocida se rechaza" "$rc" 2
unset LAZARO_ARREGLOS_CANDADO

# --- lazaro-actualizar-raiz -------------------------------------------------
B="$TMP/bin"
mkdir -p "$B"
falso() { # NOMBRE CÓDIGO [SALIDA]
	printf '#!/bin/sh\necho "%s $*" >> "%s/llamadas"\n[ -z "%s" ] || echo "%s"\nexit %s\n' "$1" "$TMP" "${3:-}" "${3:-}" "$2" > "$B/$1"
	chmod 755 "$B/$1"
}
actualizar() {
	: > "$TMP/llamadas"
	rc=0
	LAZARO_ACTUALIZAR_REPOSITORIO="$B/repositorio" LAZARO_ACTUALIZAR_SISTEMA="$B/sistema" \
		LAZARO_ACTUALIZAR_ARREGLOS="$B/arreglos" LAZARO_ACTUALIZAR_ALPINE="$TMP/alpine-release" \
		LAZARO_ACTUALIZAR_APK="$B/apk-act" LAZARO_ACTUALIZAR_NVIDIA="$B/nvidia" \
		LAZARO_ACTUALIZAR_RAIZ_NV="$TMP/raiz-nv" \
		LAZARO_ACTUALIZAR_CANDADOS="${LAZARO_ACTUALIZAR_CANDADOS:-$TMP/sin-candado}" sh "$RAIZ_PROG" "$@" > "$TMP/act.txt" 2>&1 || rc=$?
}
echo 3.24.2 > "$TMP/alpine-release"
falso repositorio 0
falso sistema 0 "# apk upgrade"
falso arreglos 0 "# Mejora aplicada: Una mejora"
actualizar
igual "repositorio, sistema y arreglos, en ese orden" "$(tr '\n' ';' < "$TMP/llamadas")" \
	"repositorio --sincronizar;sistema ;arreglos --aplicar;"
es "empieza con un paso para la ventana y termina bien" '[ "$rc" = 0 ] && [ "$(head -n 1 "$TMP/act.txt")" = "# Buscando las mejoras de Lázaro…" ]'
es "todas sus líneas llevan el prefijo de paso" '! grep -qv "^# " "$TMP/act.txt"'
actualizar --nueva-version
es "el cambio de versión de Alpine se pasa al actualizador" 'grep -qx "sistema --nueva-version" "$TMP/llamadas"'
falso repositorio 1
actualizar
es "sin repositorio (sin internet) se actualiza igual" '[ "$rc" = 0 ] && grep -q "^sistema" "$TMP/llamadas" && grep -q "^# No se pudo consultar" "$TMP/act.txt"'
falso repositorio 0
falso sistema 3
actualizar
es "si la actualización falla, se dice (y los arreglos se intentan)" '[ "$rc" = 3 ] && grep -q "^arreglos" "$TMP/llamadas"'
falso sistema 75
actualizar
es "con otra actualización en curso no se aplican arreglos" '[ "$rc" = 75 ] && ! grep -q "^arreglos" "$TMP/llamadas"'
# Release de Lázaro sin publicar (3): lo dice así, no como falta de internet.
falso sistema 0
falso repositorio 3
actualizar
es "Release sin publicar: lo dice y actualiza igual" '[ "$rc" = 0 ] && grep -q "^sistema" "$TMP/llamadas" && grep -q "^# Las mejoras de Lázaro para esta versión de Alpine todavía no están publicadas" "$TMP/act.txt" && ! grep -q "No se pudo consultar" "$TMP/act.txt"'
falso repositorio 0
# Otro programa con apk tomado (Espejo más rápido): se espera a que lo
# suelte y recién entonces se actualiza. El sistema falso anota si el
# candado estaba libre cuando le tocó.
if command -v flock >/dev/null 2>&1; then
	C="$TMP/apk-ocupado"
	: > "$C"
	printf '#!/bin/sh\nif flock -n "%s" true; then echo "sistema libre" >> "%s/llamadas"; else echo "sistema ocupado" >> "%s/llamadas"; fi\n' "$C" "$TMP" "$TMP" > "$B/sistema"
	chmod 755 "$B/sistema"
	tomar() { # SEGUNDOS: toma el candado y vuelve cuando ya lo tiene
		rm -f "$TMP/tomado"
		( flock 9; : > "$TMP/tomado"; exec sleep "$1" ) 9>"$C" &
		ocupa=$!
		k=0; until [ -e "$TMP/tomado" ] || [ "$k" -ge 100 ]; do sleep 0.1; k=$((k + 1)); done
	}
	tomar 3
	LAZARO_ACTUALIZAR_CANDADOS="$C" actualizar
	es "con apk ocupado, espera a que se libere y recién entonces actualiza" '[ "$rc" = 0 ] && grep -qx "# Esperando a que termine otra instalación…" "$TMP/act.txt" && grep -qx "sistema libre" "$TMP/llamadas"'
	wait "$ocupa"
	LAZARO_ACTUALIZAR_CANDADOS="$C" actualizar
	es "con apk libre, no espera y actualiza" '! grep -q "Esperando" "$TMP/act.txt" && grep -qx "sistema libre" "$TMP/llamadas"'
	tomar 30
	inicio=$(date +%s)
	LAZARO_ACTUALIZAR_CANDADOS="$C" LAZARO_ACTUALIZAR_ESPERA=5 actualizar
	tardo=$(( $(date +%s) - inicio ))
	es "si apk no se libera, espera el plazo y sigue" '[ "$rc" = 0 ] && [ "$tardo" -ge 4 ] && grep -qx "sistema ocupado" "$TMP/llamadas"'
	kill "$ocupa" 2>/dev/null; wait 2>/dev/null || true
	falso sistema 0
fi

# Salto de versión de Alpine: el repositorio de la versión nueva, después
# del salto y antes de los arreglos.
falso apk-act 0
printf '#!/bin/sh\necho "sistema $*" >> "%s/llamadas"\necho 3.25.0 > "%s/alpine-release"\n' "$TMP" "$TMP" > "$B/sistema"
actualizar --nueva-version
igual "al saltar de versión de Alpine, trae el repositorio nuevo e instala lo de ahí" "$(tr '\n' ';' < "$TMP/llamadas")" \
	"repositorio --sincronizar;sistema --nueva-version;repositorio --sincronizar;apk-act upgrade --no-interactive;arreglos --aplicar;"
es "lo dice en la ventana" 'grep -qx "# Trayendo lo de Lázaro para Alpine 3.25…" "$TMP/act.txt"'
# La Release de la versión nueva todavía no está: lo dice así.
echo 3.24.2 > "$TMP/alpine-release"
printf '#!/bin/sh\necho "repositorio $*" >> "%s/llamadas"\ngrep -q 3.25 "%s/alpine-release" && exit 3\nexit 0\n' "$TMP" "$TMP" > "$B/repositorio"
actualizar --nueva-version
es "al saltar de versión, sin Release publicada lo dice y no instala" 'grep -qx "# Las mejoras de Lázaro para Alpine 3.25 todavía no están publicadas; llegan en una próxima actualización." "$TMP/act.txt" && ! grep -q "No se pudo consultar" "$TMP/act.txt" && ! grep -q "^apk-act" "$TMP/llamadas"'
falso repositorio 0
falso sistema 0
actualizar
es "sin salto de versión, el repositorio una sola vez" '[ "$(grep -c "^repositorio" "$TMP/llamadas")" = 1 ] && ! grep -q "^apk-act" "$TMP/llamadas"'

# Con el sysroot de NVIDIA: sus parches de Debian, después del sistema y
# antes de los arreglos.
falso nvidia 0
mkdir -p "$TMP/raiz-nv/usr/bin"
: > "$TMP/raiz-nv/usr/bin/apt-get"; chmod 755 "$TMP/raiz-nv/usr/bin/apt-get"
actualizar
igual "con NVIDIA: parches del sysroot después del sistema y antes de los arreglos" "$(tr '\n' ';' < "$TMP/llamadas")" \
	"repositorio --sincronizar;sistema ;nvidia --parches;arreglos --aplicar;"
es "lo dice en la ventana" 'grep -qx "# Parches de seguridad del sistema de NVIDIA…" "$TMP/act.txt"'
falso nvidia 1
actualizar
es "si los parches de NVIDIA fallan, la actualización termina bien igual" '[ "$rc" = 0 ] && grep -q "^# No se pudieron aplicar los parches del sistema de NVIDIA" "$TMP/act.txt" && grep -q "^arreglos" "$TMP/llamadas"'
falso sistema 3
actualizar
es "si la actualización falla, no se tocan los parches de NVIDIA" '! grep -q "^nvidia" "$TMP/llamadas"'
falso sistema 0
rm -rf "$TMP/raiz-nv"
actualizar
es "sin sysroot de NVIDIA no se llama" '! grep -q "^nvidia" "$TMP/llamadas"'

# --- Los arreglos de verdad -------------------------------------------------
mal_escritos=""
anterior=""
for a in "$REALES"/*.sh; do
	b="$(basename "$a")"
	case "$b" in
		[0-9][0-9][0-9]-*.sh) ;;
		*) mal_escritos="$mal_escritos $b(nombre)"; continue ;;
	esac
	sh -n "$a" 2>/dev/null || mal_escritos="$mal_escritos $b(sintaxis)"
	[ -n "$(sed -n 's/^# Titulo: *//p' "$a")" ] || mal_escritos="$mal_escritos $b(sin-título)"
	[ "${b%%-*}" != "$anterior" ] || mal_escritos="$mal_escritos $b(número-repetido)"
	anterior="${b%%-*}"
done
igual "arreglos bien escritos (nombre, sintaxis, título, número único)" "$mal_escritos" ""
igual "lazaro-arreglos los ve todos" "$(sh "$PROG" --listar --raiz "$DIR/live" | wc -l)" "$(ls "$REALES"/*.sh | wc -l)"

# 001-tienda en un sistema de mentira, con apk y rc-update falsos.
T="$TMP/tienda"
mkdir -p "$T/lib/apk/db" "$T/etc/init.d" "$T/etc/runlevels/default"
cat > "$B/apk" <<EOF2
#!/bin/sh
echo "apk \$*" >> "$TMP/llamadas"
[ ! -e "$TMP/sin-internet" ] || exit 1
for p in "\$@"; do
	case "\$p" in
		apk-polkit-rs-openrc) : > "$T/etc/init.d/apk-polkit-server"; chmod 755 "$T/etc/init.d/apk-polkit-server"; echo "P:\$p" >> "$T/lib/apk/db/installed" ;;
		alpine-*) echo "P:\$p" >> "$T/lib/apk/db/installed" ;;
	esac
done
EOF2
cat > "$B/rc-update" <<EOF2
#!/bin/sh
echo "rc-update \$*" >> "$TMP/llamadas"
[ "\$1" = add ] && : > "$T/etc/runlevels/\$3/\$2"
exit 0
EOF2
falso rc-service 0
chmod 755 "$B/apk" "$B/rc-update"
tienda() { rc=0; : > "$TMP/llamadas"; PATH="$B:$PATH" LAZARO_ARREGLO_RAIZ="$T" sh "$REALES/001-tienda.sh" > /dev/null 2>&1 || rc=$?; }
: > "$T/lib/apk/db/installed"
tienda
es "tienda: sin tienda instalada no hace nada, y se vuelve a mirar después" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
echo "P:gnome-software" > "$T/lib/apk/db/installed"
: > "$TMP/sin-internet"
tienda
es "tienda: sin internet queda pendiente" '[ "$rc" != 0 ] && [ "$rc" != 10 ] && [ ! -e "$T/etc/periodic/hourly/alpine-tienda-catalogo" ]'
rm "$TMP/sin-internet"
# Sin poder escribir la tarea (disco lleno, solo lectura): pendiente. Como
# root los permisos no frenan, así que ahí no se prueba.
if [ "$(id -u)" != 0 ]; then
	chmod 555 "$T/etc"
	tienda
	chmod 755 "$T/etc"
	es "tienda: si no se puede escribir la tarea, queda pendiente" '[ "$rc" = 1 ] && [ ! -e "$T/etc/periodic" ]'
fi
tienda
es "tienda: activa el servicio y pone la tarea del catálogo" '[ "$rc" = 0 ] && [ -e "$T/etc/runlevels/default/apk-polkit-server" ] && [ -x "$T/etc/periodic/hourly/alpine-tienda-catalogo" ] && grep -qx "P:alpine-appstream-downloader" "$T/lib/apk/db/installed" && [ -e "$T/etc/runlevels/default/crond" ]'
es "tienda: la tarea tiene buena sintaxis" 'sh -n "$T/etc/periodic/hourly/alpine-tienda-catalogo"'
tienda
es "tienda: ya arreglada, no hace falta" '[ "$rc" = 10 ] && [ ! -s "$TMP/llamadas" ]'
printf 'P:discover\nP:alpine-appstream-downloader\n' > "$T/lib/apk/db/installed"
rm -rf "$T/etc/periodic" "$T/etc/runlevels/default/apk-polkit-server"
tienda
es "tienda: con Discover solo hace falta el catálogo" '[ "$rc" = 0 ] && [ -x "$T/etc/periodic/hourly/alpine-tienda-catalogo" ] && ! grep -q polkit "$TMP/llamadas"'

# 002-capturas-icewm en un sistema de mentira, con apk falso.
C="$TMP/capturas"
mkdir -p "$C/lib/apk/db" "$C/etc/icewm" "$C/usr/local/libexec/icewm-lxde"
cat > "$B/apk" <<EOF2
#!/bin/sh
echo "apk \$*" >> "$TMP/llamadas"
[ ! -e "$TMP/sin-internet" ] || exit 1
for p in "\$@"; do
	case "\$p" in -*) ;; *) echo "P:\$p" >> "$C/lib/apk/db/installed" ;; esac
done
EOF2
chmod 755 "$B/apk"
capturas() { rc=0; : > "$TMP/llamadas"; PATH="$B:$PATH" LAZARO_ARREGLO_RAIZ="$C" sh "$REALES/002-capturas-icewm.sh" > /dev/null 2>&1 || rc=$?; }
echo "P:icewm" > "$C/lib/apk/db/installed"
capturas
es "capturas: sin la sesión de IceWM del script no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
cat > "$C/etc/icewm/keys" <<'EOF2'
# Generado por desktop-postinstall.sh
key "XF86AudioMute"         pactl set-sink-mute @DEFAULT_SINK@ toggle
key "Print"                 /usr/local/libexec/icewm-lxde/captura
key "Super+e"               pcmanfm
EOF2
printf '#!/bin/sh\nexec scrot x.png\n' > "$C/usr/local/libexec/icewm-lxde/captura"
: > "$TMP/sin-internet"
capturas
es "capturas: sin internet queda pendiente y no toca las teclas" '[ "$rc" = 1 ] && ! grep -q "captura --area" "$C/etc/icewm/keys"'
rm "$TMP/sin-internet"
capturas
es "capturas: instala el programa y pone las tres teclas" '[ "$rc" = 0 ] && grep -qx "P:gnome-screenshot" "$C/lib/apk/db/installed" && [ "$(grep -c "Print\"" "$C/etc/icewm/keys")" = 3 ] && grep -q "captura --window" "$C/etc/icewm/keys"'
es "capturas: el resto de las teclas queda igual" 'grep -q "^key \"Super+e\"" "$C/etc/icewm/keys" && grep -q XF86AudioMute "$C/etc/icewm/keys"'
es "capturas: el ayudante abre la ventana y tiene buena sintaxis" 'grep -q gnome-screenshot "$C/usr/local/libexec/icewm-lxde/captura" && [ -x "$C/usr/local/libexec/icewm-lxde/captura" ] && sh -n "$C/usr/local/libexec/icewm-lxde/captura"'
capturas
es "capturas: ya arreglado, no hace falta" '[ "$rc" = 10 ] && [ ! -s "$TMP/llamadas" ]'

# 003-boton-escritorio-icewm en un sistema de mentira.
E="$TMP/boton"
mkdir -p "$E"
boton() { rc=0; LAZARO_ARREGLO_RAIZ="$E" sh "$REALES/003-boton-escritorio-icewm.sh" > /dev/null 2>&1 || rc=$?; }
boton
es "botón escritorio: sin el tema moderno no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$E/etc" ]'
mkdir -p "$E/etc/icewm/themes/moderno"
: > "$E/etc/icewm/themes/moderno/default.theme"
boton
es "botón escritorio: dibuja el icono de 24x24" '[ "$rc" = 0 ] && head -n 1 "$E/etc/icewm/themes/moderno/taskbar/desktop.xpm" | grep -q XPM && [ "$(grep -c "^\"[ .#]\{24\}\"" "$E/etc/icewm/themes/moderno/taskbar/desktop.xpm")" = 24 ]'
boton
es "botón escritorio: ya puesto, no hace falta" '[ "$rc" = 10 ]'

# 004-orden-polkit en un sistema de mentira.
P="$TMP/polkit"
mkdir -p "$P"
polkit_orden() { rc=0; LAZARO_ARREGLO_RAIZ="$P" sh "$REALES/004-orden-polkit.sh" > /dev/null 2>&1 || rc=$?; }
polkit_orden
es "orden de polkit: sin polkit no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$P/etc/conf.d" ]'
mkdir -p "$P/etc/init.d" "$P/etc/conf.d"
: > "$P/etc/init.d/polkit"
echo 'modemmanager_opts="--debug"' > "$P/etc/conf.d/modemmanager"
polkit_orden
es "orden de polkit: polkit antes que NetworkManager y fwupd, ModemManager antes que NetworkManager" '[ "$rc" = 0 ] && grep -qx "rc_before=\"networkmanager fwupd\"" "$P/etc/conf.d/polkit" && grep -qx "rc_before=\"networkmanager\"" "$P/etc/conf.d/modemmanager"'
es "orden de polkit: lo que ya había en conf.d se queda" 'grep -qx "modemmanager_opts=\"--debug\"" "$P/etc/conf.d/modemmanager"'
polkit_orden
es "orden de polkit: ya puesto, no hace falta ni repite líneas" '[ "$rc" = 10 ] && [ "$(grep -c rc_before "$P/etc/conf.d/polkit")" = 1 ]'
echo 'rc_before="cupsd"' > "$P/etc/conf.d/polkit"
polkit_orden
es "orden de polkit: a un orden propio le suma lo que falta" '[ "$rc" = 0 ] && [ "$(sed -n "s/^rc_before=//p" "$P/etc/conf.d/polkit" | tail -n 1)" = "\"cupsd networkmanager fwupd\"" ]'
polkit_orden
es "orden de polkit: completo, no hace falta" '[ "$rc" = 10 ]'

# 014-polkit-pantallas en un sistema de mentira.
P="$TMP/polkit-pantallas"
mkdir -p "$P/etc/init.d"
pantallas() { rc=0; LAZARO_ARREGLO_RAIZ="$P" sh "$REALES/014-polkit-pantallas.sh" > /dev/null 2>&1 || rc=$?; }
ultimo_orden() { sed -n 's/^rc_before="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$P/etc/conf.d/polkit" | tail -n 1; }
rm -rf "$P/etc/init.d/polkit"
pantallas
es "polkit y pantallas: sin polkit no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$P/etc/conf.d" ]'
: > "$P/etc/init.d/polkit"
pantallas
es "polkit y pantallas: polkit antes que gdm, sddm, lightdm y greetd" '[ "$rc" = 0 ] && [ "$(ultimo_orden)" = "gdm sddm lightdm greetd" ]'
pantallas
es "polkit y pantallas: ya puesto, no hace falta ni repite líneas" '[ "$rc" = 10 ] && [ "$(grep -c rc_before "$P/etc/conf.d/polkit")" = 1 ]'
# Un equipo instalado con 3.24: ya tiene lo de 004 (o lo de la ISO).
printf '# Lázaro: ...\nrc_before="networkmanager fwupd"\n' > "$P/etc/conf.d/polkit"
pantallas
es "polkit y pantallas: a lo que puso 004 le suma las pantallas" '[ "$rc" = 0 ] && [ "$(ultimo_orden)" = "networkmanager fwupd gdm sddm lightdm greetd" ]'
LAZARO_ARREGLO_RAIZ="$P" sh "$REALES/004-orden-polkit.sh" > /dev/null 2>&1
es "polkit y pantallas: 004 después no quita las pantallas" '[ "$(ultimo_orden)" = "networkmanager fwupd gdm sddm lightdm greetd" ]'

# 017-polkit-reemplaza en un sistema de mentira.
P="$TMP/polkit-reemplaza"
mkdir -p "$P/etc/init.d"
reemplaza() { rc=0; LAZARO_ARREGLO_RAIZ="$P" sh "$REALES/017-polkit-reemplaza.sh" > /dev/null 2>&1 || rc=$?; }
ultimas_opts() { ( POLKIT_OPTS=""; . "$P/etc/conf.d/polkit"; echo "$POLKIT_OPTS" ); }
reemplaza
es "polkit reemplaza: sin polkit no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$P/etc/conf.d" ]'
: > "$P/etc/init.d/polkit"
mkdir -p "$P/etc/conf.d"
printf '# Lázaro: ...\nrc_before="networkmanager fwupd gdm sddm lightdm greetd"\n' > "$P/etc/conf.d/polkit"
reemplaza
es "polkit reemplaza: sin opciones, las de Alpine con --replace" '[ "$rc" = 0 ] && [ "$(ultimas_opts)" = "--no-debug --replace" ]'
es "polkit reemplaza: el orden de arranque se queda" 'grep -qx "rc_before=\"networkmanager fwupd gdm sddm lightdm greetd\"" "$P/etc/conf.d/polkit"'
reemplaza
es "polkit reemplaza: ya puesto, no hace falta ni repite líneas" '[ "$rc" = 10 ] && [ "$(grep -c POLKIT_OPTS "$P/etc/conf.d/polkit")" = 1 ]'
echo 'POLKIT_OPTS="--log-level=info"' > "$P/etc/conf.d/polkit"
reemplaza
es "polkit reemplaza: a opciones propias les suma --replace" '[ "$rc" = 0 ] && [ "$(ultimas_opts)" = "--log-level=info --replace" ]'
echo "POLKIT_OPTS='--no-debug --log-level=info'" > "$P/etc/conf.d/polkit"
reemplaza
es "polkit reemplaza: con comillas simples también" '[ "$rc" = 0 ] && [ "$(ultimas_opts)" = "--no-debug --log-level=info --replace" ]'
# La orden de lazaro-instalar que escribe /etc/conf.d/polkit, corrida
# de verdad sobre un destino de mentira.
ovl="$TMP/polkit-instalar"
mkdir -p "$ovl/etc/conf.d"
awk '/printf .*polkit arranca antes/ { d = 1 } d { print } d && /> "\$ovl\/etc\/conf\.d\/[a-z]*"$/ { exit }' \
	"$DIR/live/usr/sbin/lazaro-instalar" > "$TMP/polkit-instalar.sh"
( . "$TMP/polkit-instalar.sh" )
igual "polkit reemplaza: lo mismo que pone lazaro-instalar" \
	"$( ( POLKIT_OPTS=""; . "$ovl/etc/conf.d/polkit"; echo "$POLKIT_OPTS" ) 2>&1)" "--no-debug --replace"

# 018-lightdm-nvidia-xorg en un sistema de mentira.
L="$TMP/lightdm-nv"
mkdir -p "$L/etc/lightdm/lightdm.conf.d" "$L/usr/libexec/lazaro"
lightdm_nv() { rc=0; LAZARO_ARREGLO_RAIZ="$L" sh "$REALES/018-lightdm-nvidia-xorg.sh" > /dev/null 2>&1 || rc=$?; }
lightdm_nv
es "LightDM y NVIDIA: sin NVIDIA activado no hace nada" '[ "$rc" = 10 ] && [ ! -e "$L/usr/libexec/lazaro/nvidia-xorg" ]'
printf '[Seat:*]\nxserver-command=/usr/libexec/lazaro/nvidia-raiz xorg\ndisplay-setup-script=/usr/libexec/lazaro/nvidia-raiz listo\n' \
	> "$L/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf"
lightdm_nv
es "LightDM y NVIDIA: pasa a nvidia-xorg y deja el enlace" '[ "$rc" = 0 ] &&
	grep -qx "xserver-command=/usr/libexec/lazaro/nvidia-xorg" "$L/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf" &&
	grep -qx "display-setup-script=/usr/libexec/lazaro/nvidia-raiz listo" "$L/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf" &&
	[ "$(readlink "$L/usr/libexec/lazaro/nvidia-xorg")" = nvidia-raiz ]'
es "LightDM y NVIDIA: igual a la de una instalación nueva" '[ "$(grep -v "^#" "$L/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf")" = "$(grep -v "^#" "$DIR/live/usr/share/lazaro/nvidia/60-lazaro-nvidia.conf")" ]'
lightdm_nv
es "LightDM y NVIDIA: dos veces, nada que hacer" '[ "$rc" = 10 ]'
# grep que no puede leer el archivo (sale con 2, como con un error de E/S).
mkdir -p "$TMP/grep-roto"
printf '#!/bin/sh\necho "grep: error de lectura" >&2\nexit 2\n' > "$TMP/grep-roto/grep"
chmod +x "$TMP/grep-roto/grep"
rm -f "$L/usr/libexec/lazaro/nvidia-xorg"
printf '[Seat:*]\nxserver-command=/usr/libexec/lazaro/nvidia-raiz xorg\n' > "$L/etc/lightdm/lightdm.conf.d/60-lazaro-nvidia.conf"
rc=0; PATH="$TMP/grep-roto:$PATH" LAZARO_ARREGLO_RAIZ="$L" sh "$REALES/018-lightdm-nvidia-xorg.sh" > /dev/null 2>&1 || rc=$?
es "LightDM y NVIDIA: si no se puede leer, se reintenta" '[ "$rc" = 1 ] && [ ! -e "$L/usr/libexec/lazaro/nvidia-xorg" ]'

# 019-btop-nvidia en un sistema de mentira.
BN="$TMP/btop-nv"
BML=/opt/lazaro-nvidia/raiz/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1
mkdir -p "$BN/opt/lazaro-nvidia/raiz/usr/lib/x86_64-linux-gnu"
: > "$BN/opt/lazaro-nvidia/raiz/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.470.256.02"
ln -s libnvidia-ml.so.470.256.02 "$BN$BML"
btop_nv() { rc=0; LAZARO_ARREGLO_RAIZ="$BN" sh "$REALES/019-btop-nvidia.sh" > /dev/null 2>&1 || rc=$?; }
btop_nv
es "btop y NVIDIA: sin NVIDIA activado no hace nada" '[ "$rc" = 10 ] && [ ! -e "$BN/usr/local/lib" ]'
mkdir -p "$BN/etc/modprobe.d"
echo "blacklist nouveau" > "$BN/etc/modprobe.d/lazaro-nvidia.conf"
btop_nv
es "btop y NVIDIA: enlaza libnvidia-ml con los dos nombres" '[ "$rc" = 0 ] &&
	[ "$(readlink "$BN/usr/local/lib/libnvidia-ml.so.1")" = "$BML" ] &&
	[ "$(readlink "$BN/usr/local/lib/libnvidia-ml.so")" = "$BML" ]'
btop_nv
es "btop y NVIDIA: dos veces, nada que hacer" '[ "$rc" = 10 ]'
# Igual que lazaro-nvidia --activar en una instalación nueva.
BI="$TMP/btop-nv-instalado"
mkdir -p "$BI/opt/lazaro-nvidia"
cp -a "$BN/opt/lazaro-nvidia/raiz" "$BI/opt/lazaro-nvidia/"
mkdir -p "$BI/opt/lazaro-nvidia/raiz/usr/bin" "$BI/opt/lazaro-nvidia/raiz/etc"
: > "$BI/opt/lazaro-nvidia/raiz/usr/bin/Xorg"; chmod +x "$BI/opt/lazaro-nvidia/raiz/usr/bin/Xorg"
echo VERSION=470.256.02 > "$BI/opt/lazaro-nvidia/raiz/etc/lazaro-nvidia"
LAZARO_DESTINO="$BI" sh "$DIR/live/usr/sbin/lazaro-nvidia" --activar > /dev/null 2>&1
es "btop y NVIDIA: lo mismo que pone lazaro-nvidia --activar" '[ "$(readlink "$BI/usr/local/lib/libnvidia-ml.so")" = "$(readlink "$BN/usr/local/lib/libnvidia-ml.so")" ] &&
	[ "$(readlink "$BI/usr/local/lib/libnvidia-ml.so.1")" = "$(readlink "$BN/usr/local/lib/libnvidia-ml.so.1")" ]'
# Uno de la persona no se toca.
rm -f "$BN/usr/local/lib/libnvidia-ml.so"
echo propio > "$BN/usr/local/lib/libnvidia-ml.so"
btop_nv
es "btop y NVIDIA: deja un libnvidia-ml.so de la persona" '[ "$rc" = 10 ] && grep -q propio "$BN/usr/local/lib/libnvidia-ml.so"'
# Un find que falla (sale con 1 sin decir nada): se vuelve a intentar.
mkdir -p "$TMP/find-roto"
printf '#!/bin/sh\necho "find: error de lectura" >&2\nexit 1\n' > "$TMP/find-roto/find"
chmod +x "$TMP/find-roto/find"
rm -f "$BN/usr/local/lib/libnvidia-ml.so" "$BN/usr/local/lib/libnvidia-ml.so.1"
rc=0; PATH="$TMP/find-roto:$PATH" LAZARO_ARREGLO_RAIZ="$BN" sh "$REALES/019-btop-nvidia.sh" > /dev/null 2>&1 || rc=$?
es "btop y NVIDIA: si no se puede buscar la biblioteca, se reintenta" '[ "$rc" = 1 ] && [ ! -e "$BN/usr/local/lib/libnvidia-ml.so.1" ]'

# 015-persistenced-sin-root en un sistema de mentira.
NP="$TMP/persistenced"
mkdir -p "$NP/etc/init.d" "$NP/usr/share/lazaro/nvidia"
persistenced() { rc=0; LAZARO_ARREGLO_RAIZ="$NP" sh "$REALES/015-persistenced-sin-root.sh" > /dev/null 2>&1 || rc=$?; }
persistenced
es "persistenced: sin NVIDIA activado no hace falta" '[ "$rc" = 10 ]'
echo "viejo, como root" > "$NP/etc/init.d/nvidia-persistenced"
persistenced
es "persistenced: sin el servicio nuevo en el paquete, se vuelve a mirar" '[ "$rc" = 11 ] && grep -q viejo "$NP/etc/init.d/nvidia-persistenced"'
cp "$DIR/live/usr/share/lazaro/nvidia/nvidia-persistenced.initd" "$NP/usr/share/lazaro/nvidia/"
persistenced
es "persistenced: pone el servicio nuevo (--user)" '[ "$rc" = 0 ] && [ -x "$NP/etc/init.d/nvidia-persistenced" ] && grep -q -- "--user nvidia-persistenced" "$NP/etc/init.d/nvidia-persistenced"'
persistenced
es "persistenced: ya puesto, no hace falta" '[ "$rc" = 10 ]'

# 020-nvidia-motivo en un sistema de mentira.
NM="$TMP/nvidia-motivo"
mkdir -p "$NM/etc/init.d" "$NM/usr/share/lazaro/nvidia"
nvmotivo() { rc=0; LAZARO_ARREGLO_RAIZ="$NM" sh "$REALES/020-nvidia-motivo.sh" > /dev/null 2>&1 || rc=$?; }
nvmotivo
es "nvidia-motivo: sin NVIDIA activado no hace falta" '[ "$rc" = 10 ]'
echo "viejo" > "$NM/etc/init.d/lazaro-nvidia"
nvmotivo
es "nvidia-motivo: sin el servicio nuevo en el paquete, se vuelve a mirar" '[ "$rc" = 11 ] && grep -q viejo "$NM/etc/init.d/lazaro-nvidia"'
cp "$DIR/live/usr/share/lazaro/nvidia/lazaro-nvidia.initd" "$NM/usr/share/lazaro/nvidia/"
nvmotivo
es "nvidia-motivo: pone el servicio nuevo (AUTO=1)" '[ "$rc" = 0 ] && [ -x "$NM/etc/init.d/lazaro-nvidia" ] && grep -q "LAZARO_NVIDIA_AUTO=1" "$NM/etc/init.d/lazaro-nvidia"'
nvmotivo
es "nvidia-motivo: ya puesto, no hace falta" '[ "$rc" = 10 ]'

# 016-sddm-consola en un sistema de mentira.
SC="$TMP/sddm-consola"
mkdir -p "$SC/usr/bin" "$SC/usr/share/lazaro"
sddmconsola() { rc=0; LAZARO_ARREGLO_RAIZ="$SC" sh "$REALES/016-sddm-consola.sh" > /dev/null 2>&1 || rc=$?; }
sddmconsola
es "sddm-consola: sin SDDM no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$SC/etc" ]'
: > "$SC/usr/bin/sddm"
sddmconsola
es "sddm-consola: sin el programa (lazaro-herramientas) espera a la próxima" '[ "$rc" = 1 ] && [ ! -e "$SC/etc" ]'
install -m755 "$DIR/live/usr/share/lazaro/sddm-consola" "$SC/usr/share/lazaro/sddm-consola"
sddmconsola
es "sddm-consola: SDDM lo corre al cerrar su Xorg" '[ "$rc" = 0 ] && grep -qx "DisplayStopCommand=/usr/share/lazaro/sddm-consola" "$SC/etc/sddm.conf.d/40-lazaro-consola.conf"'
sddmconsola
es "sddm-consola: ya puesto, no hace falta" '[ "$rc" = 10 ]'
# Lo mismo que escribe lazaro-instalar (paso_sddm_consola).
instalado="$(sed -n '/^paso_sddm_consola()/,/^}/p' "$DIR/live/usr/sbin/lazaro-instalar" | sed -n '/<<-EOF$/,/^	EOF$/p' | sed '1d;$d' | sed 's/^		//')"
igual "sddm-consola: el arreglo escribe lo mismo que lazaro-instalar" "$(cat "$SC/etc/sddm.conf.d/40-lazaro-consola.conf")" "$instalado"
# Sin escribir nada junto al programa: en Docker el repositorio es de solo lectura.
es "sddm-consola: el programa compila" 'python3 -c "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], \"exec\")" "$DIR/live/usr/share/lazaro/sddm-consola"'
es "sddm-consola: va en lazaro-herramientas, ejecutable" 'grep -q "^install -Dm755 \"\$L/usr/share/lazaro/sddm-consola\" \"\$A/usr/share/lazaro/sddm-consola\"$" "$DIR/repo/herramientas.sh"'
# Un archivo con lo mismo pero fuera de [X11] se reescribe.
printf '[General]\nDisplayStopCommand=/usr/share/lazaro/sddm-consola\n' > "$SC/etc/sddm.conf.d/40-lazaro-consola.conf"
sddmconsola
es "sddm-consola: si el archivo no está igual, lo deja bien" '[ "$rc" = 0 ] && [ "$(cat "$SC/etc/sddm.conf.d/40-lazaro-consola.conf")" = "$instalado" ]'

# --- Regla: cada versión de Alpine con sus arreglos ---------------------------
# Lo que la instalación de una ISO nueva hace distinto tiene que llegar
# también a los equipos ya instalados (que saltan de versión de Alpine
# con "Actualizar el sistema"). Ver arreglos/LEEME.md.
rama_iso="$(sed -n 's/^ALPINE_BRANCH="\${ALPINE_BRANCH:-\(.*\)}"$/\1/p' "$DIR/config.env")"
VA="$REALES/VERSIONES-ALPINE"
linea="$(grep -v '^#' "$VA" 2>/dev/null | awk -v r="$rama_iso" '$1 == r')"
es "regla: VERSIONES-ALPINE dice qué arreglos acompañan a Alpine $rama_iso (config.env)" '[ -n "$rama_iso" ] && [ -n "$linea" ]'
faltan_va=""
for a in $(grep -v '^#' "$VA" 2>/dev/null | awk '{ for (i = 2; i <= NF; i++) if ($i != "-") print $i }'); do
	[ -e "$REALES/$a.sh" ] || faltan_va="$faltan_va $a"
done
igual "regla: los arreglos de VERSIONES-ALPINE existen" "$faltan_va" ""
igual "regla: lazaro-repositorio, sin datos, usa la versión de config.env" \
	"$(sed -n 's/^	echo "\${v:-\${iso:-\(v[0-9.]*\)}}"$/\1/p' "$DIR/live/usr/sbin/lazaro-repositorio")" "$rama_iso"
# Cada orden de arranque (rc_before) que pone lazaro-instalar lo ponen
# también los arreglos, en un equipo instalado antes.
O="$TMP/orden-regla"
mkdir -p "$O/etc/init.d"
sin_arreglo=""
for s in $(grep -o 'conf\.d/[a-z0-9_-]*"' "$DIR/live/usr/sbin/lazaro-instalar" | sed 's|conf\.d/||; s|"||' | sort -u); do
	: > "$O/etc/init.d/$s"
done
for a in "$REALES"/*.sh; do
	grep -q rc_before "$a" || continue
	LAZARO_ARREGLO_RAIZ="$O" sh "$a" > /dev/null 2>&1 || true
done
for s in $(grep -o 'conf\.d/[a-z0-9_-]*"' "$DIR/live/usr/sbin/lazaro-instalar" | sed 's|conf\.d/||; s|"||' | sort -u); do
	quiere="$(grep -B3 "conf\.d/$s\"" "$DIR/live/usr/sbin/lazaro-instalar" | sed -n "s/.*'rc_before=\"\([^\"]*\)\"'.*/\1/p" | tail -n 1)"
	tiene="$(sed -n 's/^rc_before="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$O/etc/conf.d/$s" 2>/dev/null | tail -n 1)"
	for nom in $quiere; do
		case " $tiene " in *" $nom "*) ;; *) sin_arreglo="$sin_arreglo $s:$nom" ;; esac
	done
done
igual "regla: el orden de arranque de la instalación llega con arreglos a los equipos ya instalados" "$sin_arreglo" ""

# 005-reintentos-flathub en un sistema de mentira.
F="$TMP/flathub"
mkdir -p "$F/etc/local.d" "$F/etc/runlevels/default"
flathub() { rc=0; LAZARO_ARREGLO_RAIZ="$F" sh "$REALES/005-reintentos-flathub.sh" > /dev/null 2>&1 || rc=$?; }
flathub
es "reintentos de Flathub: sin pendientes no hace falta" '[ "$rc" = 10 ] && [ ! -e "$F/etc/local.d/flatpak-pendientes.start" ]'
echo org.onlyoffice.desktopeditors > "$F/etc/flatpak-pendientes"
printf '#!/bin/sh\n# version vieja\n' > "$F/etc/local.d/flatpak-pendientes.start"
flathub
es "reintentos de Flathub: cambia el reintento viejo por el paciente" '[ "$rc" = 0 ] && grep -q "Paciente con la red" "$F/etc/local.d/flatpak-pendientes.start" && [ -x "$F/etc/local.d/flatpak-pendientes.start" ] && sh -n "$F/etc/local.d/flatpak-pendientes.start" && [ -L "$F/etc/runlevels/default/local" ]'
es "reintentos de Flathub: la lista de pendientes queda igual" 'grep -qx org.onlyoffice.desktopeditors "$F/etc/flatpak-pendientes"'
flathub
es "reintentos de Flathub: ya cambiado, no hace falta" '[ "$rc" = 10 ]'

# 006-editor-y-carpetas en un sistema de mentira, con apk falso.
E="$TMP/editor"
mkdir -p "$E/lib/apk/db"
cat > "$B/apk" <<EOF2
#!/bin/sh
echo "apk \$*" >> "$TMP/llamadas"
[ ! -e "$TMP/sin-internet" ] || exit 1
for p in "\$@"; do
	case "\$p" in -*) ;; *) echo "P:\$p" >> "$E/lib/apk/db/installed" ;; esac
done
EOF2
chmod 755 "$B/apk"
editor() { rc=0; : > "$TMP/llamadas"; PATH="$B:$PATH" LAZARO_ARREGLO_RAIZ="$E" sh "$REALES/006-editor-y-carpetas.sh" > /dev/null 2>&1 || rc=$?; }
: > "$E/lib/apk/db/installed"
editor
es "editor: sin escritorio no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
printf 'P:xorg-server\nP:lxqt-desktop\n' > "$E/lib/apk/db/installed"
: > "$TMP/sin-internet"
editor
es "editor: sin internet queda pendiente" '[ "$rc" = 1 ]'
rm "$TMP/sin-internet"
editor
es "editor: LXQt recibe Mousepad y xdg-utils" '[ "$rc" = 0 ] && grep -qx "P:mousepad" "$E/lib/apk/db/installed" && grep -qx "P:xdg-utils" "$E/lib/apk/db/installed" && ! grep -q featherpad "$TMP/llamadas"'
editor
es "editor: ya está, no hace falta" '[ "$rc" = 10 ] && [ ! -s "$TMP/llamadas" ]'
printf 'P:sway\nP:xdg-utils\n' > "$E/lib/apk/db/installed"
editor
es "editor: Sway recibe Mousepad" '[ "$rc" = 0 ] && grep -qx "P:mousepad" "$E/lib/apk/db/installed" && ! grep -q featherpad "$TMP/llamadas"'

# 007-tienda-sin-cuelgues sobre la tarea que dejó 001-tienda arriba.
sincuelgue() { rc=0; LAZARO_ARREGLO_RAIZ="$T" sh "$REALES/007-tienda-sin-cuelgues.sh" > /dev/null 2>&1 || rc=$?; }
TC="$T/etc/periodic/hourly/alpine-tienda-catalogo"
sincuelgue
es "sin cuelgues: cambia la descarga por la que tiene tiempo límite" '[ "$rc" = 0 ] && grep -q "timeout=60" "$TC" && ! grep -q "timeout 600 alpine-appstream-downloader" "$TC" && [ -x "$TC" ] && sh -n "$TC"'
es "sin cuelgues: el resto de la tarea queda igual" 'grep -q "touch \"\$marca\"" "$TC" && grep -q "Catalogo descargado" "$TC"'
sincuelgue
es "sin cuelgues: ya cambiada, no hace falta" '[ "$rc" = 10 ]'
rm -f "$TC"
sincuelgue
es "sin cuelgues: sin tarea se vuelve a mirar" '[ "$rc" = 11 ]'

# 009-lxqt-capturas-salvapantallas con el mismo apk falso.
X="$TMP/lxqt"
mkdir -p "$X/lib/apk/db" "$X/etc/skel" "$X/home/ana" "$X/home/beto"
printf 'ana:x:1000:1000::/home/ana:/bin/sh\nbeto:x:1001:1001::/home/beto:/bin/sh\n' > "$X/etc/passwd"
echo "mode: random" > "$X/home/beto/.xscreensaver"
mkdir -p "$X/home/caro"
printf 'caro:x:1002:1002::/home/caro:/bin/sh\n' >> "$X/etc/passwd"
ln -s "$TMP/no-tocar" "$X/home/caro/.xscreensaver"
mkdir -p "$TMP/bin-lxqt"
sed "s#$E/lib#$X/lib#" "$B/apk" > "$TMP/bin-lxqt/apk"
chmod 755 "$TMP/bin-lxqt/apk"
lxqt() { rc=0; : > "$TMP/llamadas"; PATH="$TMP/bin-lxqt:$PATH" LAZARO_ARREGLO_RAIZ="$X" sh "$REALES/009-lxqt-capturas-salvapantallas.sh" > /dev/null 2>&1 || rc=$?; }
: > "$X/lib/apk/db/installed"
lxqt
es "LXQt: sin LXQt no hace nada, y se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
echo "P:lxqt-desktop" > "$X/lib/apk/db/installed"
: > "$TMP/sin-internet"
lxqt
es "LXQt: sin internet queda pendiente" '[ "$rc" = 1 ] && [ ! -e "$X/home/ana/.xscreensaver" ]'
rm "$TMP/sin-internet"
lxqt
es "LXQt: recibe ScreenGrab y lo que pide XScreenSaver" '[ "$rc" = 0 ] && grep -qx "P:screengrab" "$X/lib/apk/db/installed" && grep -qx "P:xscreensaver-gl-extras" "$X/lib/apk/db/installed"'
es "LXQt: pantalla en negro para quien no eligió, sin tocar al que sí" 'grep -q "^mode:.*blank" "$X/home/ana/.xscreensaver" && grep -q "^mode:.*blank" "$X/etc/skel/.xscreensaver" && grep -qx "mode: random" "$X/home/beto/.xscreensaver" && [ ! -e "$TMP/no-tocar" ] && [ -L "$X/home/caro/.xscreensaver" ] && ! ls "$X"/home/*/.xscreensaver.* >/dev/null 2>&1'
lxqt
es "LXQt: ya está, no hace falta" '[ "$rc" = 10 ] && [ ! -s "$TMP/llamadas" ]'

# 010-tienda-al-abrir en un sistema de mentira.
TA="$TMP/tienda-abrir"
tabrir() { rc=0; LAZARO_ARREGLO_RAIZ="$TA" sh "$REALES/010-tienda-al-abrir.sh" > /dev/null 2>&1 || rc=$?; }
mkdir -p "$TA/usr/bin" "$TA/etc/periodic/hourly" "$TA/usr/share/applications"
tabrir
es "tienda al abrir: sin tienda se vuelve a mirar" '[ "$rc" = 11 ]'
printf '#!/bin/sh\n' > "$TA/usr/bin/plasma-discover"
printf '#!/bin/sh\n' > "$TA/usr/bin/gnome-software"
chmod 755 "$TA/usr/bin/plasma-discover" "$TA/usr/bin/gnome-software"
tabrir
es "tienda al abrir: sin la tarea de la lista se vuelve a mirar" '[ "$rc" = 11 ]'
printf '#!/bin/sh\n' > "$TA/etc/periodic/hourly/alpine-tienda-catalogo"
chmod 755 "$TA/etc/periodic/hourly/alpine-tienda-catalogo"
printf '[Desktop Entry]\nName=Software\nExec=gnome-software %%U\nDBusActivatable=true\n' > "$TA/usr/share/applications/org.gnome.Software.desktop"
tabrir
es "tienda al abrir: pone el paso previo de las dos tiendas" '[ "$rc" = 0 ] && grep -q "alpine-tienda-abrir /usr/bin/plasma-discover" "$TA/usr/local/bin/plasma-discover" && grep -q "alpine-tienda-abrir /usr/bin/gnome-software" "$TA/usr/local/bin/gnome-software" && [ -x "$TA/usr/local/bin/gnome-software" ]'
es "tienda al abrir: el que baja la lista, sus permisos y el acceso directo sin D-Bus" 'sh -n "$TA/usr/local/sbin/alpine-tienda-lista-ahora" && sh -n "$TA/usr/local/libexec/alpine-tienda-abrir" && [ -x "$TA/usr/local/sbin/alpine-tienda-lista-ahora" ] && grep -q "org.alpinelinux.tienda-lista" "$TA/etc/polkit-1/rules.d/50-alpine-tienda-lista.rules" && grep -q "alpine-tienda-lista-ahora" "$TA/usr/share/polkit-1/actions/org.alpinelinux.tienda-lista.policy" && ! grep -q DBusActivatable "$TA/usr/local/share/applications/org.gnome.Software.desktop" && grep -q "^Exec=gnome-software" "$TA/usr/local/share/applications/org.gnome.Software.desktop"'
tabrir
es "tienda al abrir: ya está, no hace falta" '[ "$rc" = 10 ]'
rm "$TA/usr/local/share/applications/org.gnome.Software.desktop"
tabrir
es "tienda al abrir: sin el acceso directo de GNOME Software, se vuelve a poner" '[ "$rc" = 0 ] && [ -f "$TA/usr/local/share/applications/org.gnome.Software.desktop" ]'
# El paso previo deja abrir la tienda aunque no haya pkexec ni lista.
printf '#!/bin/sh\necho abierta "$@"\n' > "$TMP/tienda-real"
chmod 755 "$TMP/tienda-real"
es "tienda al abrir: abre la tienda con sus opciones" '[ "$(PATH=/usr/bin:/bin sh "$TA/usr/local/libexec/alpine-tienda-abrir" "$TMP/tienda-real" --uno dos)" = "abierta --uno dos" ]'

# 011-sway-sin-3d en un sistema de mentira.
SW="$TMP/sway"
mkdir -p "$SW/lib/apk/db"
: > "$SW/lib/apk/db/installed"
sway3d() { rc=0; LAZARO_ARREGLO_RAIZ="$SW" sh "$REALES/011-sway-sin-3d.sh" > /dev/null 2>&1 || rc=$?; }
sway3d
es "Sway sin 3D: sin Sway se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$SW/usr/local/bin/sway" ]'
echo "P:sway" > "$SW/lib/apk/db/installed"
sway3d
es "Sway sin 3D: pone el arranque que elige el modo de dibujo" '[ "$rc" = 0 ] && [ -x "$SW/usr/local/bin/sway" ] && sh -n "$SW/usr/local/bin/sway" && grep -q "WLR_RENDERER=pixman" "$SW/usr/local/bin/sway" && grep -q "^exec /usr/bin/sway" "$SW/usr/local/bin/sway"'
sway3d
es "Sway sin 3D: ya está, no hace falta" '[ "$rc" = 10 ]'
sed 's#^exec /usr/bin/sway "\$@"#echo "$WLR_RENDERER"#' "$SW/usr/local/bin/sway" > "$TMP/sway-eco"
es "Sway sin 3D: respeta el modo que la persona eligió" '[ "$(WLR_RENDERER=gles2 sh "$TMP/sway-eco")" = gles2 ]'

# 012-sway-volumen con el mismo apk falso.
SV="$TMP/swayvol"
mkdir -p "$SV/lib/apk/db" "$SV/etc/sway/config.d" "$SV/etc/skel/.config/waybar" "$SV/home/ana/.config/waybar" "$SV/home/beto/.config/waybar" "$TMP/bin-swayvol"
printf 'ana:x:1000:1000::/home/ana:/bin/sh\nbeto:x:1001:1001::/home/beto:/bin/sh\n' > "$SV/etc/passwd"
echo "bar bar-0 swaybar_command waybar" > "$SV/etc/sway/config.d/50-lazaro-barra.conf"
for d in "$SV/etc/skel" "$SV/home/ana"; do
	printf '{\n    "modules-left": ["custom/menu", "custom/atajos"],\n    "pulseaudio": {\n        "format": "{volume}%%",\n        "on-click": "pavucontrol"\n    },\n    "network": {\n        "on-click": "foot nmtui"\n    }\n}\n' > "$d/.config/waybar/config.jsonc"
done
printf '{\n    "pulseaudio": {\n        "on-click": "pavucontrol"\n    }\n}\n' > "$SV/home/beto/.config/waybar/config.jsonc"
sed "s#$E/lib#$SV/lib#" "$B/apk" > "$TMP/bin-swayvol/apk"
chmod 755 "$TMP/bin-swayvol/apk"
swayvol() { rc=0; : > "$TMP/llamadas"; PATH="$TMP/bin-swayvol:$PATH" LAZARO_ARREGLO_RAIZ="$SV" sh "$REALES/012-sway-volumen.sh" > /dev/null 2>&1 || rc=$?; }
echo "P:sway" > "$SV/lib/apk/db/installed"
swayvol
es "Sway volumen: sin waybar se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -e "$SV/usr/local/bin/sway-volumen" ]'
printf 'P:sway\nP:waybar\n' > "$SV/lib/apk/db/installed"
: > "$TMP/sin-internet"
swayvol
es "Sway volumen: sin internet queda pendiente" '[ "$rc" = 1 ] && grep -qx "        \"on-click\": \"pavucontrol\"" "$SV/home/ana/.config/waybar/config.jsonc"'
rm "$TMP/sin-internet"
swayvol
es "Sway volumen: instala lo que necesita y la barrita" '[ "$rc" = 0 ] && grep -qx "P:pulseaudio-utils" "$SV/lib/apk/db/installed" && grep -qx "P:py3-gobject3" "$SV/lib/apk/db/installed" && [ -x "$SV/usr/local/bin/sway-volumen" ] && python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$SV/usr/local/bin/sway-volumen"'
es "Sway volumen: la barrita flota bajo el puntero" 'grep -q "for_window \[app_id=\"sway-volumen\"\] floating enable" "$SV/etc/sway/config.d/50-lazaro-barra.conf"'
es "Sway volumen: cambia las barras de Lázaro y no la que la persona cambió" 'grep -q "\"on-click\": \"sway-volumen || pavucontrol\"," "$SV/home/ana/.config/waybar/config.jsonc" && grep -q "\"on-click-right\": \"pavucontrol\"" "$SV/etc/skel/.config/waybar/config.jsonc" && grep -q "foot nmtui" "$SV/home/ana/.config/waybar/config.jsonc" && grep -qx "        \"on-click\": \"pavucontrol\"" "$SV/home/beto/.config/waybar/config.jsonc" && ! ls "$SV"/home/*/.config/waybar/config.jsonc.* >/dev/null 2>&1'
swayvol
es "Sway volumen: ya está, no hace falta" '[ "$rc" = 10 ] && [ "$(grep -c sway-volumen "$SV/etc/sway/config.d/50-lazaro-barra.conf")" = 1 ]'

# 013-sway-thunar con el mismo apk falso.
ST="$TMP/swaythunar"
mkdir -p "$ST/lib/apk/db" "$ST/etc/sway/config.d" "$ST/usr/local/bin" "$TMP/bin-swaythunar"
echo "bar bar-0 swaybar_command waybar" > "$ST/etc/sway/config.d/50-lazaro-barra.conf"
printf '        if (c ~ /^exec sway-atajos/) return "Ver esta lista de atajos"\n        if (c == "kill") return "Cerrar la ventana"\n' > "$ST/usr/local/bin/sway-atajos"
sed "s#$E/lib#$ST/lib#" "$B/apk" > "$TMP/bin-swaythunar/apk"
chmod 755 "$TMP/bin-swaythunar/apk"
swaythunar() { rc=0; : > "$TMP/llamadas"; PATH="$TMP/bin-swaythunar:$PATH" LAZARO_ARREGLO_RAIZ="$ST" sh "$REALES/013-sway-thunar.sh" > /dev/null 2>&1 || rc=$?; }
echo "P:xfce4" > "$ST/lib/apk/db/installed"
swaythunar
es "Sway Thunar: sin Sway se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
echo "P:sway" > "$ST/lib/apk/db/installed"
: > "$TMP/sin-internet"
swaythunar
es "Sway Thunar: sin internet queda pendiente" '[ "$rc" = 1 ] && ! grep -q thunar "$ST/etc/sway/config.d/50-lazaro-barra.conf"'
rm "$TMP/sin-internet"
swaythunar
es "Sway Thunar: instala Thunar, Super+E, carpetas y lista de atajos" '[ "$rc" = 0 ] && grep -qx "P:thunar" "$ST/lib/apk/db/installed" && grep -qx "P:gvfs" "$ST/lib/apk/db/installed" && grep -qx "bindsym --no-warn \$mod+e exec thunar" "$ST/etc/sway/config.d/50-lazaro-barra.conf" && grep -qx "inode/directory=thunar.desktop" "$ST/etc/xdg/sway-mimeapps.list" && grep -q "Abrir el explorador de archivos" "$ST/usr/local/bin/sway-atajos"'
swaythunar
es "Sway Thunar: ya está, no hace falta" '[ "$rc" = 10 ] && [ "$(grep -c "exec thunar" "$ST/etc/sway/config.d/50-lazaro-barra.conf")" = 1 ] && [ "$(grep -c "explorador de archivos" "$ST/usr/local/bin/sway-atajos")" = 1 ]'

# 021-dolphin-nubes: el complemento de Dolphin, del repositorio de Lázaro.
DN="$TMP/dolphin"
RL="$DN/var/lib/lazaro-repositorio/x86_64"
mkdir -p "$TMP/bin-dolphin" "$DN/lib/apk/db" "$DN/etc/apk" "$RL"
cat > "$TMP/bin-dolphin/apk" <<EOF2
#!/bin/sh
echo "apk \$*" >> "$TMP/llamadas"
[ ! -e "$TMP/apk-falla" ] || exit 1
[ "\$*" != "add lazaro-nubes-dolphin@lazaro" ] || echo "lazaro-nubes-dolphin@lazaro" >> "$DN/etc/apk/world"
EOF2
chmod 755 "$TMP/bin-dolphin/apk"
dolphin() { rc=0; : > "$TMP/llamadas"; PATH="$TMP/bin-dolphin:$PATH" LAZARO_ARREGLO_RAIZ="$DN" sh "$REALES/021-dolphin-nubes.sh" > /dev/null 2>&1 || rc=$?; }
echo "P:thunar" > "$DN/lib/apk/db/installed"
: > "$RL/lazaro-nubes-dolphin-0.20261225-r0.apk"
dolphin
es "Dolphin: sin Dolphin se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
# Como lo deja la Completa: puesto desde el USB, sin @lazaro.
printf 'P:dolphin\nP:lazaro-nubes-dolphin\n' > "$DN/lib/apk/db/installed"
echo lazaro-nubes-dolphin > "$DN/etc/apk/world"
rm "$RL"/*.apk
dolphin
es "Dolphin: si todavía no está publicado se vuelve a mirar" '[ "$rc" = 11 ] && [ ! -s "$TMP/llamadas" ]'
: > "$RL/lazaro-nubes-dolphin-0.20261225-r0.apk"
: > "$TMP/apk-falla"
dolphin
es "Dolphin: si apk falla queda pendiente" '[ "$rc" = 1 ]'
rm "$TMP/apk-falla"
dolphin
es "Dolphin: lo pide al repositorio de Lázaro" '[ "$rc" = 0 ] && grep -qx "apk add lazaro-nubes-dolphin@lazaro" "$TMP/llamadas"'
dolphin
es "Dolphin: ya está, no hace falta" '[ "$rc" = 10 ] && [ ! -s "$TMP/llamadas" ]'
es "Dolphin: también corre en un sistema recién instalado" 'grep -q "^# Instalacion: pendiente" "$REALES/021-dolphin-nubes.sh"'

# --- Lo que va al paquete y al sistema instalado ----------------------------
for p in lazaro-arreglos lazaro-actualizar-raiz; do
	es "$p va en el paquete y lo copia el instalador" 'grep -v "^[[:space:]]*#" "$DIR/repo/herramientas.sh" | grep -q "$p" && grep -q "^[[:space:]]*install -Dm755 /usr/sbin/$p \"\$1/usr/local/sbin/$p\"$" "$DIR/live/usr/sbin/lazaro-instalar"'
	es "sintaxis de $p" 'sh -n "$DIR/live/usr/sbin/$p"'
done
es "los arreglos van en el paquete" 'grep -q "usr/share/lazaro/arreglos" "$DIR/repo/herramientas.sh"'

# --- La ventana del Actualizador --------------------------------------------
if command -v python3 >/dev/null 2>&1; then
	cat > "$TMP/act.py" <<'EOS'
import importlib.machinery, importlib.util, sys
cargador = importlib.machinery.SourceFileLoader("act", sys.argv[1])
act = importlib.util.module_from_spec(importlib.util.spec_from_loader("act", cargador))
cargador.exec_module(act)
casos = [
    ("reconoce una mejora", act.mejora_de(act.limpiar("# Mejora aplicada: Se activó la tienda\r")), "Se activó la tienda"),
    ("un paso normal no es una mejora", act.mejora_de(act.limpiar("# (1/3) Upgrading musl")), None),
    ("sin título no cuenta", act.mejora_de("Mejora aplicada: "), None),
    ("sin lazaro-actualizar-raiz usa el actualizador de siempre", act.orden_de_actualizar(""),
     ["pkexec", sys.argv[2] if act.os.access(act.RAIZ_LAZARO, act.os.X_OK) else act.RAIZ]),
]
act.RAIZ_LAZARO = sys.argv[2]
casos.append(("con lazaro-actualizar-raiz, pasa por él", act.orden_de_actualizar("--nueva-version"),
              ["pkexec", sys.argv[2], "--nueva-version"]))
mal = [n for n, sale, espera in casos if sale != espera]
for n, sale, espera in casos:
    print("%s  %s" % ("ok  " if sale == espera else "FALLO", n))
sys.exit(1 if mal else 0)
EOS
	es "actualizador: mejoras aplicadas y orden" 'env -u LAZARO_ACTUALIZADOR_ORDEN python3 "$TMP/act.py" "$DIR/live/usr/sbin/lazaro-actualizador" "$RAIZ_PROG" > "$TMP/actpy.txt" 2>&1'
	cat "$TMP/actpy.txt"
	# El anuncio que escribe lazaro-arreglos es el que la ventana busca.
	es "lazaro-arreglos y la ventana usan el mismo anuncio" 'grep -q "^MEJORA = \"Mejora aplicada: \"$" "$DIR/live/usr/sbin/lazaro-actualizador" && grep -q "echo \"# Mejora aplicada: " "$PROG"'
fi

echo
if [ "$fallos" -eq 0 ]; then
	echo "Las $n pruebas pasaron."
else
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
