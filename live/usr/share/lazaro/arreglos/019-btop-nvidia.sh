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

# Sin NVIDIA activado (lazaro-nvidia --desactivar quita este archivo):
# si se activa después, --activar ya pone los enlaces.
[ -e "$R/etc/modprobe.d/lazaro-nvidia.conf" ] || exit 10
[ -d "$RAIZ_NV/usr/lib" ] || exit 10
ml=$(cd "$RAIZ_NV" && find usr/lib -name 'libnvidia-ml.so.1' 2>/dev/null | head -n 1)
# Un sysroot sin la biblioteca: btop no tiene qué cargar.
[ -n "$ml" ] || exit 10

hecho=0
mkdir -p "$R/usr/local/lib" || exit 1
for n in libnvidia-ml.so.1 libnvidia-ml.so; do
	destino="/opt/lazaro-nvidia/raiz/$ml"
	[ "$(readlink "$R/usr/local/lib/$n" 2>/dev/null)" = "$destino" ] && continue
	# Uno de la persona (un archivo o un enlace a otra parte) no se toca.
	if [ -e "$R/usr/local/lib/$n" ] || [ -L "$R/usr/local/lib/$n" ]; then
		case "$(readlink "$R/usr/local/lib/$n" 2>/dev/null)" in
			/opt/lazaro-nvidia/raiz/*) ;;
			*) continue ;;
		esac
	fi
	ln -sfn "$destino" "$R/usr/local/lib/$n" || exit 1
	hecho=1
done
[ "$hecho" = 1 ] || exit 10
exit 0
