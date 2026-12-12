#!/bin/sh
# Compila la ISO de Lázaro Linux.
#
#   ./build.sh            En cualquier Linux con Docker: abre un contenedor
#                         Alpine de la versión de config.env y compila dentro.
#   ./build.sh --dentro   Lo que corre dentro del contenedor (o en un Alpine
#                         de verdad, como root).
#
# Resultado: salida/lazaro-linux-<versión>-<alpine>-x86_64.iso
# ISO de 32 bits (solo IceWM): ALPINE_ARCH=x86 ./build.sh
#   Resultado: salida/lazaro-linux-<versión>-<alpine>-x86.iso
# Caché (Calamares ya compilado y su llave de firma): cache/
#
# Para otra versión de Alpine: ALPINE_BRANCH=edge ./build.sh
# Edición Completa (todo para instalar sin internet, unos 4,5 GB):
#   LAZARO_EDICION=completa LAZARO_FLATPAK_USB=/ruta/flatpak-usb ./build.sh
#   LAZARO_FLATPAK_USB: repositorio de Flatpak con OnlyOffice y Brave (lo
#   prepara el flujo de GitHub Actions). Sin él, esas aplicaciones se
#   descargan de Flathub después del primer arranque, como en la Ligera.
#   LAZARO_NVIDIA_RAIZ=/ruta/lazaro-nvidia-raiz-<versión>.tar.zst: el
#   sysroot glibc de NVIDIA (nvidia/construir-raiz.sh). Sin él, la Completa
#   instala NVIDIA con nouveau, como la Ligera.
# Con una copia local de desktop-postinstall.sh:
#   LAZARO_SCRIPT=../alpine-desktop-setup/desktop-postinstall.sh ./build.sh
#
# Con una copia local de Lázaro Nubes (en vez de bajarla de GitHub):
#   LAZARO_NUBES=../lazaro-nubes ./build.sh

set -eu

LAZARO_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$LAZARO_DIR/lib.sh"

SALIDA="${SALIDA:-$LAZARO_DIR/salida}"
CACHE="${CACHE:-$LAZARO_DIR/cache}"

msg() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" != "--dentro" ]; then
	mkdir -p "$SALIDA" "$CACHE"
	# Sello de compilación (va a /usr/share/lazaro/version.env y lo muestra
	# lazaro-diagnostico): de qué código y cuándo salió esta ISO.
	if [ -z "${LAZARO_COMMIT:-}" ]; then
		LAZARO_COMMIT="$(git -C "$LAZARO_DIR" rev-parse --short=12 HEAD 2>/dev/null)" || LAZARO_COMMIT=""
		if [ -z "$LAZARO_COMMIT" ]; then
			LAZARO_COMMIT=desconocido
		elif [ -n "$(git -C "$LAZARO_DIR" status --porcelain 2>/dev/null)" ]; then
			LAZARO_COMMIT="$LAZARO_COMMIT+cambios-locales"
		fi
	fi
	LAZARO_FECHA="${LAZARO_FECHA:-$(date -u '+%Y-%m-%d %H:%M UTC')}"
	# Nivel de las herramientas que lleva la ISO: cuántos cambios tiene
	# lazaro-linux (el mismo número que el paquete lazaro-herramientas
	# lleva después de -r). Con él, un sistema instalado desde una ISO en
	# desarrollo no cambia sus herramientas por las de una versión
	# anterior (ver lazaro-repositorio). Hace falta la historia completa:
	# en una copia recortada (shallow) se deja vacío.
	if [ -z "${LAZARO_NIVEL:-}" ] &&
		[ "$(git -C "$LAZARO_DIR" rev-parse --is-shallow-repository 2>/dev/null)" = false ]; then
		LAZARO_NIVEL="$(git -C "$LAZARO_DIR" rev-list --count HEAD 2>/dev/null)" || LAZARO_NIVEL=""
	fi
	LAZARO_NIVEL="${LAZARO_NIVEL:-}"
	export LAZARO_COMMIT LAZARO_FECHA LAZARO_NIVEL
	msg "Compilando en alpine:$ALPINE_DOCKER_TAG (Alpine $ALPINE_BRANCH)"
	# Copia local del script (opcional): se monta dentro del contenedor.
	set --
	if [ -n "${LAZARO_SCRIPT:-}" ]; then
		set -- -v "$(realpath "$LAZARO_SCRIPT"):/postinstall.sh:ro" -e LAZARO_SCRIPT=/postinstall.sh
	fi
	if [ -n "${LAZARO_NUBES:-}" ]; then
		set -- "$@" -v "$(realpath "$LAZARO_NUBES"):/nubes:ro" -e LAZARO_NUBES=/nubes
	fi
	if [ -n "${LAZARO_FLATPAK_USB:-}" ]; then
		set -- "$@" -v "$(realpath "$LAZARO_FLATPAK_USB"):/flatpak-usb:ro" -e LAZARO_FLATPAK_USB=/flatpak-usb
	fi
	if [ -n "${LAZARO_NVIDIA_RAIZ:-}" ]; then
		set -- "$@" -v "$(realpath "$LAZARO_NVIDIA_RAIZ"):/nvidia-raiz/$(basename "$LAZARO_NVIDIA_RAIZ"):ro" \
			-e LAZARO_NVIDIA_RAIZ="/nvidia-raiz/$(basename "$LAZARO_NVIDIA_RAIZ")"
	fi
	# 32 bits: el mismo contenedor de Alpine en su versión i386. Un
	# procesador de 64 bits lo ejecuta directamente, sin emulación.
	[ "$ALPINE_ARCH" != x86 ] || set -- --platform linux/386 "$@"
	exec docker run --rm "$@" \
		-e ALPINE_BRANCH -e ALPINE_ARCH -e ALPINE_MIRROR \
		-e CALAMARES_VERSION -e ISO_VERSION -e POSTINSTALL_URL -e NUBES_REPO -e NUBES_RAMA -e LAZARO_EDICION \
		-e LAZARO_COMMIT -e LAZARO_FECHA -e LAZARO_CANAL -e LAZARO_SCRIPT_COMMIT -e LAZARO_NIVEL \
		-e LAZARO_APK_KEY \
		-e SALIDA=/salida -e CACHE=/cache \
		-v "$LAZARO_DIR:/src:ro" \
		-v "$SALIDA:/salida" \
		-v "$CACHE:/cache" \
		"alpine:$ALPINE_DOCKER_TAG" \
		/bin/sh /src/build.sh --dentro
fi

[ "$(id -u)" -eq 0 ] || die "build.sh --dentro debe ejecutarse como root"

