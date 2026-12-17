#!/bin/sh
# Prueba lazaro-respaldos (botón "Copias de seguridad" de la Bienvenida)
# sin ventanas, sin discos de verdad y sin ser administrador: una carpeta
# personal y un /proc/mounts de mentira, con el rsync de verdad (y uno
# simulado y lento para cancelar):
#   - qué discos ofrece: solo discos externos con permiso de escritura,
#     nunca la carpeta personal, el mismo disco, tmpfs o solo lectura;
#   - copiar: carpeta Respaldo-Lazaro-<equipo>-<usuario> con su
#     .lazaro-respaldo.json, sin caché, papelera ni temporales, sin borrar
#     de la copia lo borrado en el equipo, y en FAT32 sin los archivos de
#     4 GB o más ni los nombres que no acepta;
#   - restaurar: conservar (no pisa lo cambiado) o reemplazar;
#   - cancelar y que dos copias no se pisen;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
#
#   pruebas/respaldos.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-respaldos"
TMP="$(mktemp -d)"
# La carpeta personal, en otro disco si se puede (/dev/shm): así se
# prueba que no se ofrezca el mismo disco donde está ella.
SHM=""
if [ -d /dev/shm ] && [ -w /dev/shm ]; then
	SHM="$(mktemp -d /dev/shm/lazaro-respaldos.XXXXXX)"
	[ "$(stat -c %d "$SHM")" != "$(stat -c %d "$TMP")" ] || { rm -rf "$SHM"; SHM=""; }
fi
# Si la prueba se corta, tampoco queda corriendo la copia lenta de mentira.
pid=""
trap '[ -z "$pid" ] || kill "$pid" 2>/dev/null; [ -n "${GUARDAR:-}" ] || rm -rf "$TMP" ${SHM:+"$SHM"}' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE
export LANG=C

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() {
	n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2
	# Para ver la causa en el registro de GitHub.
	[ ! -f "$TMP/sal.txt" ] || sed 's/^/    sal: /' "$TMP/sal.txt" | tail -n 15 >&2
	[ ! -f "$TMP/respaldos.log" ] || sed 's/^/    log: /' "$TMP/respaldos.log" | tail -n 8 >&2
}
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

command -v rsync >/dev/null || { echo "Falta rsync para estas pruebas." >&2; exit 1; }

C="${SHM:-$TMP}/casa"
M="$TMP/media"
mkdir -p "$C/Documentos/viejo" "$C/Imágenes" "$C/Videos" "$C/Descargas" "$C/.local/share/Trash/files" \
	"$C/.config" "$M/ana/DISCO" "$M/ana/MI DISCO" "$M/ana/SOLO" "$M/ana/RAM" "$M/ana/EXT4" "$M/ana/SIN" \
	"$TMP/otro" "$C/montado"
