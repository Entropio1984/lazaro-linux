#!/bin/sh
# Prueba lazaro-usb (botón "Memorias USB" de la Bienvenida) sin ventanas,
# sin ser administrador y sin memorias de verdad: /sys/block, /proc/mounts,
# /proc/swaps y /dev de mentira, y wipefs, sfdisk, mkfs... simulados:
#   - qué discos muestra: solo memorias USB y tarjetas SD; nunca discos
#     internos (SATA, NVMe, eMMC), ni de solo lectura, vacíos, montados
#     en carpetas del sistema, en swap, en LVM o la memoria de la live;
#   - que la parte de administrador vuelva a revisar todo y compare la
#     huella (otra memoria en el mismo puerto no se toca);
#   - formatear (FAT32, exFAT, ext4) y grabar imágenes, con su avance,
#     cancelar y la comprobación final;
#   - que dos operaciones no se pisen;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
#
#   pruebas/usb.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-usb"
TMP="$(mktemp -d)"
trap '[ -n "${GUARDAR:-}" ] || rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE PKEXEC_UID
export LANG=C

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

SYS="$TMP/sys"
D="$TMP/dev"
B="$TMP/bin"
mkdir -p "$SYS/block" "$D/disk/by-label" "$B"
export LAZARO_USB_SYS="$SYS/block"
export LAZARO_USB_MOUNTS="$TMP/mounts"
export LAZARO_USB_SWAPS="$TMP/swaps"
export LAZARO_USB_DEV="$D"
export LAZARO_USB_LOG="$TMP/usb.log"
export LAZARO_USB_CANDADO="$TMP/usb.lock"
export LAZARO_USB_LIVE=no

# disco NOMBRE CARPETA_DEL_APARATO FABRICANTE MODELO SECTORES RO SERIE [PARTICIONES...]
# Como en /sys: /sys/block/sdb enlaza a .../6:0:0:0/block/sdb, cuyo
# "device" es el aparato (vendor, model) y el número de serie está en el
# dispositivo USB, más arriba.
num=0
disco() {
	nombre=$1 aparato="$SYS/devices/$2" fab=$3 mod=$4 sect=$5 ro=$6 ser=$7
	shift 7
	num=$((num + 16))
	b="$aparato/block/$nombre"
	mkdir -p "$b"
	printf '%s\n' "$fab" > "$aparato/vendor"
	printf '%s\n' "$mod" > "$aparato/model"
	[ -z "$ser" ] || printf '%s\n' "$ser" > "$aparato/../../../../serial"
	echo "$sect" > "$b/size"
	echo "$ro" > "$b/ro"
	echo "180:$num" > "$b/dev"
	ln -s ../.. "$b/device"
	ln -s "$b" "$SYS/block/$nombre"
	: > "$D/$nombre"
	i=0
	for p in "$@"; do
		i=$((i + 1))
		mkdir -p "$b/$p"
		echo "$i" > "$b/$p/partition"
		echo "180:$((num + i))" > "$b/$p/dev"
		: > "$D/$p"
	done
}
USB=pci0000:00/0000:00:14.0/usb1
disco sda pci0000:00/0000:00:1f.2/ata1/host0/target0:0:0/0:0:0:0 ATA "WDC WD5000" 976773168 0 "" sda1 sda2
disco sdb $USB/1-1/1-1:1.0/host6/target6:0:0/6:0:0:0 Kingston "DataTraveler 3.0" 60437492 0 KING123 sdb1
disco sdc $USB/1-2/1-2:1.0/host7/target7:0:0/7:0:0:0 Generic "Write Protected" 8000000 1 RO1
disco sdd $USB/1-3/1-3:1.0/host8/target8:0:0/8:0:0:0 Generic "SD/MMC Reader" 0 0 VACIO1
disco sde $USB/1-4/1-4:1.0/host9/target9:0:0/9:0:0:0 WD "Elements 25A2" 1953458176 0 HOME1 sde1
disco sdf $USB/1-5/1-5:1.0/host10/target10:0:0/10:0:0:0 Seagate "Expansion" 976773168 0 SWAP1 sdf1 sdf2
disco sdg $USB/1-6/1-6:1.0/host11/target11:0:0/11:0:0:0 SanDisk "Cruzer" 15633408 0 MEDIAUSB sdg1
disco sdh $USB/1-7/1-7:1.0/host12/target12:0:0/12:0:0:0 Toshiba "Canvio" 976773168 0 LVM1 sdh1
disco sdi $USB/1-8/1-8:1.0/host13/target13:0:0/13:0:0:0 SanDisk "Ultra" 30031872 0 LIVE1 sdi1
disco sdj $USB/1-9/1-9:1.0/host14/target14:0:0/14:0:0:0 Verbatim "Store n Go" 4096 0 CHICA1
disco sdk $USB/1-11/1-11:1.0/host15/target15:0:0/15:0:0:0 Patriot "Supersonic" 131072 0 GRAB1 sdk1
disco sdl $USB/1-12/1-12:1.0/host16/target16:0:0/16:0:0:0 Lexar "JumpDrive" 15633408 0 BAJOHOME sdl1
disco sdm $USB/1-13/1-13:1.0/host17/target17:0:0/17:0:0:0 Generic "Flash Disk" 15633408 0 ""
disco sdn $USB/1-14/1-14:1.0/host18/target18:0:0/18:0:0:0 Generic "Flash Disk" 15633408 0 ""
disco nvme0n1 $USB/1-10/1-10:1.0/nvme0 Samsung "980" 976773168 0 NVME1
disco loop0 virtual/loop0 x x 100000 0 ""
disco zram0 virtual/zram0 x x 100000 0 ""
# Tarjetas: la SD sí; la eMMC (el disco de algunas portátiles) no.
mkdir -p "$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc0/mmc0:0001/block/mmcblk0" \
	"$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc1/mmc1:aaaa/block/mmcblk1"