# 32 bits dentro de un contenedor i386 en un equipo de 64: "uname -m"
# sigue diciendo x86_64 y confunde a los programas que compilan. linux32
# (busybox) hace que todo lo que sigue vea un equipo de 32 bits.
if [ "$ALPINE_ARCH" = x86 ] && [ "$(uname -m)" = x86_64 ] && command -v linux32 >/dev/null 2>&1; then
	exec linux32 /bin/sh "$0" --dentro
fi
[ "$(apk --print-arch)" = "$ALPINE_ARCH" ] ||
	die "este Alpine es de $(apk --print-arch) y se pidió compilar para $ALPINE_ARCH (para 32 bits usa ./build.sh con Docker, que elige el contenedor i386)"

# Clave oficial de Lázaro (LAZARO_APK_KEY, el secreto de GitHub; nunca
# llega a un PR): firma el repositorio de la ISO, el que queda en el USB.
# Pasa a un archivo solo para root y sale del entorno, para que no la vea
# nada de lo que corre después (abuild, descargas).
LLAVE_OFICIAL=""
if [ -n "${LAZARO_APK_KEY:-}" ]; then
	LLAVE_OFICIAL=/root/lazaro-oficial.rsa
	(umask 077; printf '%s\n' "$LAZARO_APK_KEY" > "$LLAVE_OFICIAL")
fi
unset LAZARO_APK_KEY

msg "Preparando el entorno de compilación"
printf '%s\n%s\n' "$ALPINE_REPO_MAIN" "$ALPINE_REPO_COMMUNITY" > /etc/apk/repositories
apk update
apk add alpine-sdk alpine-conf apk-tools busybox fakeroot syslinux xorriso \
	squashfs-tools mtools grub grub-efi dosfstools git curl tar

# abuild no compila como root: se usa un usuario del grupo abuild.
id constructor >/dev/null 2>&1 || adduser -D -G abuild constructor
CONSTRUCTOR_HOME=/home/constructor
mkdir -p "$CACHE/llaves" "$CACHE/paquetes/$ALPINE_BRANCH"
chown -R constructor:abuild "$CACHE"

# Llave de firma del repositorio propio (Calamares e índice de la ISO).
# Se guarda en la caché para que los paquetes ya compilados sigan siendo
# válidos. Se crea con openssl directamente (como hace abuild-keygen)
# porque la carpeta de configuración de abuild cambió entre versiones
# (~/.abuild en 3.24, ~/.config/abuild en edge).
LLAVE="$CACHE/llaves/lazaro-linux.rsa"
# La parte privada, solo para root (umask 077 y chmod 600).
mkdir -p "${LLAVE%/*}" && chmod 700 "${LLAVE%/*}"
if [ ! -f "$LLAVE" ]; then
	msg "Creando la llave de firma"
	(umask 077; openssl genrsa -out "$LLAVE" 2048)
	openssl rsa -in "$LLAVE" -pubout -out "$LLAVE.pub"
fi
for d in "$CONSTRUCTOR_HOME/.abuild" "$CONSTRUCTOR_HOME/.config/abuild"; do
	mkdir -p "$d"
	cp "$LLAVE" "$LLAVE.pub" "$d/"
	chmod 600 "$d/lazaro-linux.rsa"
	echo "PACKAGER_PRIVKEY=\"$d/lazaro-linux.rsa\"" > "$d/abuild.conf"
done
cp "$LLAVE.pub" /etc/apk/keys/
chown -R constructor:abuild "$CONSTRUCTOR_HOME" "$CACHE"

# --- Calamares ----------------------------------------------------------
REPO_PROPIO="$CACHE/paquetes/$ALPINE_BRANCH"
TRABAJO="$CONSTRUCTOR_HOME/trabajo"
rm -rf "$TRABAJO"
mkdir -p "$TRABAJO"
cp -r "$LAZARO_DIR/paquetes" "$TRABAJO/"
chown -R constructor:abuild "$TRABAJO"

# Un Calamares de la caché sirve solo si sus dependencias siguen
# existiendo en los repositorios actuales de Alpine (por ejemplo, tras
# subir de versión Qt o kpmcore). Si no, se vuelve a compilar.
if ls "$REPO_PROPIO/paquetes/$ALPINE_ARCH/calamares-$CALAMARES_VERSION-"*.apk >/dev/null 2>&1 &&
	! apk add --simulate --quiet --repository "$REPO_PROPIO/paquetes" calamares >/dev/null 2>&1; then
	msg "El Calamares de la caché ya no encaja con los paquetes actuales de Alpine; se recompila"
	rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH"/calamares-*.apk
fi

if ls "$REPO_PROPIO/paquetes/$ALPINE_ARCH/calamares-$CALAMARES_VERSION-"*.apk >/dev/null 2>&1; then
	msg "Calamares $CALAMARES_VERSION ya está compilado (caché)"
else
	msg "Compilando Calamares $CALAMARES_VERSION (tarda varios minutos)"
	cd "$TRABAJO/paquetes/calamares"
	if grep -q '^sha512sums=""' APKBUILD; then
		# Primera compilación de una versión nueva: se calcula la suma y se
		# muestra para fijarla en el APKBUILD del repositorio.
		su constructor -c "CALAMARES_VERSION=$CALAMARES_VERSION abuild checksum"
		echo "AVISO: fija esta suma en paquetes/calamares/APKBUILD:"
		grep -A2 '^sha512sums' APKBUILD
	fi
	# La salida completa va a un archivo; si falla, se muestra lo que
	# importa (abuild borra cientos de dependencias después del error y
	# eso entierra el mensaje).
	REGISTRO="$CACHE/abuild-calamares.log"
	if ! su constructor -c "CALAMARES_VERSION=$CALAMARES_VERSION REPODEST=$REPO_PROPIO abuild -r" \
		> "$REGISTRO" 2>&1; then
		echo "Últimas líneas útiles de $REGISTRO:" >&2
		sed -n '/Uninstalling dependencies/q;p' "$REGISTRO" | tail -n 80 >&2
		die "falló la compilación de Calamares"
	fi
	tail -n 5 "$REGISTRO"
fi

# --- broadcom-wl (driver wifi privativo de Broadcom) --------------------
# Va como código (broadcom-wl-src) y lo compila akms en el equipo que lo
# necesita. Ver paquetes/broadcom-wl/APKBUILD.
if [ "$ALPINE_ARCH" = x86 ]; then
	# El driver de Broadcom que se empaqueta es solo de 64 bits.
	msg "32 bits: sin broadcom-wl"