cat > "$C/.config/user-dirs.dirs" <<'EOF'
XDG_DOCUMENTS_DIR="$HOME/Documentos"
XDG_PICTURES_DIR="$HOME/Imágenes"
XDG_VIDEOS_DIR="$HOME/Videos"
XDG_DOWNLOAD_DIR="$HOME/Descargas"
XDG_DESKTOP_DIR="$HOME"
EOF
echo carta > "$C/Documentos/carta.txt"
echo vieja > "$C/Documentos/viejo/nota.txt"
echo temporal > "$C/Documentos/borrador.tmp"
echo bloqueo > "$C/Documentos/.~lock.carta.odt#"
echo "no:vale" > "$C/Documentos/hora 10:30.txt"
echo basura > "$C/.local/share/Trash/files/tirado.txt"
head -c 200000 /dev/zero > "$C/Imágenes/foto.jpg"
# Un video de 5 GB que no ocupa lugar (no cabe en FAT32).
truncate -s 5368709120 "$C/Videos/pelicula.mkv"
echo corto > "$C/Videos/corto.mp4"
# Cachés dentro de una carpeta, nombres que Windows no acepta en una
# carpeta y nombres reservados (CON, NUL...).
mkdir -p "$C/Documentos/proyecto/.cache" "$C/Documentos/mal:carpeta"
echo cache > "$C/Documentos/proyecto/.cache/x.bin"
echo bien > "$C/Documentos/proyecto/plan.txt"
echo dentro > "$C/Documentos/mal:carpeta/dentro.txt"
echo reservado > "$C/Documentos/CON.txt"
[ -n "$SHM" ] && mkdir -p "$SHM/mismo"
{
	printf '/dev/sdb1 %s vfat rw,nosuid,nodev 0 0\n' "$M/ana/DISCO"
	printf '/dev/sdc1 %s exfat rw 0 0\n' "$(echo "$M/ana/MI DISCO" | sed 's/ /\\040/g')"
	printf '/dev/sdd1 %s vfat ro,nosuid 0 0\n' "$M/ana/SOLO"
	printf 'tmpfs %s tmpfs rw 0 0\n' "$M/ana/RAM"
	printf '/dev/sde1 %s ext4 rw 0 0\n' "$M/ana/EXT4"
	printf '/dev/sdf1 %s ext4 rw 0 0\n' "$TMP/otro"
	printf '/dev/sdg1 %s vfat rw 0 0\n' "$C/montado"
	printf '/dev/sdh1 %s ext4 rw 0 0\n' "$M/ana/SIN"
	[ -z "$SHM" ] || printf '/dev/sdi1 %s ext4 rw 0 0\n' "$SHM/mismo"
	printf '/dev/sda2 / ext4 rw 0 0\n'
} > "$TMP/mounts"
chmod 555 "$M/ana/SIN"

export LAZARO_RESPALDOS_CASA="$C"
export LAZARO_RESPALDOS_MOUNTS="$TMP/mounts"
export LAZARO_RESPALDOS_MEDIOS="$M:$C${SHM:+:$SHM}"
export LAZARO_RESPALDOS_LOG="$TMP/respaldos.log"
export LAZARO_RESPALDOS_ESTADO="$TMP/estado.json"
export LAZARO_RESPALDOS_CANDADO="$TMP/respaldos.lock"
unset LAZARO_RESPALDOS_PATH

printf 'ab12CD34ef\n' > "$TMP/machine-id"
export LAZARO_RESPALDOS_MACHINE_ID="$TMP/no-existe:$TMP/machine-id"
R="$(python3 -c 'import runpy,sys; print(runpy.run_path(sys.argv[1])["nombre_respaldo"]())' "$PROG")"
es "el nombre de la copia lleva el equipo, la cuenta y parte del machine-id" \
	'case "$R" in Respaldo-Lazaro-*-ab12cd) true ;; *) false ;; esac'
respaldar() { python3 "$PROG" --respaldar "$@"; }
restaurar() { python3 "$PROG" --restaurar "$@"; }

# 1. Dónde se puede guardar.
python3 "$PROG" --destinos > "$TMP/destinos.txt"
es "ofrece el disco externo (FAT32) con su espacio libre" \
	'grep -q "^$M/ana/DISCO	DISCO	vfat	[0-9][0-9]*	[0-9][0-9]*	no$" "$TMP/destinos.txt"'
es "con espacios en el nombre (\\040 de /proc/mounts)" 'grep -q "^$M/ana/MI DISCO	MI DISCO	exfat	" "$TMP/destinos.txt"'
es "ext4 también" 'grep -q "^$M/ana/EXT4	" "$TMP/destinos.txt"'
es "no el de solo lectura" '! grep -q "/SOLO	" "$TMP/destinos.txt"'
es "no tmpfs" '! grep -q "/RAM	" "$TMP/destinos.txt"'
es "no fuera de /media, /run/media o /mnt" '! grep -q "^$TMP/otro" "$TMP/destinos.txt"'
es "no dentro de la carpeta personal" '! grep -q "montado" "$TMP/destinos.txt"'
es "no el disco de la raíz" '! grep -q "^/	" "$TMP/destinos.txt"'
if [ -n "$SHM" ]; then
	es "no el mismo disco donde está la carpeta personal" '! grep -q "mismo" "$TMP/destinos.txt"'
fi
if [ "$(id -u)" != 0 ]; then
	es "no uno donde no puede escribir" '! grep -q "/SIN	" "$TMP/destinos.txt"'