for m in 0 1; do
	c="$(echo "$SYS"/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc$m/mmc$m:*)"
	b="$c/block/mmcblk$m"
	echo 62333952 > "$b/size"
	echo 0 > "$b/ro"
	echo "179:$((m * 8))" > "$b/dev"
	ln -s ../.. "$b/device"
	ln -s "$b" "$SYS/block/mmcblk$m"
	: > "$D/mmcblk$m"
done
echo MMC > "$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc0/mmc0:0001/type"
echo SD > "$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc1/mmc1:aaaa/type"
echo SD32G > "$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc1/mmc1:aaaa/name"
echo 0x1234abcd > "$SYS/devices/pci0000:00/0000:00:1e.6/mmc_host/mmc1/mmc1:aaaa/serial"
mkdir -p "$SYS/devices/$USB/1-7/1-7:1.0/host12/target12:0:0/12:0:0:0/block/sdh/sdh1/holders/dm-0"
ln -s ../sdb1 "$D/disk/by-label/KINGSTON"
# La memoria desde la que arrancó la live.
mkdir -p "$TMP/medio/apks"
: > "$TMP/medio/.alpine-release"
cat > "$TMP/mounts" <<EOF
/dev/sda2 / ext4 rw 0 0
/dev/sda1 /boot ext4 rw 0 0
/dev/sdb1 /media/ana/KINGSTON\\040USB vfat rw 0 0
/dev/sde1 /home ext4 rw 0 0
/dev/sdk1 /media/ana/GRABAR vfat rw 0 0
/dev/sdl1 /home/ana/fotos vfat rw 0 0
/dev/sdg1 /media/usb vfat rw 0 0
/dev/sdi1 $TMP/medio iso9660 ro 0 0
tmpfs /tmp tmpfs rw 0 0
EOF
printf 'Filename\tType\tSize\tUsed\tPriority\n/dev/sdf2 partition 1000 0 -2\n' > "$TMP/swaps"

# Las órdenes del sistema, de mentira: anotan cómo las llamaron.
for o in umount wipefs sfdisk mkfs.vfat mkfs.exfat mkfs.ext4 blockdev sync apk; do
	cat > "$B/$o" <<EOF
