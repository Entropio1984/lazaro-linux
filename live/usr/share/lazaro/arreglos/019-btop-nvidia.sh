#!/bin/sh
# Titulo: btop muestra la tarjeta NVIDIA junto al procesador y la memoria
#
# btop (el de Alpine, musl) mide las tarjetas NVIDIA con libnvidia-ml,
# que está en el sysroot de NVIDIA: musl la carga aunque sea de glibc
# (GT 740 con la 470, 10 de diciembre de 2026). lazaro-nvidia --activar
# ahora la enlaza en /usr/local/lib con los dos nombres que busca btop;
# los equipos que ya tenían NVIDIA activado no tienen los enlaces. Copia
# de enlazar_nvml en lazaro-nvidia.
#
# LAZARO_ARREGLO_RAIZ: para las pruebas, sistema de mentira.

R="${LAZARO_ARREGLO_RAIZ:-}"
RAIZ_NV="$R/opt/lazaro-nvidia/raiz"
MARCA="$R/etc/modprobe.d/lazaro-nvidia.conf"
DIR="$R/usr/local/lib"

# Los mismos que reconoce nvml_nuestro en lazaro-nvidia.
nuestro() {
	case "$(readlink "$1" 2>/dev/null)" in
		/opt/lazaro-nvidia/raiz/usr/lib/libnvidia-ml.so.1 | \
		/opt/lazaro-nvidia/raiz/usr/lib/*/libnvidia-ml.so.1) return 0 ;;
	esac
	return 1
}

# Sin NVIDIA activado (lazaro-nvidia --desactivar quita este archivo):
# si se activa después, --activar ya pone los enlaces.
[ -e "$MARCA" ] || exit 10
[ -d "$RAIZ_NV/usr/lib" ] || exit 10
# Si la búsqueda falla, no se sabe si está: se vuelve a intentar.
todas=$(cd "$RAIZ_NV" && find usr/lib -name 'libnvidia-ml.so.1') || exit 1
ml=$(printf '%s\n' "$todas" | head -n 1)
# Un sysroot sin la biblioteca: btop no tiene qué cargar.
[ -n "$ml" ] || exit 10
destino="/opt/lazaro-nvidia/raiz/$ml"

hecho=0
mkdir -p "$DIR" || exit 1
for n in libnvidia-ml.so.1 libnvidia-ml.so; do
	[ "$(readlink "$DIR/$n" 2>/dev/null)" = "$destino" ] && continue
	# Uno de la persona (un archivo o un enlace a otra parte) no se toca.
	if [ -e "$DIR/$n" ] || [ -L "$DIR/$n" ]; then
		nuestro "$DIR/$n" || continue
	fi
	# Si mientras tanto se desactivó NVIDIA, no se deja nada.
	[ -e "$MARCA" ] || exit 10
	ln -sfn "$destino" "$DIR/$n" || exit 1
	hecho=1
done
[ "$hecho" = 1 ] || exit 10
exit 0