fi

# 2. Carpetas personales.
python3 "$PROG" --carpetas > "$TMP/carpetas.txt"
es "lee user-dirs.dirs" 'grep -q "^$C/Documentos	Documentos	" "$TMP/carpetas.txt" && grep -q "	Imágenes	" "$TMP/carpetas.txt"'
es "Descargas va sin marcar" 'grep -q "	Descargas	[0-9]*	no$" "$TMP/carpetas.txt" && grep -q "	Documentos	[0-9]*	si$" "$TMP/carpetas.txt"'
es "un Escritorio que es la carpeta personal no se ofrece" '! grep -q "^$C	" "$TMP/carpetas.txt"'

# 3. Copiar (en ext4, con el rsync de verdad).
rc=0
respaldar "$M/ana/EXT4" Documentos Imágenes .local > "$TMP/sal.txt" 2>&1 || rc=$?
K="$M/ana/EXT4/$R"
es "copia bien (código 0)" '[ "$rc" = 0 ]'
es "en la carpeta Respaldo-Lazaro-<equipo>-<usuario>" 'case "$R" in Respaldo-Lazaro-*-*) [ -f "$K/Documentos/carta.txt" ] && [ -f "$K/Documentos/viejo/nota.txt" ] && [ -f "$K/Imágenes/foto.jpg" ] ;; *) false ;; esac'
es "con su .lazaro-respaldo.json (carpetas, usuario, fecha)" \
	'python3 -c "import json,sys; m=json.load(open(sys.argv[1])); sys.exit(not (m[\"carpetas\"]==[\"Documentos\",\"Imágenes\",\".local\"] and m[\"usuario\"] and m[\"fecha\"]))" "$K/.lazaro-respaldo.json"'
es "sin la papelera" '[ ! -e "$K/.local/share/Trash/files/tirado.txt" ]'
es "sin temporales ni candados de LibreOffice" '[ ! -e "$K/Documentos/borrador.tmp" ] && [ ! -e "$K/Documentos/.~lock.carta.odt#" ]'
es "en ext4 guarda los nombres que Windows no acepta" '[ -f "$K/Documentos/hora 10:30.txt" ]'
es "muestra el avance" 'grep -q "^#% 100 " "$TMP/sal.txt"'
es "anota la última copia (para la ventana)" 'grep -q "\"disco\": \"EXT4\"" "$TMP/estado.json"'
es "en ext4 guarda permisos y enlaces (-rlpt)" 'grep -q "rsync -rlpt " "$TMP/respaldos.log" && ! grep "rsync -rlpt " "$TMP/respaldos.log" | grep -q modify-window'
es "no cruza a otros discos montados dentro" 'grep "EXT4" "$TMP/respaldos.log" | grep -q -- "--one-file-system"'
es "--destinos dice que ya tiene una copia" 'python3 "$PROG" --destinos | grep -q "^$M/ana/EXT4	.*	si$"'
es "--copias la encuentra" 'python3 "$PROG" --copias "$M/ana/EXT4" | grep -q "^$K	"'

# Segunda copia, después de borrar un archivo en el equipo.
rm "$C/Documentos/carta.txt"
echo otra > "$C/Documentos/nueva.txt"
rc=0
respaldar "$M/ana/EXT4" Documentos > /dev/null 2>&1 || rc=$?
es "la segunda copia agrega lo nuevo" '[ "$rc" = 0 ] && [ -f "$K/Documentos/nueva.txt" ]'
es "y no borra de la copia lo borrado en el equipo" '[ -f "$K/Documentos/carta.txt" ]'
es "el .json suma las carpetas, no las reemplaza" 'grep -q "Imágenes" "$K/.lazaro-respaldo.json"'

