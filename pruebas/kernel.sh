#!/bin/sh
# Prueba live/usr/sbin/lazaro-repositorio y live/usr/sbin/lazaro-kernel sin
# tocar el equipo: un sistema de mentira (LAZARO_REPO_RAIZ y
# LAZARO_KERNEL_RAIZ), una "Release" en una carpeta (file://) y
# grub-mkconfig, grub-set-default, grub-reboot y apk falsos que anotan lo
# que se les pide. Recorre el repositorio (al instalar, activar,
# sincronizar, sin internet, desactivar) y el kernel (instalar, el
# arranque de prueba bien y mal, una actualización y quitar).
#
#   pruebas/kernel.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-kernel"
REPO_PROG="$DIR/live/usr/sbin/lazaro-repositorio"
TMP="$(mktemp -d)"
[ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT
R="$TMP/raiz"
ANOTA="$TMP/ordenes"

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
espera() { if [ "$2" = "$3" ]; then ok "$1"; else mal "$1: se esperaba '$3' y salió '$2'"; fi; }
contiene() { if grep -qF -- "$2" "$3" 2>/dev/null; then ok "$1"; else mal "$1: falta '$2' en ${3##*/}"; fi; }

# --- Programas falsos -------------------------------------------------------
mkdir -p "$TMP/bin"
for p in grub-set-default grub-reboot; do
	printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$p" "$ANOTA" > "$TMP/bin/$p"
done
# grub-mkconfig: un grub.cfg con la forma del de Alpine (10_linux), con el
# kernel Lázaro solo si está "instalado".
cat > "$TMP/bin/grub-mkconfig" <<EOF
#!/bin/sh
echo "grub-mkconfig" >> "$ANOTA"
u=0f1e2d3c-aaaa-bbbb-cccc-1234567890ab
{
echo "menuentry 'Alpine Linux' --class alpine \\\$menuentry_id_option 'gnulinux-simple-\$u' {"
echo "	linux /boot/vmlinuz-lts root=UUID=\$u"
echo "}"
echo "submenu 'Advanced options for Alpine Linux' \\\$menuentry_id_option 'gnulinux-advanced-\$u' {"
echo "	menuentry 'Alpine Linux, with Linux lts' --class alpine \\\$menuentry_id_option 'gnulinux-lts-advanced-\$u' {"
echo "		linux /boot/vmlinuz-lts root=UUID=\$u"
echo "	}"
echo "	menuentry 'Alpine Linux, with Linux lts (recovery mode)' \\\$menuentry_id_option 'gnulinux-lts-recovery-\$u' {"
echo "	}"
if [ -e "$R/boot/vmlinuz-lazaro" ]; then
echo "	menuentry 'Alpine Linux, with Linux lazaro' --class alpine \\\$menuentry_id_option 'gnulinux-lazaro-advanced-\$u' {"
echo "		linux /boot/vmlinuz-lazaro root=UUID=\$u"
echo "	}"
fi
echo "}"
} > "\$2"
EOF
# apk: "add" instala lo pedido (el kernel crea /boot/vmlinuz-lazaro) si
# el repositorio local está puesto y tiene el paquete; "del" lo quita.
cat > "$TMP/bin/apk" <<FIN
#!/bin/sh
echo "apk \$*" >> "$ANOTA"
L="$R/var/lib/lazaro-repositorio/x86_64"
case "\$1" in
	add) grep -qxF "@lazaro $R/var/lib/lazaro-repositorio" "$R/etc/apk/repositories" || exit 1
		[ -s "\$L/APKINDEX.tar.gz" ] || exit 1
		shift
		for p in "\$@"; do
			p="\${p%@lazaro}"
			a="\$(ls "\$L/\$p"-[0-9]*.apk 2>/dev/null | head -n 1)"
			[ -n "\$a" ] || exit 1
			v="\${a##*/\$p-}"
			printf 'P:%s\nV:%s\n\n' "\$p" "\${v%.apk}" >> "$R/lib/apk/db/installed"
			[ "\$p" != linux-lazaro ] || { mkdir -p "$R/boot"; : > "$R/boot/vmlinuz-lazaro"; }
		done ;;
	del) [ ! -e "$TMP/apk-del-falla" ] || exit 1
		rm -f "$R/boot/vmlinuz-lazaro"; sed -i '/^P:linux-lazaro/d' "$R/lib/apk/db/installed" ;;
	info) [ "\$2" = -e ] && grep -qx "P:\$3" "$R/lib/apk/db/installed" && exit 0; exit 1 ;;