#!/bin/sh
PATH="\$PATH:/usr/bin:/bin"
echo "$o\${*:+ \$*}" >> "$TMP/ordenes"
case " \${FALLA:-} " in *" $o "*) echo "$o: falla de prueba" >&2; exit 32 ;; esac
EOF
done
cat >> "$B/sfdisk" <<EOF
cat > "$TMP/sfdisk.entrada"
for a; do d=\$a; done
case "\$d" in *mmcblk*) : > "\${d}p1" ;; *) : > "\${d}1" ;; esac
EOF
cat >> "$B/umount" <<EOF
[ "\$*" != "/media/ana/KINGSTON USB" ] || [ -z "\${OCUPADO:-}" ] || { echo "umount: target is busy" >&2; exit 32; }
EOF
cat >> "$B/apk" <<EOF
[ "\$1" != add ] || printf '#!/bin/sh\necho "mkfs.exfat \$*" >> "$TMP/ordenes"\n' > "$B/mkfs.exfat"
chmod 755 "$B/mkfs.exfat" 2>/dev/null || true
EOF
chmod 755 "$B"/*
export LAZARO_USB_PATH="$B"

lista() { python3 "$PROG" --discos; }
raiz() { : > "$TMP/ordenes"; python3 "$PROG" --raiz "$@"; }
huella() { lista | awk -F '\t' -v r="/dev/$1" '$1 == r { print $4 }'; }

# 1. Qué discos muestra.
lista > "$TMP/discos.txt"
es "--discos funciona" 'test -s "$TMP/discos.txt"'
es "muestra la memoria USB con su modelo y tamaño" \
	'grep -q "^/dev/sdb	Kingston DataTraveler 3.0	30943995904	" "$TMP/discos.txt"'
es "la huella lleva modelo, tamaño, número de serie y dónde está conectada" \
	'case "$(huella sdb)" in "Kingston DataTraveler 3.0|30943995904|KING123|$SYS/devices/$USB/1-1/"*/block/sdb) true ;; *) false ;; esac'
echo 42 > "$SYS/block/sdk/diskseq"
es "con diskseq (cambia en cada conexión), la usa" '[ "$(huella sdk)" = "Patriot Supersonic|67108864|GRAB1|42" ]'
es "dos memorias iguales sin número de serie: huellas distintas" \
	'[ -n "$(huella sdm)" ] && [ "$(huella sdm)" != "$(huella sdn)" ]'
es "dice dónde está abierta (con espacios)" 'grep "^/dev/sdb	" "$TMP/discos.txt" | grep -q "	/media/ana/KINGSTON USB$"'
es "muestra la tarjeta SD" 'grep -q "^/dev/mmcblk1	Tarjeta SD SD32G	31914983424	SD SD32G|31914983424|0x1234abcd|.*/mmcblk1	-$" "$TMP/discos.txt"'
es "nunca el disco interno SATA" '! grep -q "^/dev/sda" "$TMP/discos.txt"'
es "nunca un disco NVMe, loop o zram (aunque esté en USB)" '! grep -q "nvme\|loop\|zram" "$TMP/discos.txt"'
es "nunca la eMMC interna" '! grep -q "mmcblk0" "$TMP/discos.txt"'
es "no la de solo lectura" '! grep -q "^/dev/sdc" "$TMP/discos.txt"'
es "no el lector sin tarjeta (tamaño 0)" '! grep -q "^/dev/sdd" "$TMP/discos.txt"'
es "no la montada en /home" '! grep -q "^/dev/sde" "$TMP/discos.txt"'
es "no la que tiene swap" '! grep -q "^/dev/sdf" "$TMP/discos.txt"'
es "no la montada dentro de una carpeta del sistema (/home/ana/fotos)" '! grep -q "^/dev/sdl" "$TMP/discos.txt"'
es "no la montada en /media/usb" '! grep -q "^/dev/sdg" "$TMP/discos.txt"'
es "no la que usa LVM o un cifrado" '! grep -q "^/dev/sdh" "$TMP/discos.txt"'
es "fuera de la live, la memoria con Lázaro sí aparece" 'grep -q "^/dev/sdi	" "$TMP/discos.txt"'
es "en la live, nunca la memoria desde la que arrancó" '! LAZARO_USB_LIVE=si python3 "$PROG" --discos | grep -q "^/dev/sdi"'
es "--comprobar puede leer /sys y los montajes" '! python3 "$PROG" --comprobar 2>&1 | grep -q "no se puede leer"'
H=$(huella sdb)

# 2. Seguridad de la parte de administrador.
rc=0
raiz formatear sdb "Kingston DataTraveler 3.0|30943995904|OTRA" fat32 X > "$TMP/sal.txt" 2>&1 || rc=$?
es "huella distinta: no formatea" '[ "$rc" = 3 ] && ! grep -q "wipefs\|sfdisk\|mkfs\|umount" "$TMP/ordenes" && grep -q "cambió" "$TMP/sal.txt"'
rc=0
raiz grabar sdb "otra|1|2" /etc/hostname > "$TMP/sal.txt" 2>&1 || rc=$?
es "huella distinta: no graba" '[ "$rc" = 3 ] && [ ! -s "$D/sdb" ] && ! grep -q "wipefs" "$TMP/ordenes"'
for malo in sda /etc/passwd ../sdb sdb1 nvme0n1 "sdb;reboot" sde; do
	rc=0
	raiz formatear "$malo" "$H" fat32 X > /dev/null 2>&1 || rc=$?
	es "rechaza el disco \"$malo\"" '[ "$rc" != 0 ] && ! grep -q "wipefs\|sfdisk\|mkfs" "$TMP/ordenes"'