# 4. Restaurar.
echo "la cambié" > "$C/Documentos/viejo/nota.txt"
rc=0
restaurar "$K" conservar Documentos > /dev/null 2>&1 || rc=$?
es "conservar: trae lo que falta" '[ "$rc" = 0 ] && [ "$(cat "$C/Documentos/carta.txt")" = carta ]'
es "conservar: no pisa lo que cambiaste" '[ "$(cat "$C/Documentos/viejo/nota.txt")" = "la cambié" ]'
rm "$C/Imágenes/foto.jpg"
restaurar "$K" conservar Documentos > /dev/null 2>&1 || true
es "solo las carpetas elegidas" '[ ! -e "$C/Imágenes/foto.jpg" ]'
echo "solo aquí" > "$C/Documentos/solo-local.txt"
rc=0
restaurar "$K" reemplazar > /dev/null 2>&1 || rc=$?
es "reemplazar: deja la versión de la copia" '[ "$rc" = 0 ] && [ "$(cat "$C/Documentos/viejo/nota.txt")" = vieja ]'
es "sin carpetas, restaura todas" '[ -f "$C/Imágenes/foto.jpg" ]'
es "reemplazar no borra lo que no está en la copia" '[ "$(cat "$C/Documentos/solo-local.txt")" = "solo aquí" ]'
echo "cambiada otra vez" > "$C/Documentos/viejo/nota.txt"
rc=0
python3 - "$PROG" "$K" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import runpy, sys
g = runpy.run_path(sys.argv[1])["orden_cli"].__globals__
g["falta_restaurar"] = lambda *a: 10 ** 18
sys.exit(g["orden_cli"](["--restaurar", sys.argv[2], "reemplazar"]))
EOF
es "no restaura si no cabe en la carpeta personal (y no toca nada)" \
	'[ "$rc" = 1 ] && grep -q "No hay espacio en tu carpeta personal" "$TMP/sal.txt" && [ "$(cat "$C/Documentos/viejo/nota.txt")" = "cambiada otra vez" ]'
es "reemplazar no cuenta lo que ya está igual (rsync no lo vuelve a escribir)" \
	'python3 -c "import runpy,sys; g=runpy.run_path(sys.argv[1]); sys.exit(g[\"falta_restaurar\"](sys.argv[2], [\"Imágenes\"], \"reemplazar\") != 0)" "$PROG" "$K"'
ln -s carta.txt "$C/Documentos/enlace-local"
mkdir -p "$TMP/solo-enlace/Documentos"
printf '123456' > "$TMP/solo-enlace/Documentos/enlace-local"
es "reemplazar cuenta entero lo que llega en lugar de un enlace" \
	'python3 -c "import runpy,sys; g=runpy.run_path(sys.argv[1]); sys.exit(g[\"falta_restaurar\"](sys.argv[2], [\"Documentos\"], \"reemplazar\") != 6)" "$PROG" "$TMP/solo-enlace"'
rm -f "$C/Documentos/enlace-local"
# Copia con un solo archivo de 10 bytes que reemplaza uno de 4: crece 6 y
# por un momento están los dos (10 más). Carpeta y subcarpeta, sin
# contarlo dos veces: 16 justos.
mkdir -p "$TMP/reemp/Documentos/sub"
printf '0123456789' > "$TMP/reemp/Documentos/sub/r.bin"
mkdir -p "$C/Documentos/sub"
printf 'abcd' > "$C/Documentos/sub/r.bin"
es "reemplazar cuenta el archivo nuevo entero (rsync lo escribe antes de borrar el viejo), sin contar dos veces" \
	'python3 -c "import runpy,sys; g=runpy.run_path(sys.argv[1]); sys.exit(g[\"falta_restaurar\"](sys.argv[2], [\"Documentos\", \"Documentos/sub\"], \"reemplazar\") != 16)" "$PROG" "$TMP/reemp"'