else
WL_VER=$(sed -n 's/^pkgver=//p' "$LAZARO_DIR/paquetes/broadcom-wl/APKBUILD")
WL_REL=$(sed -n 's/^pkgrel=//p' "$LAZARO_DIR/paquetes/broadcom-wl/APKBUILD")
if ls "$REPO_PROPIO/paquetes/$ALPINE_ARCH/broadcom-wl-src-$WL_VER-r$WL_REL.apk" >/dev/null 2>&1; then
	msg "broadcom-wl $WL_VER ya está empaquetado (caché)"
else
	msg "Empaquetando broadcom-wl $WL_VER"
	rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH"/broadcom-wl-src-*.apk
	cd "$TRABAJO/paquetes/broadcom-wl"
	if grep -q '^sha512sums=""' APKBUILD; then
		su constructor -c "abuild checksum"
		echo "AVISO: fija esta suma en paquetes/broadcom-wl/APKBUILD:"
		grep -A2 '^sha512sums' APKBUILD
	fi
	REGISTRO="$CACHE/abuild-broadcom-wl.log"
	if ! su constructor -c "REPODEST=$REPO_PROPIO abuild -r" > "$REGISTRO" 2>&1; then
		echo "Últimas líneas útiles de $REGISTRO:" >&2
		sed -n '/Uninstalling dependencies/q;p' "$REGISTRO" | tail -n 60 >&2
		die "falló el empaquetado de broadcom-wl"
	fi
	tail -n 5 "$REGISTRO"
fi
fi