done
rc=0
raiz formatear sdb "$H" ntfs X > /dev/null 2>&1 || rc=$?
es "rechaza formatos desconocidos" '[ "$rc" = 2 ] && [ ! -s "$TMP/ordenes" ]'
rc=0
raiz borrar-todo > /dev/null 2>&1 || rc=$?
es "--raiz rechaza órdenes desconocidas" '[ "$rc" = 2 ]'
rc=0
OCUPADO=1 raiz formatear sdb "$H" fat32 X > "$TMP/sal.txt" 2>&1 || rc=$?
es "si no se puede cerrar (en uso), no sigue" '[ "$rc" = 1 ] && grep -q "umount /media/ana/KINGSTON USB" "$TMP/ordenes" && ! grep -q "wipefs\|sfdisk\|mkfs" "$TMP/ordenes" && grep -q "en uso" "$TMP/sal.txt"'

# 3. Formatear.
raiz formatear /dev/sdb "$H" fat32 "Fotos de mamá!" > "$TMP/sal.txt" 2>&1
es "FAT32: cierra, borra, crea la partición y da formato" \
	'[ "$(cat "$TMP/ordenes" | grep -v "^sync\|^blockdev")" = "$(printf "umount /media/ana/KINGSTON USB\nwipefs -a $D/sdb1\nwipefs -a $D/sdb\nsfdisk --wipe always --wipe-partitions always $D/sdb\nmkfs.vfat -F 32 -n FOTOS DE MA $D/sdb1")" ]'
es "FAT32: partición MBR de tipo c" '[ "$(cat "$TMP/sfdisk.entrada")" = "$(printf "label: dos\n,,c")" ]'
es "al final guarda todo (sync y flushbufs)" 'grep -qx "sync" "$TMP/ordenes" && grep -qx "blockdev --flushbufs $D/sdb" "$TMP/ordenes"'
es "avanza con \"# \"" 'grep -q "^# " "$TMP/sal.txt"'
es "queda en el registro" 'grep -q "formateada /dev/sdb" "$TMP/usb.log" && grep -q "mkfs.vfat" "$TMP/usb.log"'
PKEXEC_UID=1000 raiz formatear sdb "$H" ext4 "Mis cosas de Linux" > /dev/null 2>&1
es "ext4: de quien la formatea, sin espacio reservado, 16 letras" \
	'grep -q "^mkfs.ext4 -F -q -m 0 -L Mis cosas de Lin -E root_owner=1000:[0-9]* $D/sdb1$" "$TMP/ordenes"'
es "ext4: partición de tipo 83" 'grep -qx ",,83" "$TMP/sfdisk.entrada"'
raiz formatear sdb "$H" exfat "Películas grandes" > /dev/null 2>&1
es "exFAT: tipo 7 y 15 letras con acentos" 'grep -qx ",,7" "$TMP/sfdisk.entrada" && grep -q "^mkfs.exfat -L Películas grand $D/sdb1$" "$TMP/ordenes"'
raiz formatear sdb "$H" fat32 "" > /dev/null 2>&1
es "sin nombre: no pasa etiqueta" 'grep -q "^mkfs.vfat -F 32 $D/sdb1$" "$TMP/ordenes"'
mv "$B/mkfs.exfat" "$TMP/mkfs.exfat.guardado"
raiz formatear sdb "$H" exfat "X" > /dev/null 2>&1
es "si falta mkfs.exfat, instala exfatprogs" 'grep -qx "apk add exfatprogs" "$TMP/ordenes" && grep -q "^mkfs.exfat -L X $D/sdb1$" "$TMP/ordenes"'
rm -f "$B/mkfs.exfat"
rc=0
FALLA="apk" raiz formatear sdb "$H" exfat "X" > "$TMP/sal.txt" 2>&1 || rc=$?
es "sin internet para instalarlo: avisa y no borra nada" '[ "$rc" = 1 ] && ! grep -q "wipefs\|sfdisk" "$TMP/ordenes" && grep -q "mkfs.exfat" "$TMP/sal.txt"'
mv "$TMP/mkfs.exfat.guardado" "$B/mkfs.exfat"
H1=$(huella mmcblk1)
raiz formatear mmcblk1 "$H1" fat32 sd > /dev/null 2>&1
es "tarjeta SD: la partición es mmcblk1p1" 'grep -q "^mkfs.vfat -F 32 -n SD $D/mmcblk1p1$" "$TMP/ordenes"'
rc=0
FALLA="mkfs.vfat" raiz formatear sdb "$H" fat32 X > "$TMP/sal.txt" 2>&1 || rc=$?
es "si mkfs falla, lo dice con el motivo" '[ "$rc" = 1 ] && grep -q "falla de prueba" "$TMP/sal.txt"'

