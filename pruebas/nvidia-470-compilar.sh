#!/bin/sh
# Compila el módulo de NVIDIA 470 (paquetes/nvidia-470: el .run de NVIDIA
# con sus parches, en el orden de source) contra el linux-lts-dev de
# Alpine, como lo hace lazaro-instalar en una Kepler (nvidia.ko y
# nvidia-modeset.ko). Sirve para enterarse en CI de que un kernel nuevo
# rompió la 470 antes de probar en la GT 740: con Alpine 3.25 (Linux 7.3)
# el parche anterior ya no compilaba y el equipo quedó en modo seguro a
# 640x480 (6 de diciembre de 2026).
#
# Va como root en un contenedor de Alpine de la versión de config.env:
#   docker run --rm -v "$PWD:/src:ro" -w /src alpine:3.25 sh pruebas/nvidia-470-compilar.sh
# Variables: NV_RUN (el .run ya descargado; si no, se descarga y se revisa
# su suma), NV_TRABAJO (carpeta de trabajo, por defecto una temporal).

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
APKBUILD="$DIR/paquetes/nvidia-470/APKBUILD"
[ "$(id -u)" = 0 ] || { echo "Hace falta root (va en un contenedor)." >&2; exit 2; }

pkgver=$(sed -n 's/^pkgver=//p' "$APKBUILD")
run_nombre="NVIDIA-Linux-x86_64-$pkgver.run"
suma=$(awk -v f="$run_nombre" '$2 == f { print $1 }' "$APKBUILD")
[ -n "$suma" ] || { echo "FALLO: no está la suma de $run_nombre en el APKBUILD" >&2; exit 1; }

if [ -n "${NV_TRABAJO:-}" ]; then
	TRABAJO="$NV_TRABAJO"
else
	# Carpeta propia: se borra al terminar (la de NV_TRABAJO se deja).
	TRABAJO="$(mktemp -d)"
	trap 'rm -rf "$TRABAJO"' EXIT
fi
mkdir -p "$TRABAJO"

echo "== Herramientas y encabezados del kernel (linux-lts-dev)"
apk add -q build-base linux-lts-dev xz tar wget

run="${NV_RUN:-$TRABAJO/$run_nombre}"
if ! echo "$suma  $run" | sha512sum -c - >/dev/null 2>&1; then
	echo "== Descargando $run_nombre"
	# A un temporal: NV_RUN solo se reemplaza con el archivo bueno.
	rm -f "$run.tmp"
	wget -q -T 30 -O "$run.tmp" "https://us.download.nvidia.com/XFree86/Linux-x86_64/$pkgver/$run_nombre"
	echo "$suma  $run.tmp" | sha512sum -c - >/dev/null || { rm -f "$run.tmp"; echo "FALLO: la suma de $run_nombre no coincide" >&2; exit 1; }
	mv -f "$run.tmp" "$run"
fi

echo "== Extrayendo y aplicando los parches"
rm -rf "$TRABAJO/nv"
sh "$run" --extract-only --target "$TRABAJO/nv" >/dev/null
# Los parches en el orden de source (como default_prepare de abuild).
parches=$(awk '/^source="/ { s = 1 } s { print } s && /"$/ && !/^source="/ { exit }' "$APKBUILD" |
	tr -d '"' | tr ' \t' '\n\n' | grep '\.patch$')
[ -n "$parches" ] || { echo "FALLO: el APKBUILD no tiene parches en source" >&2; exit 1; }
for p in $parches; do
	echo "   $p"
	patch -d "$TRABAJO/nv/kernel" -p1 -N --quiet < "$DIR/paquetes/nvidia-470/$p" ||
		{ echo "FALLO: no se aplica $p" >&2; exit 1; }
done

# objtool de linux-lts-dev con musl: su pila de señales mide SIGSTKSZ
# (8 KiB) y en los procesadores con AMX (los Xeon de GitHub Actions)
# sigaltstack falla con "Out of memory" (ver kernel/objtool-pila.sh, el
# mismo problema en el kernel Lázaro). En un equipo de escritorio no pasa.
# Aquí, solo con AMX, una biblioteca precargada le da a sigaltstack una
# pila de 256 KiB.
if grep -qw amx_tile /proc/cpuinfo 2>/dev/null; then
	echo "== El procesador tiene AMX: pila de señales grande para objtool"
	cat > "$TRABAJO/pila.c" <<'EOF'
#include <signal.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/syscall.h>
int sigaltstack(const stack_t *ss, stack_t *old)
{
	stack_t n;
	if (ss && !(ss->ss_flags & SS_DISABLE) && ss->ss_size < 262144) {
		n = *ss;
		n.ss_size = 262144;
		n.ss_sp = malloc(n.ss_size);
		if (n.ss_sp)
			ss = &n;
	}
	return syscall(SYS_sigaltstack, ss, old);
}
EOF
	gcc -O2 -shared -fPIC -o "$TRABAJO/pila.so" "$TRABAJO/pila.c"
	export LD_PRELOAD="$TRABAJO/pila.so"
fi

fallos=0
for b in /usr/src/linux-headers-*; do
	[ -f "$b/Makefile" ] || continue
	kv="${b#/usr/src/linux-headers-}"
	echo "== Compilando para $kv"
	rm -rf "$TRABAJO/k"
	cp -a "$TRABAJO/nv/kernel" "$TRABAJO/k"
	jobs=$(nproc); [ "$jobs" -le 4 ] || jobs=4
	if (cd "$TRABAJO/k" && make -j"$jobs" SYSSRC="$b" NV_KERNEL_MODULES="nvidia nvidia-modeset" modules) > "$TRABAJO/make-$kv.log" 2>&1 &&
		[ -f "$TRABAJO/k/nvidia.ko" ] && [ -f "$TRABAJO/k/nvidia-modeset.ko" ]; then
		echo "ok   nvidia.ko y nvidia-modeset.ko para $kv"
		grep -E 'WARNING: modpost|GPL-incompatible' "$TRABAJO/make-$kv.log" || true
	else
		fallos=$((fallos + 1))
		echo "FALLO: no compila para $kv. Errores:" >&2
		grep -E 'error:|Error [0-9]|ERROR:' "$TRABAJO/make-$kv.log" | sort | uniq -c | sort -rn | head -n 40 >&2
		echo "--- últimas líneas" >&2
		tail -n 40 "$TRABAJO/make-$kv.log" >&2
	fi
done
ls /usr/src/linux-headers-*/Makefile >/dev/null 2>&1 || { echo "FALLO: no hay encabezados del kernel" >&2; exit 1; }
[ -n "${NV_TRABAJO:-}" ] || rm -rf "$TRABAJO"
[ "$fallos" = 0 ]
