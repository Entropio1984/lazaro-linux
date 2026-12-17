#!/bin/sh
# Prueba lazaro-usuarios (botón "Cuentas de usuario" de la Bienvenida)
# sin ventanas ni ser administrador, con un /etc/passwd y un /etc/group de
# mentira y adduser, chpasswd, addgroup... simulados:
#   - qué cuentas muestra y qué nombre de usuario sugiere;
#   - crear cuentas como el instalador (mismos grupos), con la contraseña
#     siempre por la entrada estándar, nunca en los argumentos;
#   - cambiar contraseñas (la propia con passwd), tipo de cuenta e inicio
#     automático;
#   - eliminar cuentas guardando o borrando sus archivos;
#   - que nunca quede el equipo sin administrador, ni se elimine la cuenta
#     propia o una con la sesión abierta;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
#
#   pruebas/usuarios.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-usuarios"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE
export LANG=C

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

S="$TMP/sistema"
B="$TMP/bin"
mkdir -p "$S/etc/lazaro" "$S/home/ana" "$S/home/pedro" "$S/etc/init.d" "$TMP/proc" "$B"
cat > "$S/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/ash
daemon:x:2:2:daemon:/sbin:/sbin/nologin
ana:x:1000:1000:Ana Gómez:/home/ana:/bin/ash
pedro:x:1001:1001:Pedro Ruiz,,,:/home/pedro:/bin/ash
nobody:x:65534:65534:nobody:/:/sbin/nologin
EOF
cat > "$S/etc/group" <<'EOF'
root:x:0:root
wheel:x:10:root,ana
audio:x:18:ana,pedro
video:x:27:ana,pedro
netdev:x:28:ana,pedro
input:x:23:ana,pedro
plugdev:x:24:ana,pedro
lp:x:7:ana,pedro
users:x:100:ana,pedro
ana:x:1000:
pedro:x:1001:
EOF
echo "documento" > "$S/home/pedro/carta.txt"