rm -rf "$C/Documentos/sub"
mkdir -p "$TMP/falsa/Documentos"
rc=0
restaurar "$TMP/falsa" conservar > "$TMP/sal.txt" 2>&1 || rc=$?
es "una carpeta sin .lazaro-respaldo.json no se restaura" '[ "$rc" = 1 ] && grep -q "no es una copia" "$TMP/sal.txt"'
mkdir -p "$TMP/mala/Documentos"
echo x > "$TMP/mala/Documentos/x.txt"
printf '{"carpetas": ["../../etc", "/etc", "Documentos"]}' > "$TMP/mala/.lazaro-respaldo.json"
rc=0
restaurar "$TMP/mala" conservar ../../etc > "$TMP/sal.txt" 2>&1 || rc=$?
es "una copia no puede escribir fuera de la carpeta personal (../)" '[ "$rc" = 1 ]'
rc=0
restaurar "$TMP/mala" conservar > /dev/null 2>&1 || rc=$?
es "de esa copia solo vale lo seguro" '[ "$rc" = 0 ] && [ -f "$C/Documentos/x.txt" ]'
mkdir -p "$TMP/enlace/Documentos" "$TMP/fuera/Secreto"
echo afuera > "$TMP/fuera/Secreto/s.txt"
ln -s "$TMP/fuera/Secreto" "$TMP/enlace/Secreto"
mkdir -p "$TMP/enlace/Real/Dentro"
echo x > "$TMP/enlace/Real/Dentro/d.txt"
ln -s Real "$TMP/enlace/Alias"
printf '{"carpetas": ["Secreto", "Alias/Dentro", "Documentos"]}' > "$TMP/enlace/.lazaro-respaldo.json"
rc=0
restaurar "$TMP/enlace" conservar Secreto > /dev/null 2>&1 || rc=$?
es "una carpeta de la copia que es un enlace no se restaura" '[ "$rc" = 1 ] && [ ! -e "$C/Secreto" ]'
rc=0
restaurar "$TMP/enlace" conservar Alias/Dentro > /dev/null 2>&1 || rc=$?
es "ni una que se alcanza por un enlace (Alias/Dentro)" '[ "$rc" = 1 ] && [ ! -e "$C/Alias" ]'

# 5. FAT32 y exFAT.
rc=0
respaldar "$M/ana/DISCO" Documentos Videos > "$TMP/sal.txt" 2>&1 || rc=$?
F="$M/ana/DISCO/$R"
es "FAT32: copia lo demás" '[ "$rc" = 0 ] && [ -f "$F/Videos/corto.mp4" ] && [ -f "$F/Documentos/carta.txt" ]'
es "FAT32: avisa del archivo de 4 GB o más y no lo copia" 'grep -q "^! .*Videos/pelicula.mkv" "$TMP/sal.txt" && [ ! -e "$F/Videos/pelicula.mkv" ]'
es "FAT32: avisa de los nombres que no acepta y los salta" 'grep -q "^! .*hora 10:30.txt" "$TMP/sal.txt" && [ ! -e "$F/Documentos/hora 10:30.txt" ]'
es "FAT32: salta las carpetas con nombres que no acepta (y lo de adentro)" \
	'grep -q "^! .*mal:carpeta" "$TMP/sal.txt" && [ ! -e "$F/Documentos/mal:carpeta" ] && [ -f "$F/Documentos/proyecto/plan.txt" ]'
es "FAT32: salta los nombres reservados de Windows (CON.txt)" 'grep -q "^! .*CON.txt" "$TMP/sal.txt" && [ ! -e "$F/Documentos/CON.txt" ]'
es "no guarda las cachés que están dentro de otras carpetas" '[ ! -e "$F/Documentos/proyecto/.cache" ]'
es "FAT32: fechas con 2 segundos de margen, sin permisos ni enlaces" \
	'grep "DISCO/" "$TMP/respaldos.log" | grep "orden:" | grep -q "rsync -rt --modify-window=2 "'
