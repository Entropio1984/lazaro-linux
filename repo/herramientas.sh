#!/bin/sh
# Arma el paquete lazaro-herramientas con los programas de Lázaro que van
# al sistema instalado, firmado como el resto del repositorio de Lázaro.
#
#   ./repo/herramientas.sh            En cualquier Linux con Docker.
#   ./repo/herramientas.sh --dentro   Lo que corre dentro del contenedor.
#
# LAZARO_REL: número de la versión del paquete (pkgrel). En GitHub es la
# cantidad de cambios de lazaro-linux, así cada cambio es una
# actualización. Resultado: salida/herramientas/x86_64/.

set -eu

LAZARO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$LAZARO_DIR/lib.sh"
SALIDA="${SALIDA:-$LAZARO_DIR/salida/herramientas}"
LAZARO_REL="${LAZARO_REL:-0}"

msg() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" != "--dentro" ]; then
	mkdir -p "$SALIDA"
	exec docker run --rm \
		-e ALPINE_BRANCH -e ALPINE_ARCH -e ALPINE_MIRROR -e LAZARO_APK_KEY -e LAZARO_REL -e NUBES_REPO -e NUBES_RAMA \
		-e SALIDA=/salida \
		-v "$LAZARO_DIR:/src:ro" \
		-v "$SALIDA:/salida" \
		"alpine:$ALPINE_DOCKER_TAG" \
		/bin/sh /src/repo/herramientas.sh --dentro
fi

[ "$(id -u)" -eq 0 ] || die "--dentro debe ejecutarse como root"
printf '%s\n%s\n' "$ALPINE_REPO_MAIN" "$ALPINE_REPO_COMMUNITY" > /etc/apk/repositories
apk update -q
. "$LAZARO_DIR/repo/firma.sh"

msg "Armando lazaro-herramientas $ISO_VERSION-r$LAZARO_REL"
T="$CASA/lazaro-herramientas"
rm -rf "$T"
cp -r "$LAZARO_DIR/paquetes/lazaro-herramientas" "$T"
A="$T/archivos"
L="$LAZARO_DIR/live"
# Los programas van en /usr/local/sbin (donde los deja lazaro-instalar y
# los buscan los servicios), pero abuild no acepta paquetes con archivos
# ahí: el paquete los trae en /usr/share/lazaro/programas y el
# post-install los copia. Lo de /etc, igual: apk no reemplaza archivos de
# /etc que ya existen (los equipos instalados antes del paquete los
# tienen sueltos).
for p in lazaro-diagnostico lazaro-controladores lazaro-afinador lazaro-kernel lazaro-repositorio \
	lazaro-bienvenida lazaro-flatpak lazaro-nubes lazaro-actualizador lazaro-arreglos lazaro-actualizar-raiz \
	lazaro-nvidia lazaro-nvidia-ventana lazaro-graficas lazaro-espejo lazaro-impresoras lazaro-espacio lazaro-usuarios lazaro-usb lazaro-respaldos lazaro-red; do
	install -Dm755 "$L/usr/sbin/$p" "$A/usr/share/lazaro/programas/$p"
done
for f in lazaro-controladores.initd lazaro-afinador.initd lazaro-kernel.initd; do
	install -Dm755 "$L/usr/share/lazaro/$f" "$A/usr/share/lazaro/$f"