# Cambian la memoria por otra en medio (después de borrar): no sigue.
cp "$B/wipefs" "$TMP/wipefs.guardado"
printf 'echo OTRA > "%s"\n' "$SYS/devices/$USB/1-1/serial" >> "$B/wipefs"
rc=0
raiz formatear sdb "$H" fat32 X > "$TMP/sal.txt" 2>&1 || rc=$?
es "si cambian la memoria en medio, no sigue con la otra" '[ "$rc" = 3 ] && grep -q "^wipefs" "$TMP/ordenes" && ! grep -q "sfdisk\|mkfs" "$TMP/ordenes"'
cp "$TMP/wipefs.guardado" "$B/wipefs"
echo KING123 > "$SYS/devices/$USB/1-1/serial"
# Disco externo de 3 TB: FAT32 no llega; exFAT con tabla GPT.
disco sdo $USB/1-15/1-15:1.0/host19/target19:0:0/19:0:0:0 WD "My Book" 5860533168 0 GRANDE1
Ho=$(huella sdo)
rc=0
raiz formatear sdo "$Ho" fat32 X > "$TMP/sal.txt" 2>&1 || rc=$?
es "disco de 3 TB: FAT32 se niega antes de borrar nada" '[ "$rc" != 0 ] && grep -q "exFAT" "$TMP/sal.txt" && ! grep -q "wipefs\|sfdisk\|mkfs" "$TMP/ordenes"'
raiz formatear sdo "$Ho" exfat X > /dev/null 2>&1
es "disco de 3 TB: exFAT con tabla GPT" 'grep -qx "label: gpt" "$TMP/sfdisk.entrada" && grep -q "^mkfs.exfat" "$TMP/ordenes"'

# 4. Grabar imágenes (en sdk, de 64 MB, llena de basura al empezar).
basura() { head -c 67108864 /dev/zero | tr '\0' '\377' > "$D/sdk"; }
basura
Hk=$(huella sdk)
head -c 3145728 /dev/urandom > "$TMP/imagen.iso"
raiz grabar sdk "$Hk" "$TMP/imagen.iso" comprobar > "$TMP/sal.txt" 2>&1
es "graba la imagen exacta" 'cmp -s -n 3145728 "$TMP/imagen.iso" "$D/sdk"'
es "antes la cierra" 'grep -qx "umount /media/ana/GRABAR" "$TMP/ordenes"'
es "borra el final (la copia de GPT) por el mismo descriptor, sin wipefs" \
	'[ "$(tail -c 1048576 "$D/sdk" | tr -d "\0" | wc -c)" = 0 ] && [ "$(wc -c < "$D/sdk")" = 67108864 ] && ! grep -q wipefs "$TMP/ordenes"'