# exFAT con un rsync que solo anota qué le pidieron (no escribe 5 GB).
mkdir -p "$TMP/anota"
cat > "$TMP/anota/rsync" <<EOF
#!/bin/sh
printf '%s\n' "\$@" > "$TMP/anota.txt"
for a; do case "\$a" in --exclude-from=*) tr '\\0' '\\n' < "\${a#--exclude-from=}" >> "$TMP/anota.txt" ;; esac; done
exit 0
EOF
chmod 755 "$TMP/anota/rsync"
# (Con el disco de mentira diciendo que hay lugar: el /tmp de quien
# corre las pruebas puede tener menos de 5 GB libres.)
rc=0
LAZARO_RESPALDOS_PATH="$TMP/anota" python3 - "$PROG" "$M/ana/MI DISCO" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import runpy, sys
g = runpy.run_path(sys.argv[1])["orden_cli"].__globals__
destino = g["destino"]
g["destino"] = lambda p: destino(p) and dict(destino(p), libre=10 ** 13)
sys.exit(g["orden_cli"](["--respaldar", sys.argv[2], "Videos"]))
EOF
es "exFAT: el archivo grande sí se guarda" '[ "$rc" = 0 ] && grep -q "/Videos$" "$TMP/anota.txt" && ! grep -q pelicula "$TMP/anota.txt" && ! grep -q "^! " "$TMP/sal.txt"'
mkdir -p "$C/Notas: 2026"
echo nota > "$C/Notas: 2026/n.txt"
rc=0
respaldar "$M/ana/DISCO" "Notas: 2026" Videos > "$TMP/sal.txt" 2>&1 || rc=$?
es "FAT32: una carpeta elegida con nombre que no acepta se salta y avisa" \
	'[ "$rc" = 0 ] && grep -q "^! .*Notas: 2026" "$TMP/sal.txt" && [ ! -e "$F/Notas: 2026" ] && ! grep -q "Notas" "$F/.lazaro-respaldo.json"'
rm -f "$TMP/anota.txt"
rc=0
LAZARO_RESPALDOS_PATH="$TMP/anota" respaldar "$M/ana/DISCO" "Notas: 2026" > "$TMP/sal.txt" 2>&1 || rc=$?
es "si no queda ninguna, lo explica (sin llamar a rsync)" '[ "$rc" = 1 ] && grep -q "ninguna de las carpetas" "$TMP/sal.txt" && [ ! -e "$TMP/anota.txt" ]'
rm -rf "$C/Notas: 2026"

# 6. Lo que no se deja hacer.
rc=0
respaldar "$C/montado" Documentos > "$TMP/sal.txt" 2>&1 || rc=$?
es "no guarda dentro de la carpeta personal" '[ "$rc" = 1 ] && [ ! -e "$C/montado/$R" ]'
rc=0
respaldar "$M/ana/SOLO" Documentos > /dev/null 2>&1 || rc=$?
es "no guarda en un disco de solo lectura" '[ "$rc" = 1 ]'
rc=0
respaldar "$M/ana/EXT4" /etc > "$TMP/sal.txt" 2>&1 || rc=$?
es "solo carpetas de la carpeta personal" '[ "$rc" = 1 ] && grep -q "carpeta personal" "$TMP/sal.txt"'
rc=0
LAZARO_RESPALDOS_PATH="$TMP/vacio" respaldar "$M/ana/EXT4" Documentos > "$TMP/sal.txt" 2>&1 || rc=$?
es "sin rsync lo dice" '[ "$rc" = 1 ] && grep -q rsync "$TMP/sal.txt"'

# 7. Cancelar y dos a la vez (con un rsync simulado y lento).
mkdir -p "$TMP/lento" "$M/ana/EXT4b"
printf '/dev/sdj1 %s ext4 rw 0 0\n' "$M/ana/EXT4b" >> "$TMP/mounts"
cat > "$TMP/lento/rsync" <<EOF
#!/bin/sh
trap 'exit 20' TERM
printf '         1,000  10%%    1.00MB/s    0:00:09 (xfr#1, to-chk=9/10)\r'
i=0
while [ \$i -lt 300 ]; do sleep 0.1; i=\$((i + 1)); done
EOF
chmod 755 "$TMP/lento/rsync"
LAZARO_RESPALDOS_PATH="$TMP/lento" python3 "$PROG" --respaldar "$M/ana/EXT4b" Documentos > "$TMP/lento.txt" 2>&1 &
pid=$!
i=0
while ! grep -q "^#% 10 " "$TMP/lento.txt" && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
es "muestra el avance de rsync (10 %)" 'grep -q "^#% 10 .*0:00:09" "$TMP/lento.txt"'
rc=0
respaldar "$M/ana/EXT4" Documentos > "$TMP/sal.txt" 2>&1 || rc=$?
es "dos copias no se pisan (la segunda se niega y avisa)" '[ "$rc" = 75 ] && grep -q "Otra ventana" "$TMP/sal.txt"'
kill -TERM "$pid"
rc=0
wait "$pid" || rc=$?
pid=""
es "cancelar detiene la copia (código 4)" '[ "$rc" = 4 ]'
es "una copia cancelada no deja .lazaro-respaldo.json" '[ ! -e "$M/ana/EXT4b/$R/.lazaro-respaldo.json" ]'
rc=0
python3 - "$PROG" "$M/ana/EXT4b" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import os, runpy, signal, sys, time
g = runpy.run_path(sys.argv[1])["orden_cli"].__globals__
def analizar_lento(*a):
    os.kill(os.getpid(), signal.SIGTERM)
    time.sleep(1)
    raise SystemExit("no se detuvo")