done
# SDDM lo corre al cerrar sesión (arreglo 016, 40-lazaro-consola.conf).
install -Dm755 "$L/usr/share/lazaro/sddm-consola" "$A/usr/share/lazaro/sddm-consola"
install -Dm644 "$L/usr/share/lazaro/firmware-paquetes.tsv" "$A/usr/share/lazaro/firmware-paquetes.tsv"
# Inicio automático (Cuentas de usuario lo usa para elegir quién entra
# sola): el post-install lo pone en /usr/libexec/lazaro, sin encenderlo.
install -Dm755 "$L/usr/share/lazaro/lazaro-autologin" "$A/usr/share/lazaro/lazaro-autologin"
install -Dm755 "$L/usr/share/lazaro/lazaro-autologin.initd" "$A/usr/share/lazaro/lazaro-autologin.initd"
# NVIDIA: lo que lazaro-nvidia instala con --activar (servicios,
# nvidia-raiz...). Con el paquete, los equipos que ya lo tienen activado
# reciben las versiones nuevas (con un arreglo, si cambia algo instalado).
cp -r "$L/usr/share/lazaro/nvidia" "$A/usr/share/lazaro/"
# Mejoras para los equipos ya instalados (lazaro-arreglos las corre una
# vez en cada uno).
cp -r "$L/usr/share/lazaro/arreglos" "$A/usr/share/lazaro/"
# Traducciones de los textos (inglés, portugués de Brasil...).
install -Dm644 "$L/usr/share/lazaro/texto.sh" "$A/usr/share/lazaro/texto.sh"
install -Dm644 "$L/usr/share/lazaro/lazaro_texto.py" "$A/usr/share/lazaro/lazaro_texto.py"
cp -r "$L/usr/share/lazaro/idiomas" "$A/usr/share/lazaro/"
install -Dm644 "$L/usr/share/applications/lazaro-controladores.desktop" "$A/usr/share/applications/lazaro-controladores.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-afinador.desktop" "$A/usr/share/applications/lazaro-afinador.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-espejo.desktop" "$A/usr/share/applications/lazaro-espejo.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-impresoras.desktop" "$A/usr/share/applications/lazaro-impresoras.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-espacio.desktop" "$A/usr/share/applications/lazaro-espacio.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-usuarios.desktop" "$A/usr/share/applications/lazaro-usuarios.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-usb.desktop" "$A/usr/share/applications/lazaro-usb.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-respaldos.desktop" "$A/usr/share/applications/lazaro-respaldos.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-red.desktop" "$A/usr/share/applications/lazaro-red.desktop"
# Controlador NVIDIA: el post-install lo pone en el menú solo en 64 bits.
install -Dm644 "$L/usr/share/lazaro/lazaro-nvidia.desktop" "$A/usr/share/lazaro/lazaro-nvidia.desktop"
# El aviso de disco lleno: el post-install lo pone en /etc/xdg/autostart.
install -Dm644 "$L/usr/share/lazaro/lazaro-espacio-aviso.desktop" "$A/usr/share/lazaro/lazaro-espacio-aviso.desktop"
install -Dm644 "$L/etc/xdg/autostart/lazaro-controladores.desktop" "$A/usr/share/lazaro/lazaro-controladores-sesion.desktop"
# Bienvenida: botones (un archivo por función), menú, icono y arranque
# con la sesión.
cp -r "$L/usr/share/lazaro/bienvenida" "$A/usr/share/lazaro/"
# Lázaro Nubes (botón "Nubes" de la Bienvenida; la instala cada persona).
# Vive en su propio repositorio: se descarga su última versión.
apk add -q git
NUBES_REPO="$NUBES_REPO" NUBES_RAMA="$NUBES_RAMA" sh "$LAZARO_DIR/perfil/traer-nubes.sh" "$A/usr/share/lazaro/nubes-rclone" ||
	die "no se pudo traer Lázaro Nubes"
install -Dm644 "$L/usr/share/applications/lazaro-bienvenida.desktop" "$A/usr/share/applications/lazaro-bienvenida.desktop"
install -Dm644 "$L/usr/share/lazaro/lazaro-bienvenida-sesion.desktop" "$A/usr/share/lazaro/lazaro-bienvenida-sesion.desktop"
# Con la ruta completa: hay sesiones gráficas que no traen
# /usr/local/sbin en el PATH y no encontrarían el programa.
sed -i 's|^Exec=lazaro-bienvenida|Exec=/usr/local/sbin/lazaro-bienvenida|' \
	"$A/usr/share/applications/lazaro-bienvenida.desktop" \
	"$A/usr/share/lazaro/lazaro-bienvenida-sesion.desktop"
grep -q '^Exec=/usr/local/sbin/lazaro-bienvenida --sesion$' "$A/usr/share/lazaro/lazaro-bienvenida-sesion.desktop" ||
	die "el arranque de la Bienvenida no quedó con la ruta completa"
sed -i 's|^Exec=lazaro-controladores|Exec=/usr/local/sbin/lazaro-controladores|' \
	"$A/usr/share/applications/lazaro-controladores.desktop" \
	"$A/usr/share/lazaro/lazaro-controladores-sesion.desktop"
sed -i 's|^Exec=lazaro-afinador|Exec=/usr/local/sbin/lazaro-afinador|' \
	"$A/usr/share/applications/lazaro-afinador.desktop"
sed -i 's|^Exec=lazaro-espejo|Exec=/usr/local/sbin/lazaro-espejo|' \
	"$A/usr/share/applications/lazaro-espejo.desktop"
sed -i 's|^Exec=lazaro-impresoras|Exec=/usr/local/sbin/lazaro-impresoras|' \
	"$A/usr/share/applications/lazaro-impresoras.desktop"
sed -i 's|^Exec=lazaro-espacio|Exec=/usr/local/sbin/lazaro-espacio|' \
	"$A/usr/share/applications/lazaro-espacio.desktop" \
	"$A/usr/share/lazaro/lazaro-espacio-aviso.desktop"
sed -i 's|^Exec=lazaro-usuarios|Exec=/usr/local/sbin/lazaro-usuarios|' \
	"$A/usr/share/applications/lazaro-usuarios.desktop"