esac
FIN
chmod +x "$TMP/bin"/*
PATH="$TMP/bin:$PATH"

# --- La "Release" publicada ----------------------------------------------------
PUB="$TMP/release"
mkdir -p "$PUB" "$TMP/indice"
publicar() { # "NOMBRE VERSION"...
	: > "$TMP/indice/APKINDEX"
	for pv in "$@"; do
		pn="${pv% *}"; pver="${pv#* }"
		printf 'C:Q1abc=\nP:%s\nV:%s\n\n' "$pn" "$pver" >> "$TMP/indice/APKINDEX"
		[ -e "$PUB/$pn-$pver.apk" ] || echo "$pn $pver" > "$PUB/$pn-$pver.apk"
	done
	(cd "$TMP/indice" && tar -czf "$PUB/APKINDEX.tar.gz" APKINDEX)
}
publicar "lazaro-herramientas 0.1-r500" "linux-lazaro 6.18.59-r0" "linux-lazaro-dev 6.18.59-r0"

# --- Sistema de mentira ----------------------------------------------------------
mkdir -p "$R/etc/default" "$R/etc/apk" "$R/boot/grub" "$R/usr/share/lazaro" "$R/lib/apk/db"
: > "$R/lib/apk/db/installed"
printf 'GRUB_TIMEOUT=2\nGRUB_CMDLINE_LINUX_DEFAULT="quiet"\n' > "$R/etc/default/grub"
echo "https://dl-cdn.alpinelinux.org/alpine/v3.24/main" > "$R/etc/apk/repositories"
echo x86_64 > "$R/etc/apk/arch"
cp "$DIR/live/usr/share/lazaro/lazaro-kernel.initd" "$R/usr/share/lazaro/"
grub-mkconfig -o "$R/boot/grub/grub.cfg"
L="$R/var/lib/lazaro-repositorio/x86_64"

lr() { env LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="file://$PUB" sh "$REPO_PROG" "$@"; }
# lazaro-kernel llama a lazaro-repositorio con el mismo sistema de mentira.
printf '#!/bin/sh\nexec env LAZARO_REPO_RAIZ="%s" LAZARO_REPO_URL="file://%s" sh "%s" "$@"\n' "$R" "$PUB" "$REPO_PROG" > "$TMP/bin/lr"
chmod +x "$TMP/bin/lr"

# --- Repositorio: la clave ----------------------------------------------------------
sed -n "/^LLAVE='/,/'\$/p" "$REPO_PROG" | sed "s/^LLAVE='//; s/'\$//" > "$TMP/llave"
espera "repositorio: la clave de adentro es repo/lazaro.rsa.pub" "$(cat "$TMP/llave")" "$(cat "$DIR/repo/lazaro.rsa.pub")"

# --- Repositorio: al instalar Lázaro (solo prepara) ---------------------------------
I="$TMP/instalando"
mkdir -p "$I/etc/apk"
echo "https://dl-cdn.alpinelinux.org/alpine/v3.24/main" > "$I/etc/apk/repositories"
espera "al instalar: prepara" "$(sh "$REPO_PROG" --activar --raiz "$I" 2>&1)" LAZARO-REPOSITORIO-PREPARADO
espera "al instalar: clave puesta" "$(cat "$I/etc/apk/keys/lazaro.rsa.pub")" "$(cat "$DIR/repo/lazaro.rsa.pub")"
[ -x "$I/usr/local/sbin/lazaro-repositorio" ] && ok "al instalar: programa en /usr/local/sbin" || mal "al instalar: falta el programa"
[ -x "$I/etc/init.d/lazaro-repositorio" ] && [ -L "$I/etc/runlevels/default/lazaro-repositorio" ] &&
	ok "al instalar: servicio en el arranque" || mal "al instalar: falta el servicio"
contiene "al instalar: tarea diaria" "lazaro-repositorio --arranque" "$I/etc/periodic/daily/lazaro-repositorio"
espera "al instalar: sin @lazaro hasta tener índice" "$(grep -c '@lazaro' "$I/etc/apk/repositories")" 0

# --- Repositorio: activar en un equipo ya instalado ---------------------------------
: > "$ANOTA"
salida="$(lr --activar 2>&1)" || mal "activar terminó con error: $salida"
case "$salida" in *LAZARO-REPOSITORIO-ACTIVO*) ok "activar: responde activo" ;; *) mal "activar: $salida" ;; esac
contiene "activar: instala lazaro-herramientas" "apk add lazaro-herramientas@lazaro" "$ANOTA"
contiene "activar: repositorio @lazaro" "@lazaro $R/var/lib/lazaro-repositorio" "$R/etc/apk/repositories"
[ -s "$L/lazaro-herramientas-0.1-r500.apk" ] && ok "activar: bajó las herramientas" || mal "activar: no bajó las herramientas"
[ ! -e "$L/linux-lazaro-6.18.59-r0.apk" ] && ok "activar: sin el kernel (no está instalado)" || mal "activar: bajó el kernel sin pedirlo"
lr --activar >/dev/null 2>&1 || true
espera "activar dos veces: un solo repositorio" "$(grep -c '^@lazaro' "$R/etc/apk/repositories")" 1

# --- Repositorio: versión nueva y sin internet --------------------------------------
publicar "lazaro-herramientas 0.1-r501" "linux-lazaro 6.18.59-r0" "linux-lazaro-dev 6.18.59-r0"
lr --sincronizar
[ -s "$L/lazaro-herramientas-0.1-r501.apk" ] && ok "sincronizar: baja la versión nueva" || mal "sincronizar: no bajó la nueva"
[ ! -e "$L/lazaro-herramientas-0.1-r500.apk" ] && ok "sincronizar: borra la vieja" || mal "sincronizar: dejó la vieja"
if env LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="file://$TMP/no-existe" sh "$REPO_PROG" --sincronizar 2>/dev/null; then
	mal "sin internet: no avisó del error"
else
	ok "sin internet: avisa del error"
fi
[ -s "$L/APKINDEX.tar.gz" ] && [ -s "$L/lazaro-herramientas-0.1-r501.apk" ] &&
	ok "sin internet: el repositorio anterior sigue" || mal "sin internet: perdió el repositorio"
# Release sin publicar (404: curl -f sale con 22): --arranque no
# reintenta cada 30 s durante media hora (la ISO de Alpine 3.25 antes de
# publicar repo-v3.25).
mkdir -p "$TMP/bin404"
# curl falso: con -w (la pregunta por el código) responde 404; si no,
# falla como curl -f ante un 404.
cat > "$TMP/bin404/curl" <<'EOF'
#!/bin/sh
case " $* " in *" -w "*) printf 404; exit 0 ;; esac
echo "curl: (22) The requested URL returned error: 404" >&2
exit 22
EOF
chmod +x "$TMP/bin404/curl"
rc=0
PATH="$TMP/bin404:$PATH" env LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="https://ejemplo.invalido/repo" \
	timeout 20 sh "$REPO_PROG" --sincronizar 2>/dev/null || rc=$?
espera "Release sin publicar: --sincronizar sale con 3" "$rc" 3
: > "$R/var/log/lazaro-repositorio.log"
rc=0
PATH="$TMP/bin404:$PATH" env LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="https://ejemplo.invalido/repo" \
	timeout 20 sh "$REPO_PROG" --arranque >/dev/null 2>&1 || rc=$?
espera "Release sin publicar: --arranque termina sin esperar" "$rc" 0
contiene "Release sin publicar: lo dice en el registro" "todavía no está publicado" "$R/var/log/lazaro-repositorio.log"
[ -s "$L/APKINDEX.tar.gz" ] && ok "Release sin publicar: el repositorio anterior sigue" || mal "Release sin publicar: perdió el repositorio"
# Lo mismo sin curl, con el wget de busybox: la Completa no trae curl y
# el 404 solo se ve en el mensaje (GT 740, 8 de diciembre de 2026: media
# hora de reintentos en cada arranque).
mkdir -p "$TMP/bin404w"
cat > "$TMP/bin404w/wget" <<'EOF'
#!/bin/sh
echo "wget: server returned error: HTTP/1.1 404 Not Found" >&2
exit 1
EOF
chmod +x "$TMP/bin404w/wget"
rc=0
PATH="$TMP/bin404w:$PATH" env LAZARO_REPO_SIN_CURL=1 LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="https://ejemplo.invalido/repo" \
	timeout 20 sh "$REPO_PROG" --sincronizar 2>/dev/null || rc=$?
espera "Release sin publicar, sin curl: --sincronizar sale con 3" "$rc" 3
: > "$R/var/log/lazaro-repositorio.log"
rc=0
PATH="$TMP/bin404w:$PATH" env LAZARO_REPO_SIN_CURL=1 LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="https://ejemplo.invalido/repo" \
	timeout 20 sh "$REPO_PROG" --arranque >/dev/null 2>&1 || rc=$?
espera "Release sin publicar, sin curl: --arranque termina sin esperar" "$rc" 0
contiene "Release sin publicar, sin curl: lo dice en el registro" "todavía no está publicado" "$R/var/log/lazaro-repositorio.log"
# Sin internet de verdad (wget falla sin 404): sigue siendo un error
# común, que se reintenta.
cat > "$TMP/bin404w/wget" <<'EOF'
#!/bin/sh
echo "wget: bad address 'github.com'" >&2
exit 1
EOF
rc=0
PATH="$TMP/bin404w:$PATH" env LAZARO_REPO_SIN_CURL=1 LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="https://ejemplo.invalido/repo" \
	timeout 20 sh "$REPO_PROG" --sincronizar 2>/dev/null || rc=$?
espera "sin curl y sin internet: --sincronizar sale con 1" "$rc" 1
[ -s "$L/APKINDEX.tar.gz" ] && ok "sin curl: el repositorio anterior sigue" || mal "sin curl: perdió el repositorio"

# --- Repositorio: índice con nombres tramposos ------------------------------------
# Antes de que apk revise la firma, los nombres del índice se usan para
# guardar archivos como administrador: uno con "../" no se acepta.
mkdir -p "$TMP/trampa/indice"
printf 'C:Q1abc=\nP:lazaro-herramientas\nV:0.1-r502/../../../../trampa\n\n' > "$TMP/trampa/indice/APKINDEX"
(cd "$TMP/trampa/indice" && tar -czf "$TMP/trampa/APKINDEX.tar.gz" APKINDEX)
mkdir -p "$TMP/trampa/0.1-r502" && : > "$TMP/trampa/lazaro-herramientas-0.1-r502" &&
	printf 'malo\n' > "$TMP/trampa/trampa.apk"
# Tiene que rechazarse por el nombre, antes de descargar nada (no porque
# la descarga falle).
if trampa="$(env LAZARO_REPO_RAIZ="$R" LAZARO_REPO_URL="file://$TMP/trampa" sh "$REPO_PROG" --sincronizar 2>&1)"; then
	mal "índice tramposo: lo aceptó"
elif printf '%s' "$trampa" | grep -q 'nombres no válidos'; then
	ok "índice tramposo: no se usa"
else
	mal "índice tramposo: falló por otra cosa: $trampa"
fi
[ ! -e "$R/trampa.apk" ] && [ ! -e "$R/var/trampa.apk" ] && [ -s "$L/lazaro-herramientas-0.1-r501.apk" ] &&
	ok "índice tramposo: no escribió fuera y el repositorio anterior sigue" || mal "índice tramposo: escribió fuera o perdió el repositorio"

# --- Repositorio: ISO en desarrollo más nueva que la versión publicada ------------
# Las herramientas solo se publican con las versiones: un sistema
# instalado desde una ISO en desarrollo (nivel 600) no cambia las suyas
# por las publicadas (r501), que son más viejas.
cp "$R/lib/apk/db/installed" "$TMP/installed.antes"
: > "$R/lib/apk/db/installed"
echo 'LAZARO_NIVEL="600"' > "$R/usr/share/lazaro/version.env"
: > "$ANOTA"
salida="$(lr --activar 2>&1)" || mal "nivel: activar terminó con error: $salida"
case "$salida" in *LAZARO-REPOSITORIO-ESPERA-VERSION*) ok "nivel: espera a la próxima versión" ;; *) mal "nivel: no esperó: $salida" ;; esac
grep -q 'apk add lazaro-herramientas' "$ANOTA" && mal "nivel: instaló herramientas más viejas" || ok "nivel: no instala herramientas más viejas"
# Ni siquiera lo baja: con una conexión que se corta, el informe decía
# "¿Hay internet?" en vez de "llega con la próxima versión".
[ ! -e "$L/lazaro-herramientas-0.1-r501.apk" ] && ok "nivel: no baja las herramientas más viejas" || mal "nivel: bajó las herramientas más viejas"
contiene "nivel: lo anota" "se instalan con la próxima versión" "$R/var/log/lazaro-repositorio.log"
echo 'LAZARO_NIVEL="501"' > "$R/usr/share/lazaro/version.env"
: > "$ANOTA"
lr --activar >/dev/null 2>&1 || mal "nivel igual: activar terminó con error"
contiene "nivel igual: instala la versión publicada" "apk add lazaro-herramientas@lazaro" "$ANOTA"
[ -s "$L/lazaro-herramientas-0.1-r501.apk" ] && ok "nivel igual: baja las herramientas" || mal "nivel igual: no bajó las herramientas"
rm -f "$R/usr/share/lazaro/version.env"
cp "$TMP/installed.antes" "$R/lib/apk/db/installed"

lk() { # UNAME ARGS...
	u="$1"; shift
	env LAZARO_KERNEL_RAIZ="$R" LAZARO_KERNEL_UNAME="$u" LAZARO_REPO_PROG="$TMP/bin/lr" sh "$PROG" "$@"
}
LTS="gnulinux-advanced-0f1e2d3c-aaaa-bbbb-cccc-1234567890ab>gnulinux-lts-advanced-0f1e2d3c-aaaa-bbbb-cccc-1234567890ab"
LAZ="gnulinux-advanced-0f1e2d3c-aaaa-bbbb-cccc-1234567890ab>gnulinux-lazaro-advanced-0f1e2d3c-aaaa-bbbb-cccc-1234567890ab"

# --- Instalar ---------------------------------------------------------------------
: > "$ANOTA"
salida="$(lk 6.18.59-0-lts --instalar 2>&1)" || mal "instalar terminó con error: $salida"
case "$salida" in *LAZARO-KERNEL-INSTALADO*) ok "instalar: responde instalado" ;; *) mal "instalar: $salida" ;; esac
[ -s "$L/linux-lazaro-6.18.59-r0.apk" ] && ok "instalar: descargó el paquete" || mal "instalar: no descargó el paquete"
[ ! -e "$L/linux-lazaro-dev-6.18.59-r0.apk" ] && ok "instalar: sin cabeceras (no hay akms)" || mal "instalar: bajó las cabeceras sin akms"
contiene "instalar: GRUB_DEFAULT=saved" "GRUB_DEFAULT=saved" "$R/etc/default/grub"
contiene "instalar: apk add linux-lazaro@lazaro" "apk add linux-lazaro@lazaro" "$ANOTA"
contiene "instalar: el de Alpine sigue por defecto" "grub-set-default $LTS" "$ANOTA"
contiene "instalar: el Lázaro arranca una vez de prueba" "grub-reboot $LAZ" "$ANOTA"
espera "instalar: estado prueba" "$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")" prueba
[ -L "$R/etc/runlevels/default/lazaro-kernel" ] && ok "instalar: servicio en el arranque" || mal "instalar: falta el servicio"
[ -x "$R/etc/apk/commit_hooks.d/lazaro-kernel.hook" ] && ok "instalar: gancho de apk" || mal "instalar: falta el gancho de apk"
# Instalar dos veces no duplica el repositorio ni el bloque.
lk 6.18.59-0-lts --instalar >/dev/null 2>&1 || true
espera "instalar dos veces: un solo repositorio" "$(grep -c '^@lazaro' "$R/etc/apk/repositories")" 1
espera "instalar dos veces: un solo bloque" "$(grep -c 'lazaro-kernel: inicio' "$R/etc/default/grub")" 1

# --- Arranque de prueba que falla: arrancó el de Alpine ---------------------------
: > "$ANOTA"
espera "prueba fallida: aviso" "$(lk 6.18.59-0-lts --arranque)" LAZARO-KERNEL-FALLO
espera "prueba fallida: estado fallo" "$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")" fallo
[ -s "$ANOTA" ] && mal "prueba fallida: tocó GRUB ($(cat "$ANOTA"))" || ok "prueba fallida: GRUB sigue con el de Alpine"

# --- Arranque de prueba bien -----------------------------------------------------
lk 6.18.59-0-lts --instalar >/dev/null 2>&1
: > "$ANOTA"
espera "prueba bien: confirmado" "$(lk 6.18.59-0-lazaro --arranque)" LAZARO-KERNEL-CONFIRMADO
contiene "prueba bien: el Lázaro queda por defecto" "grub-set-default $LAZ" "$ANOTA"
espera "prueba bien: estado activo" "$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")" activo
: > "$ANOTA"
espera "ya confirmado: el servicio no hace nada" "$(lk 6.18.59-0-lazaro --arranque)" ""
[ -s "$ANOTA" ] && mal "ya confirmado: volvió a tocar GRUB ($(cat "$ANOTA"))" || ok "ya confirmado: no vuelve a tocar GRUB"

# --- Actualización: el gancho de apk vuelve a probar ---------------------------
: > "$ANOTA"
espera "sin cambios: el gancho no hace nada" "$(lk 6.18.59-0-lazaro --nueva-version)" ""
# apk actualizó el paquete (con una fecha vieja en /boot, como hace apk).
sed -i 's/^V:6.18.59-r0$/V:6.18.59-r1/' "$R/lib/apk/db/installed"
touch -d '2020-01-01' "$R/boot/vmlinuz-lazaro" 2>/dev/null || true
espera "kernel nuevo: vuelve a prueba" "$(lk 6.18.59-0-lazaro --nueva-version)" LAZARO-KERNEL-PRUEBA-NUEVA
contiene "kernel nuevo: el de Alpine por defecto" "grub-set-default $LTS" "$ANOTA"
contiene "kernel nuevo: el Lázaro de prueba" "grub-reboot $LAZ" "$ANOTA"

# --- Kernel nuevo publicado: la tarea diaria lo trae (está instalado) -------------
publicar "lazaro-herramientas 0.1-r501" "linux-lazaro 6.18.60-r0" "linux-lazaro-dev 6.18.60-r0"
lr --sincronizar
[ -s "$L/linux-lazaro-6.18.60-r0.apk" ] && ok "kernel nuevo: la tarea diaria lo baja" || mal "kernel nuevo: no lo bajó"
[ ! -e "$L/linux-lazaro-6.18.59-r0.apk" ] && ok "kernel nuevo: borra el viejo" || mal "kernel nuevo: dejó el viejo"

# --- Quitar ---------------------------------------------------------------------
# Si apk no puede quitar el paquete, no se toca nada más (antes quedaba el
# kernel en /boot sin GRUB_DEFAULT=saved).
: > "$TMP/apk-del-falla"
estado_antes="$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")"
if lk 6.18.60-0-lazaro --quitar >/dev/null 2>&1; then mal "quitar: con apk fallando dijo que quitó"; else ok "quitar: si apk falla, avisa"; fi
[ -e "$R/boot/vmlinuz-lazaro" ] && grep -q 'GRUB_DEFAULT=saved' "$R/etc/default/grub" &&
	[ "$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")" = "$estado_antes" ] &&
	ok "quitar: si apk falla, todo queda como estaba" || mal "quitar: con apk fallando cambió la configuración"
rm -f "$TMP/apk-del-falla"
: > "$ANOTA"
salida="$(lk 6.18.60-0-lazaro --quitar 2>&1)" || mal "quitar terminó con error: $salida"
contiene "quitar: el de Alpine por defecto" "grub-set-default $LTS" "$ANOTA"
contiene "quitar: desinstala (solo lo instalado)" "apk del linux-lazaro" "$ANOTA"
espera "quitar: GRUB como estaba" "$(cat "$R/etc/default/grub")" "$(printf 'GRUB_TIMEOUT=2\nGRUB_CMDLINE_LINUX_DEFAULT="quiet"')"
contiene "quitar: el repositorio sigue (herramientas)" "@lazaro" "$R/etc/apk/repositories"
[ ! -e "$R/etc/runlevels/default/lazaro-kernel" ] && [ ! -e "$R/etc/apk/commit_hooks.d/lazaro-kernel.hook" ] \
	&& ok "quitar: sin servicio ni gancho" || mal "quitar: quedó el servicio o el gancho"
espera "quitar: estado no" "$(sed -n 's/^ESTADO=//p' "$R/etc/lazaro/kernel.conf")" no
lr --sincronizar
[ ! -e "$L/linux-lazaro-6.18.60-r0.apk" ] && [ -s "$L/lazaro-herramientas-0.1-r501.apk" ] &&
	ok "quitar: la tarea diaria ya no baja el kernel" || mal "quitar: el kernel sigue en el repositorio local"
grep -q lazaro "$R/boot/grub/grub.cfg" && mal "quitar: el menú sigue con el Lázaro" || ok "quitar: el menú solo tiene el de Alpine"

# --- Repositorio: el complemento de Dolphin, solo donde está Dolphin -----------------
publicar "lazaro-herramientas 0.1-r501" "linux-lazaro 6.18.60-r0" "linux-lazaro-dev 6.18.60-r0" "lazaro-nubes-dolphin 0.20261225-r0"
lr --sincronizar
[ ! -e "$L/lazaro-nubes-dolphin-0.20261225-r0.apk" ] && ok "Dolphin: sin él, el complemento de Lázaro Nubes no se baja" || mal "Dolphin: bajó el complemento sin Dolphin"
printf 'P:dolphin\nV:26.08.3-r0\n\n' >> "$R/lib/apk/db/installed"
lr --sincronizar
[ -s "$L/lazaro-nubes-dolphin-0.20261225-r0.apk" ] && ok "Dolphin: con él, se baja" || mal "Dolphin: no bajó el complemento de Lázaro Nubes"

# --- Repositorio: 32 bits (x86) lee su propio índice --------------------------------
# Una Release no tiene carpetas: el índice de x86 se publica aparte, como
# APKINDEX-x86.tar.gz, con las mismas herramientas y sin el kernel.
R32="$TMP/sistema32"
mkdir -p "$R32/etc/apk" "$R32/lib/apk/db"
: > "$R32/lib/apk/db/installed"
echo x86 > "$R32/etc/apk/arch"
echo "https://dl-cdn.alpinelinux.org/alpine/v3.24/main" > "$R32/etc/apk/repositories"
(cd "$TMP/indice" && printf 'C:Q1abc=\nP:lazaro-herramientas\nV:0.1-r501\n\n' > APKINDEX && tar -czf "$PUB/APKINDEX-x86.tar.gz" APKINDEX)
publicar "lazaro-herramientas 0.1-r501" "linux-lazaro 6.18.60-r0" "linux-lazaro-dev 6.18.60-r0"
env LAZARO_REPO_RAIZ="$R32" LAZARO_REPO_URL="file://$PUB" sh "$REPO_PROG" --sincronizar >/dev/null 2>&1 ||
	mal "32 bits: sincronizar terminó con error"
L32="$R32/var/lib/lazaro-repositorio/x86"
[ -s "$L32/APKINDEX.tar.gz" ] && [ -s "$L32/lazaro-herramientas-0.1-r501.apk" ] &&
	ok "32 bits: baja las herramientas con el índice de x86" || mal "32 bits: no bajó las herramientas"
espera "32 bits: guarda el índice de x86" "$(tar -xzOf "$L32/APKINDEX.tar.gz" APKINDEX | grep -c '^P:')" 1
rm -f "$PUB/APKINDEX-x86.tar.gz"
if env LAZARO_REPO_RAIZ="$R32" LAZARO_REPO_URL="file://$PUB" sh "$REPO_PROG" --sincronizar 2>/dev/null; then
	mal "32 bits: usó el índice de 64 bits"
else
	ok "32 bits: nunca usa el índice de 64 bits"
fi

# --- Repositorio: la versión de Alpine del equipo ----------------------------------
# La Release es la de la versión de Alpine que el equipo tiene hoy, no la
# de la ISO: un equipo instalado con 3.24 que saltó a 3.25 baja repo-v3.25.
RV="$TMP/version"
mkdir -p "$RV/etc/apk" "$RV/usr/share/lazaro" "$RV/lib/apk/db"
: > "$RV/lib/apk/db/installed"
echo x86_64 > "$RV/etc/apk/arch"
echo "https://dl-cdn.alpinelinux.org/alpine/v3.24/main" > "$RV/etc/apk/repositories"
rv() { env LAZARO_REPO_RAIZ="$RV" LAZARO_REPO_PROYECTO="file://$TMP/releases" sh "$REPO_PROG" "$@"; }
echo 'ALPINE_BRANCH="v3.24"' > "$RV/usr/share/lazaro/version.env"
echo 3.24.2 > "$RV/etc/alpine-release"
espera "versión: recién instalado, la de la ISO" "$(rv --rama)" v3.24
echo 3.25.0 > "$RV/etc/alpine-release"
espera "versión: después de saltar a 3.25, la del sistema" "$(rv --rama)" v3.25
echo 'ALPINE_BRANCH=edge' > "$RV/usr/share/lazaro/version.env"
echo 3.26_alpha20261201 > "$RV/etc/alpine-release"
espera "versión: una ISO de edge sigue en edge" "$(rv --rama)" edge
rm -f "$RV/usr/share/lazaro/version.env"
espera "versión: sin version.env, la del sistema" "$(rv --rama)" edge
echo 3.25.1 > "$RV/etc/alpine-release"
espera "versión: sin version.env, la del sistema (estable)" "$(rv --rama)" v3.25
rm -f "$RV/etc/alpine-release"
espera "versión: sin datos, la de esta versión de Lázaro" "$(rv --rama)" "$(sed -n 's/^ALPINE_BRANCH="\${ALPINE_BRANCH:-\(.*\)}"$/\1/p' "$DIR/config.env")"

echo 'ALPINE_BRANCH="v3.24"' > "$RV/usr/share/lazaro/version.env"
echo 3.25.0 > "$RV/etc/alpine-release"
LV="$RV/var/lib/lazaro-repositorio/x86_64"
mkdir -p "$TMP/releases/repo-v3.24"
cp "$PUB"/APKINDEX.tar.gz "$PUB"/lazaro-herramientas-*.apk "$TMP/releases/repo-v3.24/"
rv --sincronizar 2>/dev/null && [ -s "$LV/APKINDEX.tar.gz" ] &&
	ok "versión: si repo-v3.25 todavía no está, usa la de la ISO" || mal "versión: no usó repo-v3.24 de respaldo"
contiene "versión: lo anota en el registro" "se prueba con repo-v3.24" "$RV/var/log/lazaro-repositorio.log"
# Con la Release de respaldo (otra versión de Alpine) solo sirven las
# herramientas: el kernel Lázaro de 3.24 no se baja en un sistema 3.25,
# aunque esté instalado, y --con-kernel no sigue.
printf 'P:linux-lazaro\nV:6.18.50-r0\n\n' >> "$RV/lib/apk/db/installed"
rv --sincronizar 2>/dev/null && [ ! -e "$LV/linux-lazaro-6.18.59-r0.apk" ] &&
	ok "versión: con la de respaldo no baja el kernel de otra versión de Alpine" || mal "versión: con la de respaldo bajó el kernel de otra versión"
rc=0
rv --sincronizar --con-kernel 2>/dev/null || rc=$?
espera "versión: con la de respaldo, --con-kernel avisa que falta publicarlo" "$rc" 3
: > "$RV/lib/apk/db/installed"
mkdir -p "$TMP/releases/repo-v3.25"
(cd "$TMP/indice" && printf 'C:Q1abc=\nP:lazaro-herramientas\nV:0.2-r1\n\n' > APKINDEX && tar -czf "$TMP/releases/repo-v3.25/APKINDEX.tar.gz" APKINDEX)
echo "lazaro-herramientas 0.2-r1" > "$TMP/releases/repo-v3.25/lazaro-herramientas-0.2-r1.apk"
rv --sincronizar 2>/dev/null
[ -s "$LV/lazaro-herramientas-0.2-r1.apk" ] &&
	ok "versión: con repo-v3.25 publicada, baja de ahí" || mal "versión: no bajó de repo-v3.25"
rm -rf "$TMP/releases"
if rv --sincronizar 2>/dev/null; then
	mal "versión: sin ninguna Release, dijo que sincronizó"
else
	ok "versión: sin ninguna Release, falla sin romper nada"
fi
[ -s "$LV/lazaro-herramientas-0.2-r1.apk" ] && ok "versión: lo bajado antes se queda" || mal "versión: borró lo bajado antes"

# --- Repositorio: desactivar --------------------------------------------------------
espera "desactivar: responde" "$(lr --desactivar)" LAZARO-REPOSITORIO-DESACTIVADO
espera "desactivar: repositorios como estaban" "$(cat "$R/etc/apk/repositories")" "https://dl-cdn.alpinelinux.org/alpine/v3.24/main"
[ ! -e "$R/etc/runlevels/default/lazaro-repositorio" ] && [ ! -e "$R/etc/periodic/daily/lazaro-repositorio" ] &&
	ok "desactivar: sin servicio ni tarea diaria" || mal "desactivar: quedó el servicio o la tarea"

echo
if [ "$fallos" -eq 0 ]; then
	echo "Repositorio y kernel Lázaro: $n comprobaciones bien."
else
	echo "Repositorio y kernel Lázaro: $fallos de $n comprobaciones fallaron." >&2
	exit 1
fi