g["analizar"] = analizar_lento
sys.exit(g["orden_cli"](["--respaldar", sys.argv[2], "Documentos"]))
EOF
es "cancelar mientras revisa también da «Se detuvo» (código 4)" '[ "$rc" = 4 ] && grep -q "Se detuvo la copia" "$TMP/sal.txt"'
rc=0
python3 - "$PROG" "$M/ana/EXT4b" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import errno, runpy, sys
g = runpy.run_path(sys.argv[1])["orden_cli"].__globals__
def falla(*a):
    raise OSError(errno.ENOSPC, "No space left on device")
g["analizar"] = falla
sys.exit(g["orden_cli"](["--respaldar", sys.argv[2], "Documentos"]))
EOF
es "un error del sistema se explica sin mostrar el error de Python" '[ "$rc" = 1 ] && grep -q "No se pudo terminar" "$TMP/sal.txt" && ! grep -q Traceback "$TMP/sal.txt"'

es "carpetas anidadas se cuentan una vez (Documentos y Documentos/sub)" \
	'python3 -c "import runpy,sys; g=runpy.run_path(sys.argv[1]); sys.exit(g[\"sin_anidadas\"]([\"Documentos\", \"Documentos/sub\", \"Imágenes\", \"Doc\"]) != [\"Documentos\", \"Imágenes\", \"Doc\"])" "$PROG"'
rc=0
mkdir -p "$C/.cache"
respaldar "$M/ana/EXT4" .cache > "$TMP/sal.txt" 2>&1 || rc=$?
es "la caché no se puede elegir para copiar" '[ "$rc" != 0 ] && grep -q "caché o papelera" "$TMP/sal.txt"'

# 8. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas" 'grep -qw "lazaro-respaldos" "$DIR/repo/herramientas.sh"'
es "el paquete pide rsync" 'grep -q "^depends=.*rsync" "$DIR/paquetes/lazaro-herramientas/APKBUILD"'
es "rsync va en el sistema instalado (y en la ISO)" 'grep -qx rsync "$DIR/live/usr/share/lazaro/paquetes-base"'
es "menú con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-respaldos|Exec=/usr/local/sbin/lazaro-respaldos|" "$DIR/repo/herramientas.sh" && grep -q "s|^Exec=lazaro-respaldos|Exec=/usr/local/sbin/lazaro-respaldos|" "$DIR/live/usr/sbin/lazaro-instalar"'
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-respaldos" "$DIR/live/usr/sbin/lazaro-instalar"'
es "menú: Copias de seguridad" 'grep -qx "Name=Copias de seguridad" "$DIR/live/usr/share/lazaro/lazaro-respaldos.desktop" && grep -qx "Exec=lazaro-respaldos" "$DIR/live/usr/share/lazaro/lazaro-respaldos.desktop"'
es "botón de la Bienvenida, solo en el sistema instalado" 'grep -qx "Ejecutar=lazaro-respaldos" "$DIR/live/usr/share/lazaro/bienvenida/funciones/35-respaldos.conf" && grep -qx "Donde=instalado" "$DIR/live/usr/share/lazaro/bienvenida/funciones/35-respaldos.conf"'
es "el diagnóstico junta su registro" 'grep -q "respaldos.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "la ventana corre el programa de verdad (también llamado por nombre)" 'grep -q "os.path.realpath(__file__)" "$PROG"'
es "capturas para el manual" 'grep -q "foto respaldos " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