es "avance con \"#% \" hasta 100" 'grep -q "^#% [0-9]* " "$TMP/sal.txt" && grep -q "^#% 100 " "$TMP/sal.txt"'
es "comprueba la memoria al final" 'grep -q "^#% 100 Comprobando" "$TMP/sal.txt"'
es "guarda todo y relee las particiones" 'grep -qx "blockdev --flushbufs $D/sdk" "$TMP/ordenes" && grep -qx "blockdev --rereadpt $D/sdk" "$TMP/ordenes"'
es "queda en el registro" 'grep -q "grabada /dev/sdk y comprobada" "$TMP/usb.log"'
suma=$(sha256sum "$TMP/imagen.iso" | cut -c1-64)
basura
raiz grabar sdk "$Hk" "$TMP/imagen.iso" "sha256=$suma" > /dev/null 2>&1
es "con la suma de la ventana: graba si la imagen es la misma" 'cmp -s -n 3145728 "$TMP/imagen.iso" "$D/sdk"'
rc=0
raiz grabar sdk "$Hk" "$TMP/imagen.iso" "sha256=$(printf x | sha256sum | cut -c1-64)" > "$TMP/sal.txt" 2>&1 || rc=$?
es "si la imagen cambió después de comprobarla, lo dice" '[ "$rc" = 1 ] && grep -q "cambió después" "$TMP/sal.txt"'
rc=0
raiz grabar sdk "$Hk" "$TMP/imagen.iso" sha256=xyz > /dev/null 2>&1 || rc=$?
es "rechaza opciones desconocidas" '[ "$rc" = 2 ] && [ ! -s "$TMP/ordenes" ]'
: > "$TMP/vacia.iso"
rc=0
basura
raiz grabar sdk "$Hk" "$TMP/vacia.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "rechaza una imagen vacía" '[ "$rc" = 1 ] && grep -q "vacía" "$TMP/sal.txt" && ! grep -q umount "$TMP/ordenes"'
Hj=$(huella sdj)
rc=0
raiz grabar sdj "$Hj" "$TMP/imagen.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "rechaza una imagen que no cabe" '[ "$rc" = 1 ] && grep -q "no cabe" "$TMP/sal.txt" && [ ! -s "$D/sdj" ]'
rc=0
raiz grabar sdk "$Hk" "$D" > "$TMP/sal.txt" 2>&1 || rc=$?
es "rechaza algo que no es un archivo" '[ "$rc" = 1 ] && ! grep -q umount "$TMP/ordenes"'
mkfifo "$TMP/tubo.iso"
rc=0
raiz grabar sdk "$Hk" "$TMP/tubo.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "no se queda esperando en una tubería" '[ "$rc" = 1 ]'
# La imagen guardada en la misma memoria: su número de disco es el de
# una partición de sdk.
st=$(python3 -c 'import os,sys; s=os.stat(sys.argv[1]); print("%d:%d" % (os.major(s.st_dev), os.minor(s.st_dev)))' "$TMP/imagen.iso")
cp "$SYS/block/sdk/sdk1/dev" "$TMP/dev.guardado"
echo "$st" > "$SYS/block/sdk/sdk1/dev"
rc=0
raiz grabar sdk "$Hk" "$TMP/imagen.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "rechaza grabar una imagen guardada en la misma memoria" '[ "$rc" = 1 ] && grep -q "misma memoria" "$TMP/sal.txt" && ! grep -q umount "$TMP/ordenes"'
cp "$TMP/dev.guardado" "$SYS/block/sdk/sdk1/dev"
# Cancelar mientras se cierra la memoria: no se borra nada.
cp "$B/umount" "$TMP/umount.guardado"
printf '/bin/sleep 1\n' >> "$B/umount"
basura
rc=0
{ echo cancelar; sleep 3; } | python3 "$PROG" --raiz grabar sdk "$Hk" "$TMP/imagen.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "cancelar antes de empezar: la memoria queda intacta" '[ "$rc" = 4 ] && [ "$(head -c 1048576 "$D/sdk" | tr -d "\377" | wc -c)" = 0 ] && [ "$(tail -c 1048576 "$D/sdk" | tr -d "\377" | wc -c)" = 0 ]'
cp "$TMP/umount.guardado" "$B/umount"
# Cancelar: la ventana escribe "cancelar" en la entrada.
# Una memoria lenta (0,3 s por bloque), para alcanzar a cancelar.
cat > "$TMP/lenta.py" <<'EOF'
import os, runpy, sys, time
original = os.pwrite
def pwrite(fd, datos, desde):
    time.sleep(0.3)
    return original(fd, datos, desde)
os.pwrite = pwrite
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name="__main__")
EOF
head -c 41943040 /dev/urandom > "$TMP/grande.iso"
basura
rc=0
{ sleep 0.8; echo cancelar; sleep 3; } | python3 "$TMP/lenta.py" "$PROG" --raiz grabar sdk "$Hk" "$TMP/grande.iso" > "$TMP/sal.txt" 2>&1 || rc=$?
es "\"cancelar\" detiene la grabación (código 4)" '[ "$rc" = 4 ] && grep -q "cancelado" "$TMP/usb.log" && ! cmp -s -n 41943040 "$TMP/grande.iso" "$D/sdk"'
# La comprobación descubre una memoria que no guarda bien (falsa).
cat > "$TMP/falsa.py" <<'EOF'
import os, runpy, sys
original = os.pwrite
def pwrite(fd, datos, desde):
    # Una memoria falsa: lo que pasa del primer mega no se guarda.
    if desde >= 1048576:
        return len(datos)
    return original(fd, datos[:max(0, 1048576 - desde)], desde) and len(datos)