# --- nvidia-open (módulo abierto de NVIDIA, solo Completa de 64 bits) ---
# Como broadcom-wl: el código (nvidia-open-src) y el firmware GSP
# (nvidia-open-firmware); lazaro-instalar compila el módulo si la tarjeta
# lo usa. Ver paquetes/nvidia-open/APKBUILD y docs/nvidia/ARQUITECTURA.md.
if [ "$ALPINE_ARCH" != x86 ] && [ "$LAZARO_EDICION" = completa ]; then
	NV_VER=$(sed -n 's/^pkgver=//p' "$LAZARO_DIR/paquetes/nvidia-open/APKBUILD")
	NV_REL=$(sed -n 's/^pkgrel=//p' "$LAZARO_DIR/paquetes/nvidia-open/APKBUILD")
	# Caché solo si están los dos subpaquetes de esta versión: un abuild
	# cortado a medias no debe dejar la ISO sin el firmware.
	if [ -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH/nvidia-open-src-$NV_VER-r$NV_REL.apk" ] &&
		[ -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH/nvidia-open-firmware-$NV_VER-r$NV_REL.apk" ]; then
		msg "nvidia-open $NV_VER ya está empaquetado (caché)"
	else
		msg "Empaquetando nvidia-open $NV_VER"
		rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH"/nvidia-open-*.apk
		cd "$TRABAJO/paquetes/nvidia-open"
		if grep -q '^sha512sums=""' APKBUILD; then
			su constructor -c "abuild checksum"
			echo "AVISO: fija esta suma en paquetes/nvidia-open/APKBUILD:"
			grep -A2 '^sha512sums' APKBUILD
		fi
		REGISTRO="$CACHE/abuild-nvidia-open.log"
		if ! su constructor -c "REPODEST=$REPO_PROPIO abuild -r" > "$REGISTRO" 2>&1; then
			echo "Últimas líneas útiles de $REGISTRO:" >&2
			sed -n '/Uninstalling dependencies/q;p' "$REGISTRO" | tail -n 60 >&2
			die "falló el empaquetado de nvidia-open"
		fi
		tail -n 5 "$REGISTRO"
	fi
	# nvidia-470 (Kepler): el código del módulo, con los parches de
	# Lázaro. Su espacio de usuario va como el .run de NVIDIA en la carpeta
	# nvidia/ de la ISO (section_lazaro_nvidia): lazaro-instalar lo pone en
	# el sysroot con lazaro-nvidia --espacio-usuario, sin internet.
	N4_VER=$(sed -n 's/^pkgver=//p' "$LAZARO_DIR/paquetes/nvidia-470/APKBUILD")
	N4_REL=$(sed -n 's/^pkgrel=//p' "$LAZARO_DIR/paquetes/nvidia-470/APKBUILD")
	if [ -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH/nvidia-470-src-$N4_VER-r$N4_REL.apk" ]; then
		msg "nvidia-470 $N4_VER ya está empaquetado (caché)"
	else
		msg "Empaquetando nvidia-470 $N4_VER"
		rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH"/nvidia-470-*.apk
		cd "$TRABAJO/paquetes/nvidia-470"
		REGISTRO="$CACHE/abuild-nvidia-470.log"
		if ! su constructor -c "REPODEST=$REPO_PROPIO abuild -r" > "$REGISTRO" 2>&1; then
			echo "Últimas líneas útiles de $REGISTRO:" >&2
			sed -n '/Uninstalling dependencies/q;p' "$REGISTRO" | tail -n 60 >&2
			die "falló el empaquetado de nvidia-470"
		fi
		tail -n 5 "$REGISTRO"
	fi
	# El .run solo hace falta si la ISO lleva el sysroot (sin él, la
	# Completa no instala NVIDIA y section_lazaro_nvidia no copia nada).
	LAZARO_NVIDIA_470_RUN=""
	if [ -f "${LAZARO_NVIDIA_RAIZ:-}" ]; then
	N4_RUN_NOMBRE="NVIDIA-Linux-x86_64-$N4_VER.run"
	N4_SUMA=$(awk -v f="$N4_RUN_NOMBRE" '$2 == f { print $1 }' "$LAZARO_DIR/paquetes/nvidia-470/APKBUILD")
	LAZARO_NVIDIA_470_RUN="$CACHE/nvidia-470/$N4_RUN_NOMBRE"
	mkdir -p "$CACHE/nvidia-470"
	if ! echo "$N4_SUMA  $LAZARO_NVIDIA_470_RUN" | sha512sum -c - >/dev/null 2>&1; then
		msg "Descargando $N4_RUN_NOMBRE para el USB"
		wget -q -c -T 30 -O "$LAZARO_NVIDIA_470_RUN" \
			"https://us.download.nvidia.com/XFree86/Linux-x86_64/$N4_VER/$N4_RUN_NOMBRE" \
			|| die "no se pudo descargar $N4_RUN_NOMBRE"
		echo "$N4_SUMA  $LAZARO_NVIDIA_470_RUN" | sha512sum -c - >/dev/null \
			|| { rm -f "$LAZARO_NVIDIA_470_RUN"; die "la suma SHA-512 de $N4_RUN_NOMBRE no es la de paquetes/nvidia-470/APKBUILD"; }
	fi
	chown -R constructor:abuild "$CACHE/nvidia-470"
	fi
	if [ -f "${LAZARO_NVIDIA_RAIZ:-}" ]; then
		msg "Sysroot de NVIDIA para el USB: $(basename "$LAZARO_NVIDIA_RAIZ") ($(du -m "$LAZARO_NVIDIA_RAIZ" | cut -f1) MB)"
	else
		echo "AVISO: sin LAZARO_NVIDIA_RAIZ; con NVIDIA, la Completa instalará nouveau."
	fi
fi

# --- Claudito Shell (la barra de Sway) -----------------------------------
# Quickshell (no está en Alpine) y lazaro-claudito, con la versión fija de
# Claudito Shell Fusion. Solo en la Completa de 64 bits: no cabe en la
# Ligera, y Sway no está en la de 32.
# Quickshell usa partes internas de Qt: el de la caché sirve solo si se
# compiló con el Qt que tiene hoy Alpine.
if [ "$ALPINE_ARCH" != x86 ] && [ "$LAZARO_EDICION" = completa ]; then
	QS_VER=$(sed -n 's/^pkgver=//p' "$LAZARO_DIR/paquetes/quickshell/APKBUILD")
	QS_REL=$(sed -n 's/^pkgrel=//p' "$LAZARO_DIR/paquetes/quickshell/APKBUILD")
	QS_APK="$REPO_PROPIO/paquetes/$ALPINE_ARCH/quickshell-$QS_VER-r$QS_REL.apk"
	QT_HOY=$(for i in /var/cache/apk/APKINDEX.*.tar.gz; do tar -xzOf "$i" APKINDEX; done 2>/dev/null |
		awk '/^P:/ { p = ($0 == "P:qt6-qtdeclarative") } p && /^V:/ { print substr($0, 3); exit }')
	if [ -f "$QS_APK" ] && [ "$(tar -xzOf "$QS_APK" usr/share/quickshell/qt-version 2>/dev/null)" != "$QT_HOY" ]; then
		msg "El Quickshell de la caché es de otro Qt (hoy: $QT_HOY); se recompila"
		rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH"/quickshell-*.apk
	fi
	for pq in quickshell lazaro-claudito; do
		PQ_VER=$(sed -n 's/^pkgver=//p' "$LAZARO_DIR/paquetes/$pq/APKBUILD" | sed "s/\$_fecha/$(sed -n 's/^_fecha=//p' "$LAZARO_DIR/paquetes/$pq/APKBUILD")/")
		PQ_REL=$(sed -n 's/^pkgrel=//p' "$LAZARO_DIR/paquetes/$pq/APKBUILD")
		# lazaro-claudito lleva el nivel de esta ISO (cuántos cambios tiene
		# lazaro-linux), como en el repositorio de Lázaro: así el publicado
		# reemplaza al del USB solo si es más nuevo.
		if [ "$pq" = lazaro-claudito ]; then
			PQ_REL="${LAZARO_NIVEL:-0}"
			sed -i "s/^pkgrel=.*/pkgrel=$PQ_REL/" "$TRABAJO/paquetes/$pq/APKBUILD"
		fi
		if ls "$REPO_PROPIO/paquetes/$ALPINE_ARCH/$pq-$PQ_VER-r$PQ_REL.apk" >/dev/null 2>&1; then
			msg "$pq $PQ_VER ya está empaquetado (caché)"
			continue
		fi
		msg "Empaquetando $pq $PQ_VER"
		rm -f "$REPO_PROPIO/paquetes/$ALPINE_ARCH/$pq"-[0-9]*.apk
		cd "$TRABAJO/paquetes/$pq"
		if grep -q '^sha512sums=""' APKBUILD; then
			su constructor -c "abuild checksum"
			echo "AVISO: fija esta suma en paquetes/$pq/APKBUILD:"
			sed -n '/^sha512sums/,$p' APKBUILD
		fi
		REGISTRO="$CACHE/abuild-$pq.log"
		: > "$REGISTRO"
		# GitLab a veces contesta "429 Too Many Requests": se reintenta la
		# descarga con esperas (lo ya bajado queda guardado).
		for espera in 30 90 180 0; do
			su constructor -c "abuild fetch" >> "$REGISTRO" 2>&1 && break
			[ "$espera" = 0 ] || { msg "Descarga de $pq falló; otro intento en $espera s"; sleep "$espera"; }
		done
		if ! su constructor -c "REPODEST=$REPO_PROPIO abuild -r" >> "$REGISTRO" 2>&1; then
			echo "Últimas líneas útiles de $REGISTRO:" >&2
			sed -n '/Uninstalling dependencies/q;p' "$REGISTRO" | tail -n 80 >&2
			die "falló el empaquetado de $pq"
		fi
		tail -n 5 "$REGISTRO"
		ls -l "$REPO_PROPIO/paquetes/$ALPINE_ARCH/$pq"-[0-9]*.apk
	done
fi
cd "$LAZARO_DIR"

# --- aports/scripts (mkimage.sh) ---------------------------------------
msg "Descargando aports/scripts de la rama $APORTS_BRANCH"
APORTS="$CONSTRUCTOR_HOME/aports"
rm -rf "$APORTS"
su constructor -c "git clone --quiet --depth 1 --filter=blob:none --sparse \
	-b $APORTS_BRANCH https://github.com/alpinelinux/aports.git $APORTS \
	&& git -C $APORTS sparse-checkout set scripts"

mkdir -p "$CONSTRUCTOR_HOME/.mkimage"
cp "$LAZARO_DIR"/perfil/mkimg.lazaro.sh "$LAZARO_DIR"/perfil/genapkovl-lazaro.sh \
	"$CONSTRUCTOR_HOME/.mkimage/"
# Llave que firma el repositorio de la ISO (lo que queda en el USB). Con
# la oficial, un equipo ya instalado confía en el USB (tiene
# lazaro.rsa.pub, la del repositorio de Lázaro) y puede instalar
# programas desde él sin internet, por ejemplo controladores de
# impresoras. Sin ella (PRs, compilaciones en casa) se usa una de prueba
# de un solo uso, por el mismo camino; el instalador la quita al
# terminar. Los paquetes propios siguen firmados con la llave de la
# caché: apk los acepta porque el índice firmado guarda su suma.
LLAVES_ISO="$CONSTRUCTOR_HOME/.llave-iso"
rm -rf "$LLAVES_ISO"
mkdir -p "$LLAVES_ISO" && chmod 700 "$LLAVES_ISO"
if [ -n "$LLAVE_OFICIAL" ]; then
	LLAVE_ISO="$LLAVES_ISO/lazaro.rsa"
	mv "$LLAVE_OFICIAL" "$LLAVE_ISO"
	openssl rsa -in "$LLAVE_ISO" -pubout -out "$LLAVE_ISO.pub" 2>/dev/null ||
		die "LAZARO_APK_KEY no es una clave RSA válida"
	cmp -s "$LLAVE_ISO.pub" "$LAZARO_DIR/repo/lazaro.rsa.pub" ||
		die "LAZARO_APK_KEY no corresponde a repo/lazaro.rsa.pub: los equipos rechazarían el USB"
	LLAVES_QUITAR="$(basename "$LLAVE").pub"
	msg "El USB se firma con la llave oficial de Lázaro"
else
	LLAVE_ISO="$LLAVES_ISO/lazaro-usb-prueba.rsa"
	(umask 077; openssl genrsa -out "$LLAVE_ISO" 2048 2>/dev/null)
	openssl rsa -in "$LLAVE_ISO" -pubout -out "$LLAVE_ISO.pub" 2>/dev/null
	LLAVES_QUITAR="$(basename "$LLAVE").pub $(basename "$LLAVE_ISO").pub"
	msg "AVISO: sin LAZARO_APK_KEY; el USB se firma con una llave de prueba"
fi
echo "PACKAGER_PRIVKEY=\"$LLAVE_ISO\"" > "$LLAVES_ISO/abuild.conf"
chmod 600 "$LLAVE_ISO"
chown -R constructor:abuild "$LLAVES_ISO"
cp "$LLAVE_ISO.pub" /etc/apk/keys/

cat > "$CONSTRUCTOR_HOME/version.env" <<EOF
ALPINE_BRANCH="$ALPINE_BRANCH"
ALPINE_ARCH="$ALPINE_ARCH"
ALPINE_MIRROR="$ALPINE_MIRROR"
ISO_VERSION="$ISO_VERSION"
CALAMARES_VERSION="$CALAMARES_VERSION"
LAZARO_LLAVE="$LLAVES_QUITAR"
LAZARO_EDICION="$LAZARO_EDICION"
EOF
chown -R constructor:abuild "$CONSTRUCTOR_HOME"

# --- desktop-postinstall.sh ---------------------------------------------
SCRIPT="$CONSTRUCTOR_HOME/desktop-postinstall.sh"
if [ -n "${LAZARO_SCRIPT:-}" ]; then
	msg "Usando desktop-postinstall.sh local: $LAZARO_SCRIPT"
	cp "$LAZARO_SCRIPT" "$SCRIPT"
	LAZARO_SCRIPT_COMMIT="${LAZARO_SCRIPT_COMMIT:-copia-local}"
else
	msg "Descargando desktop-postinstall.sh"
	# Se sigue tomando la última versión de la rama (sin fijar), pero se
	# anota qué commit era: se lee el commit de la rama en ese momento y
	# se descarga justo ese. Si no se puede, se usa la URL tal cual.
	script_url="$POSTINSTALL_URL"
	LAZARO_SCRIPT_COMMIT=desconocido
	case "$POSTINSTALL_URL" in
	https://raw.githubusercontent.com/*/*/*/*)
		s_resto="${POSTINSTALL_URL#https://raw.githubusercontent.com/}"
		s_dueno="${s_resto%%/*}"; s_resto="${s_resto#*/}"
		s_repo="${s_resto%%/*}"; s_resto="${s_resto#*/}"
		s_rama="${s_resto%%/*}"; s_archivo="${s_resto#*/}"
		s_commit="$(git ls-remote "https://github.com/$s_dueno/$s_repo" "refs/heads/$s_rama" 2>/dev/null | cut -c1-40)" || s_commit=""
		case "$s_commit" in
		*[!0-9a-f]* | "") ;;
		*)
			if [ "${#s_commit}" -eq 40 ]; then
				script_url="https://raw.githubusercontent.com/$s_dueno/$s_repo/$s_commit/$s_archivo"
				LAZARO_SCRIPT_COMMIT="$(printf '%s' "$s_commit" | cut -c1-12)"
			fi
			;;
		esac
		;;
	esac
	echo "Script: $script_url"
	curl -fsSL --retry 3 -o "$SCRIPT" "$script_url"
fi
sh -n "$SCRIPT" || die "desktop-postinstall.sh tiene errores de sintaxis"
chown constructor:abuild "$SCRIPT"

# --- Lázaro Nubes ---------------------------------------------------------
# La aplicación de nubes vive en su propio repositorio (como el script) y
# se descarga al compilar; entra en la ISO con los datos de hardware, así
# las dos ediciones la traen en el USB.
NUBES_DIR="$CONSTRUCTOR_HOME/nubes-rclone"
msg "Descargando Lázaro Nubes"
NUBES_REPO="$NUBES_REPO" NUBES_RAMA="$NUBES_RAMA" sh "$LAZARO_DIR/perfil/traer-nubes.sh" "$NUBES_DIR" ||
	die "no se pudo traer Lázaro Nubes"
LAZARO_NUBES_COMMIT="$(cat "$NUBES_DIR/.commit")"
# Con build.sh --dentro directo (sin Docker) nadie los calculó antes.
if [ -z "${LAZARO_COMMIT:-}" ]; then
	LAZARO_COMMIT="$(git -C "$LAZARO_DIR" rev-parse --short=12 HEAD 2>/dev/null)" || LAZARO_COMMIT=""
fi
LAZARO_FECHA="${LAZARO_FECHA:-$(date -u '+%Y-%m-%d %H:%M UTC')}"
cat >> "$CONSTRUCTOR_HOME/version.env" <<EOF
LAZARO_CANAL="${LAZARO_CANAL:-local}"
LAZARO_FECHA="$LAZARO_FECHA"
LAZARO_COMMIT="${LAZARO_COMMIT:-desconocido}"
LAZARO_NIVEL="${LAZARO_NIVEL:-}"
LAZARO_SCRIPT_COMMIT="$LAZARO_SCRIPT_COMMIT"
LAZARO_SCRIPT_SHA256="$(sha256sum "$SCRIPT" | cut -c1-64)"
LAZARO_NUBES_COMMIT="$LAZARO_NUBES_COMMIT"
EOF
msg "Sello de compilación"
cat "$CONSTRUCTOR_HOME/version.env"

# Índices de los repositorios de Alpine: para la lista de la Completa y
# para saber qué traducciones necesita la sesión de prueba.
INDICES="$CONSTRUCTOR_HOME/indices"
mkdir -p "$INDICES"
curl -fsSL --retry 3 -o "$INDICES/main.tar.gz" "$ALPINE_REPO_MAIN/$ALPINE_ARCH/APKINDEX.tar.gz"
curl -fsSL --retry 3 -o "$INDICES/community.tar.gz" "$ALPINE_REPO_COMMUNITY/$ALPINE_ARCH/APKINDEX.tar.gz"

# --- Edición Completa ----------------------------------------------------
PAQUETES_COMPLETA="$CONSTRUCTOR_HOME/paquetes-completa.txt"
rm -f "$PAQUETES_COMPLETA"
if [ "$LAZARO_EDICION" = completa ]; then
	msg "Edición Completa: lista de paquetes para instalar sin internet"
	# Las listas del perfil (LAZARO_LIVE, LAZARO_DESTINO...).
	perfil_paquetes=$(LAZARO_DIR="$LAZARO_DIR" sh -c '. "$LAZARO_DIR/perfil/mkimg.lazaro.sh"
		echo $LAZARO_LIVE $LAZARO_DESTINO $LAZARO_EXTRAS $LAZARO_ESCRITORIOS $LAZARO_COMPLETA')
	# shellcheck disable=SC2086
	sh "$LAZARO_DIR/perfil/paquetes-completa.sh" "$PAQUETES_COMPLETA" "$SCRIPT" \
		"$INDICES/main.tar.gz" "$INDICES/community.tar.gz" \
		"$REPO_PROPIO/paquetes/$ALPINE_ARCH/APKINDEX.tar.gz" -- $perfil_paquetes
	chown constructor:abuild "$PAQUETES_COMPLETA"
	if [ -d "${LAZARO_FLATPAK_USB:-}/repo" ]; then
		msg "Aplicaciones de Flathub para el USB: $(du -sh "$LAZARO_FLATPAK_USB" | cut -f1) ($(cat "$LAZARO_FLATPAK_USB/aplicaciones" 2>/dev/null | tr '\n' ' '))"
	else
		echo "AVISO: sin LAZARO_FLATPAK_USB; OnlyOffice y Brave se descargarán después del primer arranque."
	fi
fi

# --- 32 bits: también se instala entera sin internet --------------------
# Va lo que instala desktop-postinstall.sh (audio, memoria comprimida,
# applet de red, impresoras...) con IceWM, el único escritorio de 32 bits
# (sin lo que el script pone solo con XFCE o LXQt), para que la configuración
# final corra durante la instalación aunque no haya red. No se excluye
# nada que el script necesite en 32 bits: quedan fuera lo de Plasma, MATE
# y Sway, Flatpak (no hay aplicaciones de 32 bits) y Vulkan y la
# aceleración de video de Intel moderna (equipos que no son de 32 bits).
# Si el script pide alguno teniendo internet, lo descarga.
if [ "$ALPINE_ARCH" = x86 ]; then
	msg "32 bits: lista de paquetes para instalar sin internet"
	perfil_paquetes=$(LAZARO_DIR="$LAZARO_DIR" ALPINE_ARCH="$ALPINE_ARCH" sh -c '. "$LAZARO_DIR/perfil/mkimg.lazaro.sh"
		echo $LAZARO_LIVE $LAZARO_DESTINO $LAZARO_EXTRAS $LAZARO_ESCRITORIOS')
	# shellcheck disable=SC2086
	# LAZARO_NUNCA: el paquete "linux-firmware" arrastra el firmware de
	# todo; como en la Ligera, quedan fuera qcom (equipos ARM), mellanox
	# (centros de datos) y dpaa2 (ARM de NXP): 270 MB que ningún PC usa.
	# El propio "linux-firmware" tampoco va en la lista: mkimage baja cada
	# paquete con sus dependencias y volvería a traerlos todos.
	LAZARO_PESOS=40 \
	LAZARO_NUNCA="linux-firmware linux-firmware-qcom linux-firmware-mellanox linux-firmware-dpaa2" \
	LAZARO_EXCLUIR="discover okular plasma-desktop-lang kdeplasma-addons-lang
		plasma-nm plasma-pa xdg-desktop-portal-kde flatpak intel-media-driver
		waybar fuzzel greetd-gtkgreet font-awesome mate-media mate-polkit
		mesa-vulkan-ati mesa-vulkan-intel mesa-vulkan-nouveau vulkan-loader
		vlc vlc-qt
		lxqt-policykit pavucontrol-qt xdg-desktop-portal-lxqt ristretto
		thunar-archive-plugin thunar-volman xfce4-pulseaudio-plugin
		xfce4-screenshooter gnome-software gnome-software-plugin-apk2" \
		sh "$LAZARO_DIR/perfil/paquetes-completa.sh" "$PAQUETES_COMPLETA" "$SCRIPT" \
		"$INDICES/main.tar.gz" "$INDICES/community.tar.gz" \
		"$REPO_PROPIO/paquetes/$ALPINE_ARCH/APKINDEX.tar.gz" -- $perfil_paquetes
	chown constructor:abuild "$PAQUETES_COMPLETA"
fi

# --- Datos de hardware para lazaro-controladores -------------------------
# Se generan al compilar y entran en la sesión live (genapkovl los copia).
DATOS_HW="$CONSTRUCTOR_HOME/datos-hardware"
rm -rf "$DATOS_HW"
mkdir -p "$DATOS_HW/usr/share/lazaro/firmware-licencia/ipw2x00"
cp -a "$NUBES_DIR" "$DATOS_HW/usr/share/lazaro/nubes-rclone"
msg "Datos de hardware: lectores de huellas y firmware de Intel 2100/2200"
# Lectores de huellas que reconoce libfprint (de su tabla de udev), como
# "vvvv:pppp" para compararlos con los USB conectados.
t_hw="$(mktemp -d)"
apk fetch -q --stdout libfprint | tar -xz -C "$t_hw"
grep -rhoiE 'usb:v[0-9a-f]{4}p[0-9a-f]{4}' "$t_hw" | tr 'A-F' 'a-f' |
	sed 's/^usb:v\(....\)p\(....\)$/\1:\2/' | sort -u \
	> "$DATOS_HW/usr/share/lazaro/huellas.ids"
rm -rf "$t_hw"
[ -s "$DATOS_HW/usr/share/lazaro/huellas.ids" ] || die "no se encontraron lectores de huellas en libfprint"
echo "  lectores de huellas: $(wc -l < "$DATOS_HW/usr/share/lazaro/huellas.ids")"
# Catálogo de Lázaro Impresoras: los modelos que manejan los controladores
# de Alpine, con su semáforo (lazaro-instalar lo copia al sistema).
sh "$LAZARO_DIR/perfil/catalogo-impresoras.sh" "$DATOS_HW/usr/share/lazaro/impresoras.tsv" ||
	die "no se pudo armar el catálogo de impresoras"
# Firmware de Intel PRO/Wireless 2100/2200 (paquete de Debian). Su licencia
# permite repartirlo junto con ella; se instala solo si el usuario la acepta.
# Versión fija de Debian 13 (estable; queda en el servidor por años) con su
# suma: si el archivo no es exactamente ese, no se usa. Se sacan del
# paquete solo los 6 firmware y la licencia.
IPW_DEB="https://deb.debian.org/debian/pool/non-free-firmware/f/firmware-nonfree/firmware-ipw2x00_20250410-2_all.deb"
IPW_SHA256="a0351412176598056d18982d905aa9605b6250bfb16c316fa773c6716868db56"
IPW_ARCHIVOS="./usr/lib/firmware/ipw2100-1.3.fw ./usr/lib/firmware/ipw2100-1.3-i.fw
	./usr/lib/firmware/ipw2100-1.3-p.fw ./usr/lib/firmware/ipw2200-bss.fw
	./usr/lib/firmware/ipw2200-ibss.fw ./usr/lib/firmware/ipw2200-sniffer.fw
	./usr/share/doc/firmware-ipw2x00/copyright"
t_hw="$(mktemp -d)"
ipw_d="$DATOS_HW/usr/share/lazaro/firmware-licencia"
# shellcheck disable=SC2086
if curl -fsSL --retry 3 --connect-timeout 20 --max-time 300 -o "$t_hw/ipw.deb" "$IPW_DEB" &&
	[ "$(sha256sum "$t_hw/ipw.deb" | cut -c1-64)" = "$IPW_SHA256" ] &&
	(cd "$t_hw" && ar x ipw.deb && mkdir d && tar -xf data.tar.* -C d $IPW_ARCHIVOS); then
	cp "$t_hw"/d/usr/lib/firmware/ipw2*.fw "$ipw_d/ipw2x00/"
	cp "$t_hw/d/usr/share/doc/firmware-ipw2x00/copyright" "$ipw_d/LICENSE.ipw2x00"
	echo "  firmware de Intel: $(basename "$IPW_DEB") ($(ls "$ipw_d/ipw2x00" | wc -l) archivos)"
else
	# Sin firmware ni licencia, lazaro-controladores no ofrece estas tarjetas.
	echo "AVISO: no se pudo obtener $(basename "$IPW_DEB") (o su suma no coincide); la ISO va sin el firmware de Intel 2100/2200."
	rm -rf "$ipw_d"
fi
rm -rf "$t_hw"

# --- Español en la sesión de prueba --------------------------------------
# La sesión de prueba no instala los paquetes de traducción (-lang): cada
# uno trae todos los idiomas y juntos ocupan más de 100 MB de RAM. Se
# copia solo el español de los que corresponden a sus programas (los que
# apk agregaría con "lang"); entran en la live con el resto de estos
# datos. Otro idioma se descarga desde la Bienvenida (lazaro-idioma).
msg "Español para la sesión de prueba"
LANG_LIVE="$CONSTRUCTOR_HOME/lang-live.txt"
live_paquetes=$(LAZARO_DIR="$LAZARO_DIR" sh -c '. "$LAZARO_DIR/perfil/mkimg.lazaro.sh"; echo $LAZARO_LIVE')
# shellcheck disable=SC2086
sh "$LAZARO_DIR/perfil/paquetes-completa.sh" "$LANG_LIVE.todos" /dev/null \
	"$INDICES/main.tar.gz" "$INDICES/community.tar.gz" -- lang $live_paquetes >/dev/null
grep -- '-lang$' "$LANG_LIVE.todos" > "$LANG_LIVE" || true
rm -f "$LANG_LIVE.todos"
[ -s "$LANG_LIVE" ] || die "no se encontraron paquetes de traducción para la sesión de prueba"
echo "  paquetes de traducción: $(wc -l < "$LANG_LIVE")"
# shellcheck disable=SC2046
sh "$LAZARO_DIR/live/usr/sbin/lazaro-traducciones" extraer "$DATOS_HW" es $(cat "$LANG_LIVE") \
	|| die "no se pudo sacar el español de los paquetes de traducción"
echo "  español: $(du -sh "$DATOS_HW/usr/share" | cut -f1) en total con los datos de hardware"
# 32 bits: la sesión de prueba es IceWM (Alpine lo compila sin
# traducciones); se revisa la de GTK (Bienvenida, NetSurf).
if [ "$ALPINE_ARCH" = x86 ]; then
	[ -e "$DATOS_HW/usr/share/locale/es/LC_MESSAGES/gtk30.mo" ] \
		|| echo "AVISO: no se encontró la traducción al español de GTK en la sesión de prueba"
else
	[ -e "$DATOS_HW/usr/share/locale/es/LC_MESSAGES/xfce4-panel.mo" ] \
		|| die "falta la traducción al español de XFCE (xfce4-panel.mo)"
fi
chown -R constructor:abuild "$DATOS_HW"

# --- 32 bits: extensiones de Firefox -------------------------------------
# uBlock Origin, h264ify y ff2mpv, en la sesión live (genapkovl copia
# DATOS_HW): lazaro-instalar las deja en el sistema nuevo y Firefox las
# instala desde el disco, sin internet (paso_firefox_32). Se descarga la
# última versión publicada en addons.mozilla.org (firmada por Mozilla).
if [ "$ALPINE_ARCH" = x86 ]; then
	msg "32 bits: extensiones de Firefox"
	ff_dir="$DATOS_HW/usr/share/lazaro/firefox"
	mkdir -p "$ff_dir"
	for ff_ext in ublock-origin:uBlock0@raymondhill.net h264ify: ff2mpv:ff2mpv@yossarian.net; do
		ff_nombre="${ff_ext%%:*}"
		ff_id="${ff_ext#*:}"
		curl -fsSL --retry 3 -o "$ff_dir/$ff_nombre.xpi" \
			"https://addons.mozilla.org/firefox/downloads/latest/$ff_nombre/latest.xpi" \
			|| die "no se pudo descargar la extensión de Firefox $ff_nombre"
		unzip -l "$ff_dir/$ff_nombre.xpi" 2>/dev/null | grep -q 'manifest.json' \
			|| die "la extensión $ff_nombre no es un .xpi válido"
		# ff2mpv: el puente (ff2mpv.json) solo acepta esta extensión.
		if [ -n "$ff_id" ]; then
			unzip -p "$ff_dir/$ff_nombre.xpi" manifest.json | grep -q "\"$ff_id\"" \
				|| die "la extensión $ff_nombre ya no tiene el identificador $ff_id"
		fi
		echo "  $ff_nombre: $(du -k "$ff_dir/$ff_nombre.xpi" | cut -f1) KB"
	done
fi

# --- 64 bits: idiomas de Firefox -----------------------------------------
# El Firefox de Alpine viene solo en inglés: en su primer arranque ofrece
# bajar el idioma del sistema, y sin internet se quedaba en inglés (VM con
# la Completa, 23 de noviembre de 2026). Se llevan los paquetes de idioma
# oficiales de Mozilla (firmados) de la misma versión de Firefox que trae
# la ISO; lazaro-instalar los deja en el sistema nuevo
# (paso_firefox_idiomas). Al actualizarse Firefox, se renuevan solos
# desde addons.mozilla.org. Si Mozilla no tiene esa versión, se sigue
# sin ellos (Firefox los ofrecerá con internet, como antes).
if [ "$ALPINE_ARCH" = x86_64 ]; then
	msg "Idiomas de Firefox"
	ff_ver="$(tar -xzOf "$INDICES/community.tar.gz" APKINDEX |
		awk '/^P:/ { p = ($0 == "P:firefox") } p && /^V:/ { v = substr($0, 3); sub(/-r[0-9]+$/, "", v); print v; exit }')"
	ff_dir="$DATOS_HW/usr/share/lazaro/firefox-idiomas"
	mkdir -p "$ff_dir"
	ff_n=0
	for ff_l in es-ES es-MX es-AR es-CL pt-BR pt-PT; do
		[ -n "$ff_ver" ] || break
		if curl -fsSL --retry 3 --connect-timeout 20 --max-time 120 -o "$ff_dir/langpack-$ff_l@firefox.mozilla.org.xpi" \
			"https://releases.mozilla.org/pub/firefox/releases/$ff_ver/linux-x86_64/xpi/$ff_l.xpi" &&
			unzip -l "$ff_dir/langpack-$ff_l@firefox.mozilla.org.xpi" 2>/dev/null | grep -q 'manifest.json'; then
			ff_n=$((ff_n + 1))
		else
			rm -f "$ff_dir/langpack-$ff_l@firefox.mozilla.org.xpi"
			echo "AVISO: no se pudo bajar el idioma $ff_l de Firefox $ff_ver"
		fi
	done
	echo "  Firefox ${ff_ver:-?}: $ff_n idiomas ($(du -sk "$ff_dir" | cut -f1) KB)"
	if [ "$ff_n" -gt 0 ]; then
		chown -R constructor:abuild "$ff_dir"
	else
		rmdir "$ff_dir"
	fi
fi

# --- ISO ----------------------------------------------------------------
msg "Generando la ISO"
mkdir -p "$SALIDA"
chown constructor:abuild "$SALIDA"
su constructor -c "cd $CONSTRUCTOR_HOME && \
	LAZARO_DIR='$LAZARO_DIR' \
	LAZARO_LIVE_DIR='$LAZARO_DIR/live' \
	LAZARO_DATOS_HW='$DATOS_HW' \
	LAZARO_SCRIPT='$SCRIPT' \
	LAZARO_VERSION_ENV='$CONSTRUCTOR_HOME/version.env' \
	LAZARO_PUBKEY='$LLAVE.pub $LLAVE_ISO.pub' \
	ABUILD_USERCONF='$LLAVES_ISO/abuild.conf' \
	LAZARO_EDICION='$LAZARO_EDICION' \
	ALPINE_ARCH='$ALPINE_ARCH' \
	LAZARO_PAQUETES_COMPLETA='$PAQUETES_COMPLETA' \
	LAZARO_FLATPAK_USB='${LAZARO_FLATPAK_USB:-}' \
	LAZARO_NVIDIA_RAIZ='${LAZARO_NVIDIA_RAIZ:-}' \
	LAZARO_NVIDIA_470_RUN='${LAZARO_NVIDIA_470_RUN:-}' \
	sh $APORTS/scripts/mkimage.sh \
		--tag '$ISO_VERSION' \
		--outdir '$SALIDA' \
		--workdir '$CONSTRUCTOR_HOME/mkimage-trabajo' \
		--arch '$ALPINE_ARCH' \
		--repository '$ALPINE_REPO_MAIN' \
		--repository '$ALPINE_REPO_COMMUNITY' \
		--repository '$REPO_PROPIO/paquetes' \
		--hostkeys \
		--profile lazaro"
# La parte privada ya no hace falta.
rm -f "$LLAVE_ISO"

ISO_GENERADA="$SALIDA/lazaro-linux-$ISO_VERSION-$ALPINE_ARCH.iso"
[ -f "$ISO_GENERADA" ] || die "No se generó la ISO"
mv "$ISO_GENERADA" "$SALIDA/$ISO_FILE"

# El repositorio del USB tiene que estar firmado con la llave de la ISO
# y apk tiene que aceptarlo confiando solo en ella (como un equipo
# instalado, que no tiene la llave de la caché).
msg "Revisando la firma del repositorio del USB"
REV="$(mktemp -d)"
mkdir -p "$REV/repo/$ALPINE_ARCH" "$REV/llaves" "$REV/raiz"
xorriso -osirrox on -indev "$SALIDA/$ISO_FILE" \
	-extract "/apks/$ALPINE_ARCH/APKINDEX.tar.gz" "$REV/repo/$ALPINE_ARCH/APKINDEX.tar.gz" >/dev/null 2>&1 ||
	die "la ISO no tiene apks/$ALPINE_ARCH/APKINDEX.tar.gz"
tar -tzf "$REV/repo/$ALPINE_ARCH/APKINDEX.tar.gz" | grep -q "^\.SIGN\.[A-Z0-9]*\.$(basename "$LLAVE_ISO").pub\$" ||
	die "el repositorio del USB no está firmado con $(basename "$LLAVE_ISO").pub"
cp "$LLAVE_ISO.pub" "$REV/llaves/"
apk --root "$REV/raiz" --arch "$ALPINE_ARCH" --initdb --no-network --keys-dir "$REV/llaves" \
	--repositories-file /dev/null --repository "$REV/repo" add --simulate calamares >/dev/null ||
	die "apk no acepta el repositorio del USB con solo $(basename "$LLAVE_ISO").pub"
rm -rf "$REV"
(cd "$SALIDA" && sha256sum "$ISO_FILE" > "$ISO_FILE.sha256")
msg "Listo: $SALIDA/$ISO_FILE ($(du -h "$SALIDA/$ISO_FILE" | cut -f1))"