sed -i 's|^Exec=lazaro-usb|Exec=/usr/local/sbin/lazaro-usb|' \
	"$A/usr/share/applications/lazaro-usb.desktop"
sed -i 's|^Exec=lazaro-respaldos|Exec=/usr/local/sbin/lazaro-respaldos|' \
	"$A/usr/share/applications/lazaro-respaldos.desktop"
sed -i 's|^Exec=lazaro-red|Exec=/usr/local/sbin/lazaro-red|' \
	"$A/usr/share/applications/lazaro-red.desktop"
sed -i 's|^Exec=lazaro-nvidia-ventana|Exec=/usr/local/sbin/lazaro-nvidia-ventana|' \
	"$A/usr/share/lazaro/lazaro-nvidia.desktop"
for f in "$A/usr/share/applications/lazaro-controladores.desktop" \
	"$A/usr/share/lazaro/lazaro-controladores-sesion.desktop" \
	"$A/usr/share/applications/lazaro-afinador.desktop" \
	"$A/usr/share/applications/lazaro-espejo.desktop" \
	"$A/usr/share/applications/lazaro-impresoras.desktop" \
	"$A/usr/share/applications/lazaro-espacio.desktop" \
	"$A/usr/share/lazaro/lazaro-espacio-aviso.desktop" \
	"$A/usr/share/applications/lazaro-usuarios.desktop" \
	"$A/usr/share/applications/lazaro-usb.desktop" \
	"$A/usr/share/applications/lazaro-respaldos.desktop" \
	"$A/usr/share/applications/lazaro-red.desktop" \
	"$A/usr/share/lazaro/lazaro-nvidia.desktop"; do
	grep -q '^Exec=/usr/local/sbin/' "$f" || die "${f##*/} no quedó con la ruta completa"
done
for t in 64x64 256x256; do
	install -Dm644 "$L/usr/share/icons/hicolor/$t/apps/lazaro-bienvenida.png" "$A/usr/share/icons/hicolor/$t/apps/lazaro-bienvenida.png"
done
install -Dm644 "$LAZARO_DIR/repo/lazaro.rsa.pub" "$A/usr/share/lazaro/lazaro.rsa.pub"
[ ! -e "$A/etc" ] && [ ! -e "$A/usr/local" ] || die "el paquete no debe llevar archivos en /etc ni en /usr/local"
# Lectores de huellas que reconoce libfprint (igual que build.sh).
t="$(mktemp -d)"
apk fetch -q --stdout libfprint | tar -xz -C "$t"
grep -rhoiE 'usb:v[0-9a-f]{4}p[0-9a-f]{4}' "$t" | tr 'A-F' 'a-f' |
	sed 's/^usb:v\(....\)p\(....\)$/\1:\2/' | sort -u > "$A/usr/share/lazaro/huellas.ids"
rm -rf "$t"
[ -s "$A/usr/share/lazaro/huellas.ids" ] || die "no se encontraron lectores de huellas en libfprint"
# Catálogo de Lázaro Impresoras (igual que build.sh).
sh "$LAZARO_DIR/perfil/catalogo-impresoras.sh" "$A/usr/share/lazaro/impresoras.tsv" ||
	die "no se pudo armar el catálogo de impresoras"
chown -R constructor:abuild "$T"

REPO="$CASA/repo-herramientas"
if ! su constructor -c "cd $T && LAZARO_VER=$ISO_VERSION LAZARO_REL=$LAZARO_REL REPODEST=$REPO abuild -r" > "$CASA/abuild-herramientas.log" 2>&1; then
	tail -n 60 "$CASA/abuild-herramientas.log" >&2
	die "falló el armado de lazaro-herramientas"
fi
rm -rf "${SALIDA:?}/$ALPINE_ARCH"
mkdir -p "$SALIDA/$ALPINE_ARCH"
cp "$REPO"/*/"$ALPINE_ARCH"/lazaro-herramientas-"$ISO_VERSION"-r"$LAZARO_REL".apk "$SALIDA/$ALPINE_ARCH/" ||
	die "no se encontró el paquete armado"
firmar_indice "$SALIDA/$ALPINE_ARCH"
echo "FIRMA=$FIRMA" > "$SALIDA/resumen.txt"
echo "VERSION=$ISO_VERSION-r$LAZARO_REL" >> "$SALIDA/resumen.txt"
tar -tzf "$SALIDA/$ALPINE_ARCH/lazaro-herramientas-$ISO_VERSION-r$LAZARO_REL.apk" | grep -v '^\.' | sed 's/^/  /' >> "$SALIDA/resumen.txt"
cat "$SALIDA/resumen.txt"
chmod -R a+rX "$SALIDA"
msg "Listo: $SALIDA"