os.pwrite = pwrite
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name="__main__")
EOF
basura
rc=0
python3 "$TMP/falsa.py" "$PROG" --raiz grabar sdk "$Hk" "$TMP/imagen.iso" comprobar > "$TMP/sal.txt" 2>&1 || rc=$?
es "la comprobación descubre una memoria falsa o dañada" '[ "$rc" = 1 ] && grep -q "no guardó bien" "$TMP/sal.txt"'

# 5. Una operación a la vez.
cat > "$B/wipefs" <<EOF
#!/bin/sh
PATH="\$PATH:/usr/bin:/bin"
echo "wipefs \$*" >> "$TMP/ordenes"
sleep 2
EOF
chmod 755 "$B/wipefs"
: > "$TMP/ordenes"
python3 "$PROG" --raiz formatear sdb "$H" fat32 A > /dev/null 2>&1 &
primero=$!
# Hasta que el primero tenga el candado y esté borrando.
i=0
while ! grep -q wipefs "$TMP/ordenes" && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
rc=0
python3 "$PROG" --raiz formatear sdb "$H" fat32 B > "$TMP/sal.txt" 2>&1 || rc=$?
wait "$primero" || true
es "dos operaciones no se pisan (la segunda se niega y avisa)" '[ "$rc" = 75 ] && grep -q "Otra ventana" "$TMP/sal.txt" && ! grep -q -- "-n B " "$TMP/ordenes"'

# 6. Lo que la ventana usa sin ser administrador.
for x in sdb sdm mmcblk1; do
	es "la huella de $x no depende del idioma" \
		'[ "$(LC_ALL= LC_MESSAGES= LANG=en_US.UTF-8 huella $x)" = "$(LC_ALL= LC_MESSAGES= LANG=es_CO.UTF-8 huella $x)" ]'
done
ln -s ../sdm1 "$D/disk/by-label/FOTOS\\x20MAM\\xc3\\x81"
mkdir -p "$SYS/block/sdm/sdm1"
echo 1 > "$SYS/block/sdm/sdm1/partition"
: > "$D/sdm1"
es "nombre de la memoria con espacios y acentos (by-label los escribe en \\x..)" \
	'[ "$(python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); print(\"|\".join(m[\"etiquetas\"](\"sdm\")))" "$PROG")" = "FOTOS MAMÁ" ]'
tabla() { python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); print(m['tabla_particiones'](int(sys.argv[2]), sys.argv[3]))" "$PROG" "$@"; }
es "memoria normal: tabla MBR (la leen todos los aparatos)" 'tabla 31914983424 fat32 | grep -qx "label: dos"'
es "disco de más de 2 TB: tabla GPT (MBR no llega)" \
	'tabla 3000592982016 exfat | grep -qx "label: gpt" && tabla 3000592982016 exfat | grep -q "EBD0A0A2-B9E5-4433-87C0-68B6B72699C7" && tabla 3000592982016 ext4 | grep -qx ",,L"'
es "etiqueta FAT32: mayúsculas, sin acentos, 11 letras" \
	'[ "$(python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); print(m[\"limpiar_etiqueta\"](\"Fotos de mamá: 2024\", \"fat32\"))" "$PROG")" = "FOTOS DE MA" ]'
es "etiqueta ext4: 16 bytes aunque tenga acentos" \
	'[ "$(python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); print(len(m[\"limpiar_etiqueta\"](\"ññññññññññ\", \"ext4\").encode()))" "$PROG")" -le 16 ]'
printf '%s  imagen.iso\n' "$(sha256sum "$TMP/imagen.iso" | cut -c1-64)" > "$TMP/imagen.iso.sha256"
es "encuentra la suma publicada (.sha256, como Lázaro)" \
	'python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(s != m[\"sha256\"](sys.argv[2]))" "$PROG" "$TMP/imagen.iso"'
mkdir "$TMP/sola"
cp "$TMP/imagen.iso" "$TMP/sola/imagen.iso"
sha256sum "$TMP/sola/imagen.iso" | cut -c1-64 > "$TMP/sola/imagen.iso.sha256"
es "también un .sha256 con la suma sola (sin nombre de archivo)" \
	'python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(not s or s != m[\"sha256\"](sys.argv[2]))" "$PROG" "$TMP/sola/imagen.iso"'