# Las órdenes del sistema, de mentira: anotan cómo las llamaron (sin la
# entrada estándar) y cambian los archivos de mentira.
cat > "$B/adduser" <<'EOF'
#!/bin/sh
echo "adduser $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
nombre=""; while [ $# -gt 1 ]; do case "$1" in -g) nombre="$2"; shift 2 ;; -s) shift 2 ;; -D) shift ;; *) shift ;; esac; done
u="$1"; uid=$(awk -F: '$3>=1000 && $3<60000 {if ($3>m) m=$3} END {print (m ? m+1 : 1000)}' "$LAZARO_USUARIOS_SISTEMA/etc/passwd")
echo "$u:x:$uid:$uid:$nombre:/home/$u:/bin/ash" >> "$LAZARO_USUARIOS_SISTEMA/etc/passwd"
echo "$u:x:$uid:" >> "$LAZARO_USUARIOS_SISTEMA/etc/group"
mkdir -p "$LAZARO_USUARIOS_SISTEMA/home/$u"
EOF
# FALLA=... hace fallar una orden, para probar qué pasa entonces.
cat > "$B/chpasswd" <<'EOF'
#!/bin/sh
echo "chpasswd $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
l="$(cat)"
[ "${FALLA:-}" = chpasswd-root ] && [ "${l%%:*}" = root ] && exit 1
echo "$l" >> "$LAZARO_USUARIOS_SISTEMA/../claves.txt"
EOF
cat > "$B/addgroup" <<'EOF'
#!/bin/sh
echo "addgroup $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
[ "${FALLA:-}" = "addgroup $2" ] && exit 1
g="$LAZARO_USUARIOS_SISTEMA/etc/group"
awk -F: -v OFS=: -v u="$1" -v g="$2" '$1==g { $4 = ($4=="" ? u : $4 "," u) } { print }' "$g" > "$g.n" && mv "$g.n" "$g"
EOF
cat > "$B/delgroup" <<'EOF'
#!/bin/sh
echo "delgroup $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
[ -n "${LENTO:-}" ] && sleep 1
g="$LAZARO_USUARIOS_SISTEMA/etc/group"
awk -F: -v OFS=: -v u="$1" -v g="$2" '$1==g { n=split($4,m,","); s=""; for (i=1;i<=n;i++) if (m[i]!=u) s=(s=="" ? m[i] : s "," m[i]); $4=s } { print }' "$g" > "$g.n" && mv "$g.n" "$g"
EOF
cat > "$B/deluser" <<'EOF'
#!/bin/sh
echo "deluser $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
[ "${FALLA:-}" = deluser ] && exit 1
for u; do :; done
p="$LAZARO_USUARIOS_SISTEMA/etc/passwd"; g="$LAZARO_USUARIOS_SISTEMA/etc/group"
grep -v "^$u:" "$p" > "$p.n" && mv "$p.n" "$p"
awk -F: -v OFS=: -v u="$u" '$1==u { next } { n=split($4,m,","); s=""; for (i=1;i<=n;i++) if (m[i]!=u) s=(s=="" ? m[i] : s "," m[i]); $4=s; print }' "$g" > "$g.n" && mv "$g.n" "$g"
EOF
cat > "$B/smbpasswd" <<'EOF'
#!/bin/sh
echo "smbpasswd $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
EOF
cat > "$B/su" <<'EOF'
#!/bin/sh
echo "su $*" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
EOF
cat > "$B/xdg-user-dirs-update" <<'EOF'
#!/bin/sh
EOF
cat > "$B/lazaro-autologin" <<'EOF'
#!/bin/sh
echo "lazaro-autologin [$(cat "$LAZARO_USUARIOS_SISTEMA/etc/lazaro/autologin" 2>/dev/null)]" >> "$LAZARO_USUARIOS_SISTEMA/../ordenes.txt"
[ "${FALLA:-}" = autologin ] && [ -s "$LAZARO_USUARIOS_SISTEMA/etc/lazaro/autologin" ] && { echo "no hay pantalla de inicio"; exit 1; }
exit 0
EOF
# passwd: pide la actual (debe ser "vieja") y dos veces la nueva.
cat > "$B/passwd" <<'EOF'
#!/bin/sh
# Como el de verdad, necesita una terminal propia (/dev/tty).
{ [ -t 0 ] && : < /dev/tty; } 2>/dev/null || { echo "passwd: sin terminal"; exit 1; }
echo "Changing password for ana"
printf 'Current password: '; read -r a
printf 'New password: '; read -r b
printf 'Retype new password: '; read -r c
[ "$a" = vieja ] || { echo "passwd: Authentication token manipulation error"; exit 1; }
[ "$b" = "debil" ] && { echo "Bad password: too weak"; exit 1; }
[ "$b" = "$c" ] || { echo "passwd: password mismatch"; exit 1; }
echo "$b" > "$LAZARO_USUARIOS_SISTEMA/../propia.txt"
echo "passwd: password updated successfully"
EOF
chmod +x "$B"/*
echo "#!/sbin/openrc-run" > "$S/etc/init.d/lazaro-autologin"

export LAZARO_USUARIOS_SISTEMA="$S" LAZARO_USUARIOS_PROC="$TMP/proc" LAZARO_USUARIOS_LOG="$TMP/usuarios.log"
export LAZARO_USUARIOS_AUTOLOGIN="$B/lazaro-autologin"
us() { python3 "$PROG" "$@"; }
raiz() { LAZARO_USUARIOS_PATH="$B:/usr/bin:/bin" PKEXEC_UID=1000 python3 "$PROG" --raiz "$@"; }
ordenes() { cat "$TMP/ordenes.txt" 2>/dev/null; }
limpiar_ordenes() { rm -f "$TMP/ordenes.txt" "$TMP/claves.txt"; }
miembros() { awk -F: -v g="$1" '$1==g {print $4}' "$S/etc/group"; }

# 1. Qué cuentas muestra.
us --lista > "$TMP/lista.txt"
es "solo las cuentas de personas" '[ "$(cut -f1 "$TMP/lista.txt" | tr "\n" " ")" = "ana pedro " ]'
es "ana es administradora, pedro no" 'grep -q "^ana	Ana Gómez	admin" "$TMP/lista.txt" && grep -q "^pedro	Pedro Ruiz	estandar" "$TMP/lista.txt"'
es "el nombre sin las comas del final" '! grep -q "Pedro Ruiz," "$TMP/lista.txt"'
es "sin inicio automático, nadie" '! grep -q "	auto	" "$TMP/lista.txt"'

# 2. Nombre de usuario sugerido.
es "sugiere sin tildes ni mayúsculas (José Pérez → jose)" '[ "$(us --sugerir "José Pérez")" = jose ]'
es "si ya existe, le pone un número (Ana María → ana2)" '[ "$(us --sugerir "Ana María")" = ana2 ]'
es "tampoco usa el nombre de un grupo (Audio → audio2)" '[ "$(us --sugerir "Audio")" = audio2 ]'
es "sin letras, uno genérico" '[ "$(us --sugerir "123")" = persona ]'

# 3. Crear: lo que no sirve se rechaza antes de tocar nada.
rechaza() { rc=0; printf 'clave\n' | raiz crear "$@" > "$TMP/sal.txt" 2>&1 || rc=$?; [ "$rc" != 0 ] && ! grep -q adduser "$TMP/ordenes.txt" 2>/dev/null; }
es "rechaza un usuario con mayúsculas" 'rechaza Laura "Laura" estandar'
es "rechaza un usuario que empieza con número" 'rechaza 1laura "Laura" estandar'
es "rechaza un usuario con espacios o ;" 'rechaza "la;ura" "Laura" estandar'
es "rechaza un usuario que ya existe" 'rechaza pedro "Otro Pedro" estandar'
es "rechaza el nombre de un grupo" 'rechaza wheel "Rueda" estandar'
es "rechaza dos puntos en el nombre completo" 'rechaza laura "Laura: Díaz" estandar'
es "rechaza un tipo de cuenta raro" 'rechaza laura "Laura" root'
rc=0
printf '' | raiz crear laura "Laura Díaz" estandar > /dev/null 2>&1 || rc=$?
es "sin contraseña no crea nada" '[ "$rc" != 0 ] && ! grep -q adduser "$TMP/ordenes.txt" 2>/dev/null'

printf 'secreta 1\n' | raiz crear laura "Laura Díaz" estandar > /dev/null 2>&1
es "crea como el instalador (adduser -D -g ... -s /bin/ash)" 'grep -qx "adduser -D -g Laura Díaz -s /bin/ash laura" "$TMP/ordenes.txt"'
es "la contraseña va por la entrada de chpasswd" 'grep -qx "laura:secreta 1" "$TMP/claves.txt"'
es "la contraseña nunca va en los argumentos ni en el registro" '! grep -q "secreta" "$TMP/ordenes.txt" && ! grep -q "secreta" "$TMP/usuarios.log"'
es "con los mismos grupos que el instalador" 'for g in audio video netdev input plugdev lp users; do miembros $g | tr , "\n" | grep -qx laura || exit 1; done'
es "usuario estándar: sin wheel" '! miembros wheel | tr , "\n" | grep -qx laura'
es "crea sus carpetas personales como ella" 'grep -q "^su -s /bin/sh laura -c" "$TMP/ordenes.txt"'
es "carpetas personales en su idioma: sin el LC_ALL=C de las órdenes" 'grep -q "^su -s /bin/sh laura -c unset LC_ALL LC_MESSAGES; HOME=" "$TMP/ordenes.txt"'
es "queda en el registro" 'grep -q "creada la cuenta laura (estandar)" "$TMP/usuarios.log"'
limpiar_ordenes
echo "lpadmin:x:107:" >> "$S/etc/group"
printf 'otra\n' | raiz crear marta "Marta" admin > /dev/null 2>&1
es "administradora: wheel, y lpadmin si hay impresión" 'miembros wheel | tr , "\n" | grep -qx marta && miembros lpadmin | tr , "\n" | grep -qx marta'
es "sin lpadmin para los estándar" '! miembros lpadmin | tr , "\n" | grep -qx laura'
rc=0
printf 'otra\n' | FALLA="addgroup wheel" raiz crear rosa "Rosa" admin > "$TMP/sal.txt" 2>&1 || rc=$?
es "si no puede ser administradora, no queda una cuenta a medias" '[ "$rc" != 0 ] && ! grep -q "^rosa:" "$S/etc/passwd" && grep -q "administradora" "$TMP/sal.txt"'
us --lista > "$TMP/lista.txt"
es "aparecen en la lista" 'grep -q "^laura	Laura Díaz	estandar" "$TMP/lista.txt" && grep -q "^marta	Marta	admin" "$TMP/lista.txt"'

# 4. Contraseñas.
limpiar_ordenes
printf 'nueva\n' | raiz clave pedro > /dev/null 2>&1
es "cambia la de otra cuenta por la entrada de chpasswd" 'grep -qx "pedro:nueva" "$TMP/claves.txt" && ! grep -q nueva "$TMP/ordenes.txt"'
limpiar_ordenes
printf 'de-ana\n' | raiz clave ana --root > /dev/null 2>&1
es "administradora: la misma también para root" 'grep -qx "ana:de-ana" "$TMP/claves.txt" && grep -qx "root:de-ana" "$TMP/claves.txt"'
limpiar_ordenes
rc=0
printf 'otra-mas\n' | FALLA=chpasswd-root raiz clave ana --root > "$TMP/sal.txt" 2>&1 || rc=$?
es "si la de root falla, dice que la de la cuenta sí cambió" '[ "$rc" != 0 ] && grep -qx "ana:otra-mas" "$TMP/claves.txt" && grep -q "ana sí cambió, pero la de root no" "$TMP/sal.txt"'
limpiar_ordenes
rc=0
printf 'x\n' | raiz clave pedro --root > /dev/null 2>&1 || rc=$?
es "un usuario estándar no puede dársela a root" '[ "$rc" != 0 ] && ! grep -q "^root:" "$TMP/claves.txt" 2>/dev/null'
rc=0
printf 'x\n' | raiz clave root > /dev/null 2>&1 || rc=$?
es "no toca cuentas del sistema (root)" '[ "$rc" != 0 ] && [ ! -s "$TMP/claves.txt" ]'
rc=0
printf 'x\n' | raiz clave nadie > /dev/null 2>&1 || rc=$?
es "ni cuentas que no existen" '[ "$rc" != 0 ]'

# La propia, con passwd y sin ser administrador.
propia() { LAZARO_USUARIOS_PASSWD="$B/passwd" python3 -c 'import importlib.machinery as m, importlib.util as u, sys
cargador = m.SourceFileLoader("us", sys.argv[1])
mod = u.module_from_spec(u.spec_from_loader("us", cargador))
cargador.exec_module(mod)
rc, sal = mod.cambiar_propia(sys.argv[2], sys.argv[3], tiempo=10)
print(sal)
sys.exit(rc)' "$PROG" "$@"; }
rc=0
propia vieja "mi nueva" > "$TMP/propia-sal.txt" 2>&1 || rc=$?
es "la propia con passwd (contesta la actual y dos veces la nueva)" '[ "$rc" = 0 ] && [ "$(cat "$TMP/propia.txt")" = "mi nueva" ]'
rc=0
propia equivocada otra > "$TMP/propia-sal.txt" 2>&1 || rc=$?
es "con la actual equivocada falla y dice por qué" '[ "$rc" != 0 ] && grep -q "Authentication" "$TMP/propia-sal.txt"'
rc=0
propia vieja debil > "$TMP/propia-debil.txt" 2>&1 || rc=$?
es "si passwd la rechaza por débil, dice por qué" '[ "$rc" != 0 ] && grep -q "Bad password: too weak" "$TMP/propia-debil.txt"'
es "passwd nunca muestra las contraseñas (la terminal va sin eco)" '! grep -q -e vieja -e equivocada -e otra -e debil "$TMP/propia-sal.txt" "$TMP/propia-debil.txt"'

# 5. Tipo de cuenta.
raiz tipo pedro admin > /dev/null 2>&1
es "hacer administrador: grupo wheel (y lpadmin)" 'miembros wheel | tr , "\n" | grep -qx pedro && miembros lpadmin | tr , "\n" | grep -qx pedro'
raiz tipo pedro estandar > /dev/null 2>&1
es "quitar la administración: fuera de wheel y lpadmin" '! miembros wheel | tr , "\n" | grep -qx pedro && ! miembros lpadmin | tr , "\n" | grep -qx pedro'
raiz tipo marta estandar > /dev/null 2>&1
rc=0
raiz tipo ana estandar > "$TMP/sal.txt" 2>&1 || rc=$?
es "nunca quita al último administrador" '[ "$rc" != 0 ] && miembros wheel | tr , "\n" | grep -qx ana && grep -q "único administrador" "$TMP/sal.txt"'
# Dos ventanas a la vez quitando a los dos administradores: una espera
# a la otra, así que la segunda ve que queda uno solo.
raiz tipo pedro admin > /dev/null 2>&1
LENTO=1 raiz tipo pedro estandar > /dev/null 2>&1 &
sleep 0.3
LENTO=1 raiz tipo ana estandar > /dev/null 2>&1 || true
wait
es "dos cambios a la vez nunca dejan sin administrador" '[ -n "$(miembros wheel | tr , "\n" | grep -x -e ana -e pedro)" ]'
miembros wheel | tr , "\n" | grep -qx ana || raiz tipo ana admin > /dev/null 2>&1
raiz tipo pedro estandar > /dev/null 2>&1 || true
rc=0
raiz tipo root estandar > /dev/null 2>&1 || rc=$?
es "no toca cuentas del sistema" '[ "$rc" != 0 ]'

# 6. Inicio automático, con lazaro-autologin (como el instalador).
limpiar_ordenes
raiz autologin pedro > /dev/null 2>&1
es "escribe /etc/lazaro/autologin y llama a lazaro-autologin" '[ "$(cat "$S/etc/lazaro/autologin")" = pedro ] && grep -qx "lazaro-autologin \[pedro\]" "$TMP/ordenes.txt"'
es "enciende el servicio que lo repite en cada arranque" '[ -L "$S/etc/runlevels/default/lazaro-autologin" ]'
es "la lista dice quién entra sola" 'us --lista | grep -q "^pedro	.*	auto	"'
raiz autologin ana > /dev/null 2>&1
es "solo una cuenta entra sola" '[ "$(cat "$S/etc/lazaro/autologin")" = ana ] && [ "$(us --lista | grep -c "	auto	")" = 1 ]'
limpiar_ordenes
raiz autologin - > /dev/null 2>&1
es "nadie: borra el archivo, llama a lazaro-autologin y apaga el servicio" '[ ! -e "$S/etc/lazaro/autologin" ] && grep -qx "lazaro-autologin \[\]" "$TMP/ordenes.txt" && [ ! -L "$S/etc/runlevels/default/lazaro-autologin" ]'
raiz autologin ana > /dev/null 2>&1
rc=0
FALLA=autologin raiz autologin pedro > "$TMP/sal.txt" 2>&1 || rc=$?
es "si lazaro-autologin falla, todo vuelve a como estaba" '[ "$rc" != 0 ] && [ "$(cat "$S/etc/lazaro/autologin")" = ana ] && [ -L "$S/etc/runlevels/default/lazaro-autologin" ] && grep -q "no hay pantalla" "$TMP/sal.txt"'
raiz autologin - > /dev/null 2>&1
rc=0
FALLA=autologin raiz autologin pedro > /dev/null 2>&1 || rc=$?
es "y si no había nadie, no queda nadie ni el servicio encendido" '[ "$rc" != 0 ] && [ ! -e "$S/etc/lazaro/autologin" ] && [ ! -L "$S/etc/runlevels/default/lazaro-autologin" ]'
rc=0
raiz autologin root > /dev/null 2>&1 || rc=$?
es "nunca root ni cuentas del sistema" '[ "$rc" != 0 ] && [ ! -e "$S/etc/lazaro/autologin" ]'
# Si el equipo no tiene lazaro-autologin (no se marcó al instalar), lo
# pone desde lo que trae el paquete.
mkdir -p "$S/usr/share/lazaro"
cp "$B/lazaro-autologin" "$S/usr/share/lazaro/lazaro-autologin"
rc=0
LAZARO_USUARIOS_AUTOLOGIN="$TMP/libexec/lazaro-autologin" raiz autologin laura > /dev/null 2>&1 || rc=$?
es "sin lazaro-autologin, lo instala desde el paquete" '[ "$rc" = 0 ] && [ -x "$TMP/libexec/lazaro-autologin" ]'
raiz autologin - > /dev/null 2>&1
mv "$S/etc/init.d/lazaro-autologin" "$TMP/initd-guardado"
echo "#!/sbin/openrc-run" > "$S/usr/share/lazaro/lazaro-autologin.initd"
raiz autologin laura > /dev/null 2>&1
es "sin el servicio, también lo instala desde el paquete" '[ -x "$S/etc/init.d/lazaro-autologin" ] && [ -L "$S/etc/runlevels/default/lazaro-autologin" ]'
raiz autologin - > /dev/null 2>&1

# 7. Eliminar.
rc=0
raiz eliminar ana conservar > "$TMP/sal.txt" 2>&1 || rc=$?
es "no elimina la cuenta de quien lo pide" '[ "$rc" != 0 ] && grep -q "^ana:" "$S/etc/passwd"'
rc=0
PKEXEC_UID=1001 LAZARO_USUARIOS_PATH="$B:/usr/bin:/bin" python3 "$PROG" --raiz eliminar ana borrar > "$TMP/sal.txt" 2>&1 || rc=$?
es "ni la del último administrador" '[ "$rc" != 0 ] && grep -q "^ana:" "$S/etc/passwd" && [ -d "$S/home/ana" ]'
if [ "$(id -u)" = 0 ]; then
	mkdir -p "$TMP/proc/4321"
	chown 1002 "$TMP/proc/4321"
	rc=0
	raiz eliminar laura borrar > "$TMP/sal.txt" 2>&1 || rc=$?
	es "ni una con la sesión abierta" '[ "$rc" != 0 ] && grep -q "^laura:" "$S/etc/passwd" && grep -q "sesión abierta" "$TMP/sal.txt"'
	rm -rf "$TMP/proc/4321"
fi
rc=0
FALLA=deluser raiz eliminar pedro conservar > "$TMP/sal.txt" 2>&1 || rc=$?
es "si deluser falla, su carpeta vuelve a su lugar" '[ "$rc" != 0 ] && grep -q "^pedro:" "$S/etc/passwd" && [ -f "$S/home/pedro/carta.txt" ] && [ ! -e "$S/home/archivos-de-pedro" ]'
raiz autologin pedro > /dev/null 2>&1
raiz eliminar pedro conservar > "$TMP/sal.txt" 2>&1
es "eliminada: ya no está" '! grep -q "^pedro:" "$S/etc/passwd" && ! us --lista | grep -q "^pedro"'
es "su contraseña de Carpetas en red (Samba) también se borra" 'ordenes | grep -qx "smbpasswd -x pedro"'
es "guardar: sus archivos pasan a /home/archivos-de-pedro" '[ -f "$S/home/archivos-de-pedro/carta.txt" ] && [ ! -e "$S/home/pedro" ] && grep -qx "/home/archivos-de-pedro" "$TMP/sal.txt"'
es "si entraba sola, se apaga el inicio automático" '[ ! -e "$S/etc/lazaro/autologin" ]'
if [ "$(id -u)" != 0 ]; then
	# Sin ser root, una carpeta sin permiso de escritura no se puede vaciar.
	printf 'x\n' | raiz crear sofia "Sofía" estandar > /dev/null 2>&1
	mkdir -p "$S/home/sofia/fija" && echo "x" > "$S/home/sofia/fija/a.txt" && chmod 555 "$S/home/sofia/fija"
	rc=0
	raiz eliminar sofia borrar > "$TMP/sal.txt" 2>&1 || rc=$?
	es "si no puede borrar todo, lo dice" '[ "$rc" != 0 ] && ! grep -q "^sofia:" "$S/etc/passwd" && grep -q "quedan en /home/sofia" "$TMP/sal.txt"'
	chmod 755 "$S/home/sofia/fija"
	rm -rf "$S/home/sofia"
fi
echo "nota" > "$S/home/laura/nota.txt"
raiz eliminar laura borrar > /dev/null 2>&1
es "borrar: sus archivos también se van" '! grep -q "^laura:" "$S/etc/passwd" && [ ! -e "$S/home/laura" ]'
es "no toca las otras carpetas" '[ -d "$S/home/ana" ] && [ -d "$S/home/marta" ]'
# Una cuenta con /home como carpeta (un /etc/passwd raro): /home no se toca.
echo "rara:x:1050:1050:Rara:/home/:/bin/ash" >> "$S/etc/passwd"
echo "rara:x:1050:" >> "$S/etc/group"
raiz eliminar rara borrar > /dev/null 2>&1 || true
es "nunca borra /home entero" '[ -d "$S/home" ] && [ -d "$S/home/ana" ] && ! grep -q "^rara:" "$S/etc/passwd"'
mkdir -p "$S/srv/beto"
echo "beto:x:1051:1051:Beto:/srv/beto:/bin/ash" >> "$S/etc/passwd"
echo "beto:x:1051:" >> "$S/etc/group"
rc=0
raiz eliminar beto borrar > "$TMP/sal.txt" 2>&1 || rc=$?
es "una carpeta fuera de /home no se toca, y lo dice" '[ "$rc" != 0 ] && [ -d "$S/srv/beto" ] && ! grep -q "^beto:" "$S/etc/passwd" && grep -q "/srv/beto no se tocó" "$TMP/sal.txt"'
rc=0
raiz eliminar root borrar > /dev/null 2>&1 || rc=$?
es "nunca elimina cuentas del sistema" '[ "$rc" != 0 ] && grep -q "^root:" "$S/etc/passwd"'
rc=0
raiz borrar-todo > /dev/null 2>&1 || rc=$?
es "--raiz rechaza órdenes desconocidas" '[ "$rc" = 2 ]'

# 8. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas" 'grep -qw "lazaro-usuarios" "$DIR/repo/herramientas.sh"'
es "menú con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-usuarios|Exec=/usr/local/sbin/lazaro-usuarios|" "$DIR/repo/herramientas.sh" && grep -q "s|^Exec=lazaro-usuarios|Exec=/usr/local/sbin/lazaro-usuarios|" "$DIR/live/usr/sbin/lazaro-instalar"'
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-usuarios" "$DIR/live/usr/sbin/lazaro-instalar"'
es "lazaro-autologin llega aunque no se marque al instalar" \
	'grep -q "usr/share/lazaro/lazaro-autologin" "$DIR/live/usr/sbin/lazaro-instalar" && grep -q "lazaro-autologin" "$DIR/repo/herramientas.sh" && grep -q "libexec/lazaro/lazaro-autologin" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-install" && grep -q "libexec/lazaro/lazaro-autologin" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-upgrade"'
es "el paquete no enciende el inicio automático por su cuenta" \
	'! grep -q "runlevels/default/lazaro-autologin" "$DIR/paquetes/lazaro-herramientas/lazaro-herramientas.post-install"'
es "menú: Cuentas de usuario" 'grep -qx "Name=Cuentas de usuario" "$DIR/live/usr/share/lazaro/lazaro-usuarios.desktop" && grep -qx "Exec=lazaro-usuarios" "$DIR/live/usr/share/lazaro/lazaro-usuarios.desktop"'
es "botón de la Bienvenida, solo en el sistema instalado" 'grep -qx "Ejecutar=lazaro-usuarios" "$DIR/live/usr/share/lazaro/bienvenida/funciones/33-usuarios.conf" && grep -qx "Donde=instalado" "$DIR/live/usr/share/lazaro/bienvenida/funciones/33-usuarios.conf"'
es "el diagnóstico junta su registro" 'grep -q "lazaro-usuarios.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "capturas para el manual" 'grep -q "foto usuarios " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