cp "$TMP/imagen.iso" "$TMP/sola/lazaro (1).iso"
printf '%s  lazaro.iso\n' "$(sha256sum "$TMP/imagen.iso" | cut -c1-64)" > "$TMP/sola/lazaro (1).iso.sha256"
es "imagen bajada con otro nombre: usa la suma de su .sha256" \
	'python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(not s)" "$PROG" "$TMP/sola/lazaro (1).iso"'
printf '%s  imagen.iso\n' "$(printf x | sha256sum | cut -c1-64)" > "$TMP/sola/copia.iso.sha256"
cp "$TMP/imagen.iso" "$TMP/sola/copia.iso"
es "pero no la de otro archivo que está ahí mismo" \
	'python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(bool(s))" "$PROG" "$TMP/sola/copia.iso"'
mkfifo "$TMP/sola/tubo.iso.sha256" 2>/dev/null && : > "$TMP/sola/tubo.iso" &&
	es "un .sha256 que no es archivo normal no la cuelga" \
		'timeout 10 python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(bool(s))" "$PROG" "$TMP/sola/tubo.iso"'
mkdir "$TMP/ubuntu"
head -c 1000 /dev/urandom > "$TMP/ubuntu/ubuntu.iso"
printf '%s *ubuntu.iso\n%s *otra.iso\n' "$(sha256sum "$TMP/ubuntu/ubuntu.iso" | cut -c1-64)" "$(printf x | sha256sum | cut -c1-64)" > "$TMP/ubuntu/SHA256SUMS"
es "y en una lista SHA256SUMS" \
	'python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); s,_=m[\"suma_esperada\"](sys.argv[2]); sys.exit(s != m[\"sha256\"](sys.argv[2]))" "$PROG" "$TMP/ubuntu/ubuntu.iso"'
analizar() { python3 -c "import runpy,sys; m=runpy.run_path(sys.argv[1]); print('|'.join(m['analizar_imagen'](sys.argv[2])))" "$PROG" "$1"; }
head -c 40000 /dev/zero > "$TMP/dvd.iso"
es "avisa si la ISO no arranca desde USB" 'analizar "$TMP/dvd.iso" | grep -q "^|.*DVD"'
cp "$TMP/dvd.iso" "$TMP/win.iso"
printf 'CCCOMA_X64FRE_ES-ES_DV9' | dd of="$TMP/win.iso" bs=1 seek=32808 conv=notrunc 2>/dev/null
es "avisa si es una imagen de Windows" 'analizar "$TMP/win.iso" | grep -q "^|.*Windows"'
cp "$TMP/dvd.iso" "$TMP/buena.iso"
printf '\125\252' | dd of="$TMP/buena.iso" bs=1 seek=510 conv=notrunc 2>/dev/null
es "una ISO híbrida (como la de Lázaro) no tiene avisos" '[ "$(analizar "$TMP/buena.iso")" = "|" ]'
: > "$TMP/lazaro.iso.xz"
echo x > "$TMP/lazaro.iso.xz"
es "una imagen comprimida no se graba" 'analizar "$TMP/lazaro.iso.xz" | grep -q "comprimida.*|$"'

# 7. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas" 'grep -qw "lazaro-usb" "$DIR/repo/herramientas.sh"'
es "menú con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-usb|Exec=/usr/local/sbin/lazaro-usb|" "$DIR/repo/herramientas.sh" && grep -q "s|^Exec=lazaro-usb|Exec=/usr/local/sbin/lazaro-usb|" "$DIR/live/usr/sbin/lazaro-instalar"'
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-usb" "$DIR/live/usr/sbin/lazaro-instalar"'
es "menú: Memorias USB" 'grep -qx "Name=Memorias USB" "$DIR/live/usr/share/lazaro/lazaro-usb.desktop" && grep -qx "Exec=lazaro-usb" "$DIR/live/usr/share/lazaro/lazaro-usb.desktop"'
es "botón de la Bienvenida, solo en el sistema instalado" 'grep -qx "Ejecutar=lazaro-usb" "$DIR/live/usr/share/lazaro/bienvenida/funciones/32-usb.conf" && grep -qx "Donde=instalado" "$DIR/live/usr/share/lazaro/bienvenida/funciones/32-usb.conf"'
es "el diagnóstico junta su registro" 'grep -q "lazaro-usb.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "capturas para el manual" 'grep -q "foto usb " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
