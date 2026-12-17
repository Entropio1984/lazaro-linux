#!/bin/sh
# Prueba Lázaro Impresoras sin ventanas ni impresoras de verdad:
#   - el buscador de modelos (tolera espacios, palabras de más y errores);
#   - el papel según la región, los nombres de las colas y el estado de
#     las impresoras en palabras;
#   - la detección por USB (un /sys de mentira) y por la red (una
#     respuesta mDNS armada a mano);
#   - la elección del controlador y la parte de administrador, con lpadmin,
#     lpinfo, apk... de mentira (anotan con qué se los llamó);
#   - el armado del catálogo con paquetes de mentira y, dentro de Alpine
#     como root, con los controladores de verdad;
#   - que el instalador, el paquete de herramientas y la Bienvenida lo
#     lleven.
#
#   sh pruebas/impresoras.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-impresoras"
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
export PYTHONDONTWRITEBYTECODE=1
unset LC_ALL LC_MESSAGES LC_PAPER LANGUAGE
export LANG=C
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Ni las memorias USB ni el candado de apk del equipo donde se prueba.
export LAZARO_MEDIA="$TMP/sin-media" LAZARO_CANDADO_APK="$TMP/apk.lock"

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

es "el programa compila" 'python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$PROG"'
es "el armador del catálogo compila" 'python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$DIR/perfil/catalogo-impresoras.py"'
es "sintaxis de catalogo-impresoras.sh" 'sh -n "$DIR/perfil/catalogo-impresoras.sh"'
rc=0; python3 "$PROG" --otra > /dev/null 2> "$TMP/otra.txt" || rc=$?
es "una orden desconocida se rechaza" '[ "$rc" = 2 ] && grep -q "^Uso: lazaro-impresoras" "$TMP/otra.txt"'

# Catálogo de muestra (el de verdad se arma al compilar).
cat > "$TMP/cat.tsv" <<'EOF'
# muestra
Epson	Epson L3250 Series	total	epson-inkjet-printer-escpr|Epson L3250 Series;gutenprint-cups|Epson L3250	si
Epson	Epson L3210 Series	total	epson-inkjet-printer-escpr|Epson L3210 Series	si
Epson	Epson Stylus C88	basico	gutenprint-cups|Epson Stylus C88	no
HP	HP DeskJet 2130 Series	total	hplip|HP DeskJet 2130 Series	si
HP	HP LaserJet 1020	atencion	hplip|HP LaserJet 1020	no	hp-plugin
Brother	Brother HL-1210W series	total	brlaser|Brother HL-1210W series;gutenprint-cups|Brother HL-1210W	no
Canon	Canon PIXMA MG2500	basico	gutenprint-cups|Canon PIXMA MG2500	si
EOF
export LAZARO_IMPRESORAS_CATALOGO="$TMP/cat.tsv"

primero() { python3 "$PROG" --buscar "$@" | head -n 1 | cut -f2; }
for q in "L 3250" "EcoTank L3250" "l3250" "epson l3250 series"; do
	es "buscar «$q» da la L3250" '[ "$(primero "$q")" = "Epson L3250 Series" ]'
done
es "buscar con un error de tipeo («dekjet 2130»)" '[ "$(primero "dekjet 2130")" = "HP DeskJet 2130 Series" ]'
es "buscar con los números cambiados («HL1201W»)" '[ "$(primero HL1201W)" = "Brother HL-1210W series" ]'
es "buscar sin guion («HL1210W»)" '[ "$(primero HL1210W)" = "Brother HL-1210W series" ]'
es "buscar dentro de una marca" '[ "$(primero 2130 Epson)" = "" ] && [ "$(primero 2130 HP)" = "HP DeskJet 2130 Series" ]'
rc=0; python3 "$PROG" --buscar "zz 9999" > "$TMP/nada.txt" || rc=$?
es "un modelo que no existe no da nada (sin fallar)" '[ "$rc" = 0 ] && [ ! -s "$TMP/nada.txt" ]'
rc=0; python3 "$PROG" --buscar "l3250" > /dev/null || rc=$?
es "buscar termina bien" '[ "$rc" = 0 ]'

# Funciones sueltas del programa (sin GTK).
cat > "$TMP/f.py" <<'EOF'
import importlib.machinery, importlib.util, json, os, struct, sys
c = importlib.machinery.SourceFileLoader("li", sys.argv[1])
s = importlib.util.spec_from_loader("li", c)
li = importlib.util.module_from_spec(s)
c.exec_module(li)
orden = sys.argv[2]
if orden == "papel":
    for l in sys.argv[3:]:
        print(l, li.papel_de_la_region(l))
elif orden == "cola":
    print(li.nombre_de_cola("Epson EcoTank L3250", ["Epson_EcoTank_L3250"]))
    print(li.nombre_de_cola("Impresora de la cocina ñ/á"))
elif orden == "lpstat":
    p = ("printer Epson_L3250 is idle.  enabled since Thu\n\tDescription: Epson EcoTank L3250\n\tAlerts: none\n"
         "printer HP_2130 disabled since Thu -\n\tPaused\n\tDescription: HP DeskJet 2130\n\tAlerts: media-empty-error\n"
         "printer Brother now printing Brother-7.  enabled since Thu\n\tDescription: Brother\n\tAlerts: offline-report\n")
    for i in li.leer_lpstat(p, "system default destination: Epson_L3250\n", "HP_2130-12 ana 1 x\nHP_2130-13 ana 1 x\nBrother-2-5 ana 1 x\n"):
        print("%s|%s|%s|%s|%d" % (i["cola"], i["descripcion"], i["predeterminada"], li.estado_en_palabras(i), i["trabajos"]))
elif orden == "usb":
    for d in li.detectar_usb(sys.argv[3]):
        print("%s|%s|%s" % (d["marca"], d["modelo"], d["serie"]))
elif orden == "mdns":
    def nombre(n):
        return li._nombre_dns(n)
    def rr(n, tipo, datos):
        return nombre(n) + struct.pack("!HHIH", tipo, 0x8001, 120, len(datos)) + datos
    inst = "EPSON L3250 Series._ipp._tcp.local"
    txt = b"".join(bytes([len(x)]) + x for x in [b"ty=EPSON L3250 Series", b"rp=ipp/print", b"pdl=application/octet-stream,image/pwg-raster,image/urf", b"UUID=abcd-1234", b"adminurl=http://EPSON.local/"])
    srv = struct.pack("!HHH", 0, 0, 631) + nombre("EPSON123.local")
    paq = struct.pack("!6H", 0, 0x8400, 0, 1, 0, 3)
    paq += rr("_ipp._tcp.local", 12, nombre(inst))
    paq += rr(inst, 33, srv) + rr(inst, 16, txt) + rr("EPSON123.local", 1, bytes([192, 168, 1, 50]))
    for e in li.impresoras_de_registros(li.leer_respuesta_mdns(paq)):
        print(json.dumps({k: e[k] for k in ("marca", "modelo", "uri", "uri_dnssd", "sin_controlador", "panel")}, sort_keys=True))
elif orden == "ipps":
    def rr(n, tipo, datos):
        return li._nombre_dns(n) + struct.pack("!HHIH", tipo, 1, 120, len(datos)) + datos
    inst = "Brother HL-L2350DW._ipps._tcp.local"
    txt = b"".join(bytes([len(x)]) + x for x in [b"ty=Brother HL-L2350DW", b"rp=ipp/print", b"pdl=image/pwg-raster"])
    paq = struct.pack("!6H", 0, 0x8400, 0, 4, 0, 0)
    paq += rr("_ipps._tcp.local", 12, li._nombre_dns(inst)) + rr(inst, 33, struct.pack("!HHH", 0, 0, 443) + li._nombre_dns("brn.local"))
    paq += rr(inst, 16, txt) + rr("brn.local", 1, bytes([10, 0, 0, 7]))
    for e in li.impresoras_de_registros(li.leer_respuesta_mdns(paq)):
        print(e["uri"], e["sin_controlador"])
elif orden == "controlador":
    lpinfo = open(sys.argv[3]).read()
    alt = [("epson-inkjet-printer-escpr", "Epson L3250 Series"), ("gutenprint-cups", "Epson L3250")]
    for ppd, d in li.elegir_controladores(lpinfo, alt, "Epson", "L3250") + li.genericos(lpinfo, False):
        print(ppd)
    print("--")
    for ppd, d in li.elegir_controladores(lpinfo, [], "HP", "DeskJet 2130 Series"):
        print(ppd)
elif orden == "paquetes":
    cat = li.leer_catalogo()
    e = [x for x in cat if x["modelo"] == "Epson L3250 Series"][0]
    print(" ".join(li.paquetes_para({"conexion": "usb", "modelo_catalogo": e})))
    print(" ".join(li.paquetes_para({"conexion": "red", "sin_controlador": True})))
    print(" ".join(li.paquetes_para({"conexion": "usb", "marca": "Samsung"})))
    red = {"conexion": "red", "sin_controlador": True, "modelo_catalogo": e}
    print(" ".join(li.paquetes_para(red)))
    print(" ".join(li.paquetes_para(red, con_controlador=True)))
elif orden == "gestionar":
    print(li.gestionar("borrar-todo", "x")[0], li.gestionar("quitar", "a;rm -rf")[0])
elif orden == "direccion":
    for t in sys.argv[3:]:
        print(t, li.separar_direccion(t))
elif orden == "panel":
    for t in sys.argv[3:]:
        print(t, "->", li.panel_seguro(t) or "nada")
elif orden == "hplip-ppd":
    e = {"modelo": "HP LaserJet 1018", "alternativas": [("hplip-ppd", "HP LaserJet 1018")]}
    print(" ".join(li.paquetes_para({"conexion": "usb", "modelo_catalogo": e})))
    lpinfo = "lsb/usr/HP/hp-laserjet_1018.ppd.gz HP LaserJet 1018, hpcups 3.26.6\n"
    print(li.elegir_controladores(lpinfo, [("hplip-ppd", "HP LaserJet 1018")], "HP", "LaserJet 1018"))
elif orden == "usb-repo":
    print(len(li.repos_usb(["cups", "epson-inkjet-printer-escpr"])), len(li.repos_usb(["cups", "hplip"])), len(li.repos_usb()))
elif orden == "generador":
    c = importlib.machinery.SourceFileLoader("gen", sys.argv[3])
    s = importlib.util.spec_from_loader("gen", c)
    gen = importlib.util.module_from_spec(s)
    c.exec_module(gen)
    print("[" + gen.sin_comentario('Attribute "cupsUrl" "" "http://x.org/{" // nota') + "]")
    print("[" + gen.sin_comentario('ModelName "Uno \\" // dos" // nota') + "]")
    import tempfile
    tmp = tempfile.TemporaryDirectory()
    d = tmp.name
    open(os.path.join(d, "x.drv"), "w").write('Manufacturer "Brother"\n{\n  ModelName "HL \\" { \\" A"\n}\n{\n  ModelName "HL-B"\n}\n')
    print("drv:" + "|".join(n for _f, n in gen.modelos_drv(d)))
    for m in ("Epson L3250 Series", "Epson L805", "Epson L1800", "Epson L120", "Epson L4260"):
        print(m, bool(gen.MULTIFUNCION.search(m)))
EOF
f() { python3 "$TMP/f.py" "$PROG" "$@"; }

f papel es_CO.UTF-8 es_ES.UTF-8 pt_BR.UTF-8 en_US.UTF-8 es_MX es_AR.UTF-8 C > "$TMP/papel.txt"
es "papel: Carta en Colombia, México y EE. UU.; A4 en España, Brasil, Argentina" \
	'[ "$(tr "\n" " " < "$TMP/papel.txt")" = "es_CO.UTF-8 Letter es_ES.UTF-8 A4 pt_BR.UTF-8 A4 en_US.UTF-8 Letter es_MX Letter es_AR.UTF-8 A4 C A4 " ]'
f cola > "$TMP/cola.txt"
es "nombre de cola: sin espacios, sin tildes y sin repetir" \
	'[ "$(sed -n 1p "$TMP/cola.txt")" = Epson_EcoTank_L3250_2 ] && [ "$(sed -n 2p "$TMP/cola.txt")" = Impresora_de_la_cocina_n_a ]'
f lpstat > "$TMP/lpstat.txt"
es "estado: lista y predeterminada" 'grep -qx "Epson_L3250|Epson EcoTank L3250|True|Lista|0" "$TMP/lpstat.txt"'
es "estado: en pausa con 2 trabajos" 'grep -qx "HP_2130|HP DeskJet 2130|False|En pausa: no imprime hasta que la reanudes|2" "$TMP/lpstat.txt"'
es "estado: apagada o desconectada (un trabajo de la cola Brother-2 no es de Brother)" 'grep -qx "Brother|Brother|False|Apagada o desconectada|0" "$TMP/lpstat.txt"'

# /sys de mentira: una Epson por USB con su identificación IEEE 1284.
S="$TMP/sys"
D="$S/devices/usb1/1-1"
I="$D/1-1:1.0"
mkdir -p "$S/bus/usb/devices" "$S/class/usbmisc" "$I/usbmisc/lp0"
echo "Seiko Epson" > "$D/manufacturer"
echo "USB Printer" > "$D/product"
echo 04b8 > "$D/idVendor"
echo X5ABC > "$D/serial"
echo 07 > "$I/bInterfaceClass"
echo "MFG:EPSON;CMD:ESCPL2,BDC;MDL:L3250 Series;CLS:PRINTER;DES:EPSON L3250 Series;" > "$I/ieee1284_id"
ln -s ../.. "$I/usbmisc/lp0/device"
ln -s "$D" "$S/bus/usb/devices/1-1"
ln -s "$I" "$S/bus/usb/devices/1-1:1.0"
ln -s "$I/usbmisc/lp0" "$S/class/usbmisc/lp0"
f usb "$S" > "$TMP/usb.txt"
es "USB: marca y modelo reales de la impresora" 'grep -qx "Epson|L3250 Series|X5ABC" "$TMP/usb.txt"'

f mdns > "$TMP/mdns.txt"
es "red: la impresora que se anuncia (mDNS)" 'grep -q "\"uri\": \"ipp://192.168.1.50:631/ipp/print\"" "$TMP/mdns.txt"'
es "red: imprime sin controlador (IPP Everywhere)" 'grep -q "\"sin_controlador\": true" "$TMP/mdns.txt"'
es "red: dirección por nombre y panel de la impresora" \
	'grep -q "dnssd://EPSON%20L3250%20Series._ipp._tcp.local/?uuid=abcd-1234" "$TMP/mdns.txt" && grep -q "\"panel\": \"http://EPSON.local/\"" "$TMP/mdns.txt"'

cat > "$TMP/lpinfo.txt" <<'EOF'
everywhere IPP Everywhere
gutenprint.5.3://escp2-l3250/expert Epson L3250 - CUPS+Gutenprint v5.3.5
gutenprint.5.3://escp2-l3250/simple Epson L3250 - CUPS+Gutenprint v5.3.5 Simplified
gutenprint/5.3/Global/stp-escp2-l3250.5.3.ppd.gz Epson L3250 - CUPS+Gutenprint v5.3.5
epson-inkjet-printer-escpr/Epson-L3250_Series-epson-escpr-en.ppd Epson L3250 Series , Epson Inkjet Printer Driver (ESC/P-R) for Linux
epson-inkjet-printer-escpr/Epson-L3210_Series-epson-escpr-en.ppd Epson L3210 Series , Epson Inkjet Printer Driver (ESC/P-R) for Linux
drv:///hpcups.drv/hp-deskjet_2130_series.ppd HP Deskjet 2130 Series, hpcups 3.26.6
drv:///sample.drv/generic.ppd Generic PostScript Printer
drv:///sample.drv/generpcl.ppd Generic PCL Laser Printer
EOF
f controlador "$TMP/lpinfo.txt" > "$TMP/ctl.txt"
es "controlador: primero el de Epson, después Gutenprint, después el genérico" \
	'[ "$(sed -n 1,3p "$TMP/ctl.txt" | tr "\n" " ")" = "epson-inkjet-printer-escpr/Epson-L3250_Series-epson-escpr-en.ppd gutenprint.5.3://escp2-l3250/simple drv:///sample.drv/generic.ppd " ]'
es "controlador: sin catálogo, por marca y modelo" '[ "$(sed -n "/^--$/{n;p}" "$TMP/ctl.txt")" = "drv:///hpcups.drv/hp-deskjet_2130_series.ppd" ]'
f paquetes > "$TMP/paq.txt"
es "paquetes: CUPS y el controlador del modelo" \
	'[ "$(sed -n 1p "$TMP/paq.txt")" = "cups cups-openrc cups-client cups-filters epson-inkjet-printer-escpr gutenprint-cups" ]'
es "paquetes: de red sin controlador, solo CUPS y avahi" \
	'[ "$(sed -n 2p "$TMP/paq.txt")" = "cups cups-openrc cups-client cups-filters avahi avahi-openrc" ]'
es "paquetes: de red sin controlador, aunque esté en el catálogo, no baja el de la marca" \
	'[ "$(sed -n 4p "$TMP/paq.txt")" = "cups cups-openrc cups-client cups-filters avahi avahi-openrc" ]'
es "paquetes: en el plan B sí baja el de la marca" 'sed -n 5p "$TMP/paq.txt" | grep -q " epson-inkjet-printer-escpr gutenprint-cups$"'
es "red: impresora que solo se anuncia como ipps" '[ "$(f ipps)" = "ipps://10.0.0.7:443/ipp/print True" ]'
es "paquetes: Samsung fuera del catálogo usa splix" 'sed -n 3p "$TMP/paq.txt" | grep -q " splix gutenprint-cups$"'
es "gestionar: rechaza acciones y nombres raros" '[ "$(f gestionar)" = "2 2" ]'
f direccion 192.168.1.50 192.168.1.50:631 fe80::1 "[fe80::1]:8631" impresora.local "a b" "1.2.3.4:99999" "x;y" 192.168.1.350 > "$TMP/dir.txt"
es "dirección escrita a mano: IPv4, con puerto, IPv6 y nombre" \
	'grep -qx "192.168.1.50 (.192.168.1.50., None)" "$TMP/dir.txt" && grep -qx "192.168.1.50:631 (.192.168.1.50., 631)" "$TMP/dir.txt" && grep -qx "fe80::1 (.\[fe80::1\]., None)" "$TMP/dir.txt" && grep -qx "\[fe80::1\]:8631 (.\[fe80::1\]., 8631)" "$TMP/dir.txt" && grep -qx "impresora.local (.impresora.local., None)" "$TMP/dir.txt"'
es "dirección escrita a mano: rechaza lo que no es una dirección" \
	'grep -qx "a b None" "$TMP/dir.txt" && grep -qx "1.2.3.4:99999 None" "$TMP/dir.txt" && grep -qx "x;y None" "$TMP/dir.txt" && grep -qx "192.168.1.350 None" "$TMP/dir.txt"'
f panel "http://EPSON123.local/PRESENTATION" "https://10.0.0.7/" "file:///etc/passwd" "javascript:alert(1)" "smb://x/y" > "$TMP/panel.txt"
es "panel de la impresora: solo páginas web (http o https)" \
	'grep -qx "http://EPSON123.local/PRESENTATION -> http://EPSON123.local/PRESENTATION" "$TMP/panel.txt" && grep -qx "https://10.0.0.7/ -> https://10.0.0.7/" "$TMP/panel.txt" && [ "$(grep -c -- "-> nada$" "$TMP/panel.txt")" = 3 ]'
f hplip-ppd > "$TMP/hpppd.txt"
es "hplip-ppd: también instala hplip (su filtro) y acepta PPD en lsb/usr/HP" \
	'sed -n 1p "$TMP/hpppd.txt" | grep -q " hplip hplip-ppd$" && sed -n 2p "$TMP/hpppd.txt" | grep -q "lsb/usr/HP/hp-laserjet_1018.ppd.gz"'
f generador "$DIR/perfil/catalogo-impresoras.py" > "$TMP/gen-f.txt"
es "catálogo: un // dentro de comillas no es un comentario" 'sed -n 1p "$TMP/gen-f.txt" | grep -qF "\"http://x.org/{\" ]" && sed -n 2p "$TMP/gen-f.txt" | grep -qF "// dos\" ]"'
es "catálogo: una comilla escapada en un .drv no desarma los bloques" 'grep -qx "drv:Brother HL \\\" { \\\" A|Brother HL-B" "$TMP/gen-f.txt"'
es "catálogo: escáner en L3250 y L4260, no en L805, L1800 ni L120" \
	'[ "$(sed -n 4,8p "$TMP/gen-f.txt" | tr "\n" "|")" = "Epson L3250 Series True|Epson L805 False|Epson L1800 False|Epson L120 False|Epson L4260 True|" ]'
# USB de Lázaro de mentira: la Ligera (sin controladores) y la Completa,
# con su índice firmado por una llave que este equipo conoce.
mkdir -p "$TMP/llaves" "$TMP/sin-llaves"
: > "$TMP/llaves/lazaro.rsa.pub"
export LAZARO_APK_KEYS="$TMP/llaves"
echo 3.25.1 > "$TMP/alpine-release"
export LAZARO_ALPINE_RELEASE="$TMP/alpine-release"
for ed in ligera completa; do
	mkdir -p "$TMP/media/$ed/apks/x86_64" "$TMP/idx-$ed"
	echo 3.25.0 > "$TMP/media/$ed/.alpine-release"
	printf 'C:x\nP:cups\nV:1\n\n' > "$TMP/idx-$ed/APKINDEX"
	[ "$ed" = ligera ] || printf 'P:epson-inkjet-printer-escpr\nV:1\n\n' >> "$TMP/idx-$ed/APKINDEX"
	: > "$TMP/idx-$ed/.SIGN.RSA.lazaro.rsa.pub"
	tar -czf "$TMP/media/$ed/apks/x86_64/APKINDEX.tar.gz" -C "$TMP/idx-$ed" .SIGN.RSA.lazaro.rsa.pub APKINDEX
done
# El controlador solo para la otra arquitectura (x86) no sirve en x86_64.
mkdir -p "$TMP/media/ligera/apks/x86" "$TMP/idx-x86"
printf 'P:cups\nV:1\n\nP:epson-inkjet-printer-escpr\nV:1\n\n' > "$TMP/idx-x86/APKINDEX"
: > "$TMP/idx-x86/.SIGN.RSA.lazaro.rsa.pub"
tar -czf "$TMP/media/ligera/apks/x86/APKINDEX.tar.gz" -C "$TMP/idx-x86" .SIGN.RSA.lazaro.rsa.pub APKINDEX
es "USB de Lázaro: solo cuenta si trae lo que falta para esta arquitectura (la Ligera no trae controladores)" \
	'[ "$(LAZARO_MEDIA="$TMP/media" LAZARO_APK_ARCH=x86_64 f usb-repo)" = "1 0 2" ]'
es "USB de Lázaro: firmado con una llave que este equipo no tiene (la de la ISO), no cuenta ni para apk" \
	'[ "$(LAZARO_MEDIA="$TMP/media" LAZARO_APK_ARCH=x86_64 LAZARO_APK_KEYS="$TMP/sin-llaves" f usb-repo)" = "0 0 0" ]'
mkdir -p "$TMP/media-u/julian" "$TMP/media-v"
cp -a "$TMP/media/completa" "$TMP/media-u/julian/COMPLETA"
es "USB montado por el escritorio (/media/USUARIO/USB): también cuenta" \
	'[ "$(LAZARO_MEDIA="$TMP/media-u" LAZARO_APK_ARCH=x86_64 f usb-repo)" = "1 0 1" ]'
cp -a "$TMP/media/completa" "$TMP/media-v/VIEJA"
echo 3.24.2 > "$TMP/media-v/VIEJA/.alpine-release"
es "USB de otra versión de Alpine: no cuenta" \
	'[ "$(LAZARO_MEDIA="$TMP/media-v" LAZARO_APK_ARCH=x86_64 f usb-repo)" = "0 0 0" ]'

# Parte de administrador con programas de mentira.
B="$TMP/bin"
mkdir -p "$B"
for p in rc-update rc-service adduser lpadmin cupsenable cupsaccept cancel cupsdisable lp; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/llamadas"\nexit 0\n' "$p" "$TMP" > "$B/$p"
done
# apk: nada instalado todavía.
printf '#!/bin/sh\necho "apk $*" >> "%s/llamadas"\ncase "$1" in info) exit 1;; esac\nexit 0\n' "$TMP" > "$B/apk"
# lpstat: en el idioma de la sesión, como el de verdad con cups-lang.
printf '#!/bin/sh\necho "lpstat $*" >> "%s/llamadas"\ncase "$*" in -r) exit 0;; -d) if [ "${LC_ALL:-}" = C ]; then cat "%s/pred"; else echo "no hay un destino predeterminado"; fi;; -p*) exit 1;; esac\nexit 0\n' "$TMP" "$TMP" > "$B/lpstat"
echo "no system default destination" > "$TMP/pred"
printf '#!/bin/sh\ncase "$*" in *usb*) echo "direct usb://EPSON/L3250%%20Series?serial=X5ABC&interface=1";; -m) cat "%s/lpinfo.txt";; esac\n' "$TMP" > "$B/lpinfo"
printf '#!/bin/sh\necho "ana audio video"\n' > "$B/id"
chmod +x "$B"/*
raiz() { LAZARO_IMPRESORAS_PATH="$B:/usr/bin:/bin" LAZARO_IMPRESORAS_LOG="$TMP/log" python3 "$PROG" --raiz --idioma es_CO.UTF-8 "$@"; }
datos='{"conexion": "usb", "marca": "Epson", "modelo": "Epson L3250 Series", "serie": "X5ABC", "paquetes": ["cups", "cups-openrc", "cups-client", "cups-filters", "epson-inkjet-printer-escpr", "rm -rf /"], "nombre": "Epson L3250", "cola": "Epson_L3250", "usuario": "ana", "papel": "Letter", "alternativas": [["epson-inkjet-printer-escpr", "Epson L3250 Series"], ["gutenprint-cups", "Epson L3250"]], "intento": 0}'
rc=0; raiz configurar "$datos" > "$TMP/raiz.txt" 2>&1 || rc=$?
es "administrador: termina bien y dice la cola" '[ "$rc" = 0 ] && grep -qx "LAZARO-IMPRESORAS-COLA Epson_L3250" "$TMP/raiz.txt"'
es "administrador: avisa los pasos" 'grep -q "^# Configurando la impresora" "$TMP/raiz.txt"'
cp "$TMP/llamadas" "$TMP/llamadas1"
es "administrador: solo instala paquetes permitidos" 'grep -q "^apk.*add --upgrade.*epson-inkjet-printer-escpr" "$TMP/llamadas1" && ! grep -q "rm -rf" "$TMP/llamadas1"'
es "administrador: enciende CUPS al arrancar" 'grep -qx "rc-update add cupsd default" "$TMP/llamadas"'
es "administrador: la persona queda en lpadmin" 'grep -qx "adduser ana lpadmin" "$TMP/llamadas"'
es "administrador: crea la cola con su controlador, nombre y dirección USB" \
	'grep -q "^lpadmin -p Epson_L3250 -E -v usb://EPSON/L3250%20Series?serial=X5ABC&interface=1 -m epson-inkjet-printer-escpr/Epson-L3250_Series-epson-escpr-en.ppd -D Epson L3250" "$TMP/llamadas"'
es "administrador: papel Carta y predeterminada (no había otra)" \
	'grep -qx "lpadmin -p Epson_L3250 -o PageSize=Letter" "$TMP/llamadas" && grep -qx "lpadmin -d Epson_L3250" "$TMP/llamadas"'
es "administrador: deja registro" 'grep -q "Lista: Epson_L3250" "$TMP/log"'
: > "$TMP/llamadas"
rc=0; raiz configurar "$(echo "$datos" | sed 's/"intento": 0/"intento": 1/')" > "$TMP/raiz2.txt" 2>&1 || rc=$?
es "plan B: el segundo intento usa Gutenprint" 'grep -q "^lpadmin -p Epson_L3250 .* -m gutenprint.5.3://escp2-l3250/simple " "$TMP/llamadas"'
echo "system default destination: Otra" > "$TMP/pred"
: > "$TMP/llamadas"
raiz configurar "$datos" > /dev/null 2>&1 || true
es "administrador: si ya hay otra predeterminada, no la cambia" '! grep -q "^lpadmin -d" "$TMP/llamadas"'
echo "no system default destination" > "$TMP/pred"
rc=0; raiz configurar '{"conexion": "usb", "cola": "a b"}' > /dev/null 2>&1 || rc=$?
es "administrador: rechaza un nombre de cola raro" '[ "$rc" = 2 ]'
: > "$TMP/llamadas"
red='{"conexion": "red", "cola": "EPSON_L3250", "nombre": "EPSON L3250", "marca": "Epson", "modelo": "Epson L3250 Series", "paquetes": ["cups", "avahi"], "uri": "ipp://192.168.1.50:631/ipp/print", "uri_dnssd": "", "sin_controlador": true, "alternativas": [["epson-inkjet-printer-escpr", "Epson L3250 Series"], ["gutenprint-cups", "Epson L3250"]], "intento": 0}'
raiz configurar "$red" > "$TMP/red0.txt" 2>&1 || true
es "red: sin controlador (everywhere) y con avahi" \
	'grep -q "^lpadmin -p EPSON_L3250 -E -v ipp://192.168.1.50:631/ipp/print -m everywhere" "$TMP/llamadas" && grep -qx "rc-update add avahi-daemon default" "$TMP/llamadas"'
: > "$TMP/llamadas"
raiz configurar "$(echo "$red" | sed 's/"intento": 0/"intento": 1/')" > "$TMP/red1.txt" 2>&1 || true
es "red: el plan B de una impresora sin controlador es el controlador de la marca (no el segundo)" \
	'grep -q "^lpadmin -p EPSON_L3250 .* -m epson-inkjet-printer-escpr/Epson-L3250_Series-epson-escpr-en.ppd " "$TMP/llamadas" && grep -qx "LAZARO-IMPRESORAS-CANDIDATOS 5" "$TMP/red1.txt"'

: > "$TMP/llamadas"
raiz configurar '{"conexion": "ip", "ip": "fe80::1", "cola": "IPv6", "nombre": "IPv6", "paquetes": ["cups"]}' > /dev/null 2>&1 || true
es "dirección IPv6 escrita a mano, entre corchetes" 'grep -q "^lpadmin -p IPv6 -E -v ipp://\[fe80::1\]/ipp/print -m everywhere" "$TMP/llamadas"'
: > "$TMP/llamadas"
raiz configurar '{"conexion": "ip", "ip": "192.168.1.50:631", "cola": "Puerto", "nombre": "Puerto", "paquetes": ["cups"]}' > /dev/null 2>&1 || true
es "dirección con puerto: no se confunde con IPv6" 'grep -q "^lpadmin -p Puerto -E -v ipp://192.168.1.50:631/ipp/print -m everywhere" "$TMP/llamadas"'
: > "$TMP/llamadas"
raiz configurar '{"conexion": "ip", "ip": "192.168.1.70:9100", "cola": "Directa", "nombre": "Epson", "marca": "Epson", "modelo": "Epson L3250 Series", "paquetes": ["cups"], "alternativas": [["epson-inkjet-printer-escpr", "Epson L3250 Series"]]}' > /dev/null 2>&1 || true
es "dirección con el puerto 9100: impresión directa (socket://)" \
	'grep -q "^lpadmin -p Directa -E -v socket://192.168.1.70:9100 -m epson-inkjet-printer-escpr/" "$TMP/llamadas"'
# Con el USB de la Completa (lo trae todo): solo desde el USB, sin internet.
mkdir -p "$TMP/media-c/LAZARO/apks/x86_64" "$TMP/idx-c"
echo 3.25.0 > "$TMP/media-c/LAZARO/.alpine-release"
for q in cups cups-openrc cups-client cups-filters epson-inkjet-printer-escpr; do printf 'P:%s\nV:1\n\n' "$q"; done > "$TMP/idx-c/APKINDEX"
printf '' > "$TMP/idx-c/.SIGN.RSA.lazaro.rsa.pub"
tar -czf "$TMP/media-c/LAZARO/apks/x86_64/APKINDEX.tar.gz" -C "$TMP/idx-c" .SIGN.RSA.lazaro.rsa.pub APKINDEX
: > "$TMP/llamadas"
LAZARO_MEDIA="$TMP/media-c" LAZARO_APK_ARCH=x86_64 raiz configurar "$datos" > /dev/null 2>&1 || true
es "USB de la Completa: instala solo del USB, sin buscar en internet" \
	'grep -q "^apk --repository $TMP/media-c/LAZARO/apks --no-network --repositories-file /dev/null add " "$TMP/llamadas" && ! grep -q "^apk.* update" "$TMP/llamadas"'
: > "$TMP/llamadas"
LAZARO_MEDIA="$TMP/media-c" LAZARO_APK_ARCH=x86_64 LAZARO_APK_KEYS="$TMP/sin-llaves" raiz configurar "$datos" > /dev/null 2>&1 || true
es "USB con firma desconocida: no intenta solo con el USB, va a internet" \
	'! grep -q -- "--no-network" "$TMP/llamadas" && grep -q "^apk.* update -q" "$TMP/llamadas"'
rc=0; raiz configurar '{"conexion": "ip", "ip": "a b", "cola": "Mal", "paquetes": ["cups"]}' > /dev/null 2>&1 || rc=$?
: > "$TMP/llamadas"
raiz configurar '{"conexion": "ip", "ip": "192.168.1.60:8631", "cola": "Con_PPD", "nombre": "Epson", "marca": "Epson", "modelo": "Epson L3250 Series", "paquetes": ["cups"], "alternativas": [["epson-inkjet-printer-escpr", "Epson L3250 Series"]]}' > /dev/null 2>&1 || true
es "dirección con puerto y controlador: se queda con ese puerto (ipp://, no socket://)" \
	'grep -q "^lpadmin -p Con_PPD -E -v ipp://192.168.1.60:8631/ipp/print -m epson-inkjet-printer-escpr/" "$TMP/llamadas"'
es "dirección no válida: se rechaza" '[ "$rc" = 2 ]'
rc=0; LAZARO_IMPRESORAS_PATH="$B:/usr/bin:/bin" LAZARO_IMPRESORAS_LOG="$TMP/log" python3 "$PROG" --raiz --idioma ca_ES.UTF-8@valencia gestionar reanudar Epson_L3250 > /dev/null 2>&1 || rc=$?
es "idioma con @ (ca_ES.UTF-8@valencia): la parte de administrador lo acepta" '[ "$rc" = 0 ]'

# Armado del catálogo con paquetes de mentira.
C="$TMP/paquetes"
mkdir -p "$C/hplip/usr/share/cups/drv/hp" "$C/hplip/usr/share/hplip/data/models" "$C/hplip-ppd" \
	"$C/epson-inkjet-printer-escpr/usr/share/ppd/epson-inkjet-printer-escpr" "$C/brlaser/usr/share/cups/drv" \
	"$C/splix/usr/share/cups/model/samsung"
cat > "$C/hplip/usr/share/cups/drv/hp/hpcups.drv" <<'EOF'
Manufacturer "HP"
{
  Attribute "NickName" "" "HP Deskjet 2130 Series, hpcups 3.26.6"
  ModelName "HP Deskjet 2130 Series"
}
{
  ModelName "HP LaserJet Professional p1102"
}
EOF
printf '[deskjet_2130_series]\nplugin=0\nscan-type=1\n\n[laserjet_professional_p1102]\nplugin=1\nscan-type=0\n' \
	> "$C/hplip/usr/share/hplip/data/models/models.dat"
printf '*Manufacturer: "Epson"\n*ModelName: "Epson L3250 Series"\n*NickName: "Epson L3250 Series , Epson Inkjet Printer Driver (ESC/P-R) for Linux"\n' \
	| gzip > "$C/epson-inkjet-printer-escpr/usr/share/ppd/epson-inkjet-printer-escpr/Epson-L3250.ppd.gz"
printf '#include <font.defs>\nManufacturer "Brother"\n{\n  ModelName "HL-1210W series"\n}\n' > "$C/brlaser/usr/share/cups/drv/brlaser.drv"
printf '*Manufacturer: "Samsung"\n*ModelName: "Samsung ML-2160"\n*NickName: "Samsung ML-2160, SpliX V. 2.0.1"\n' > "$C/splix/usr/share/cups/model/samsung/ml2160.ppd"
# Sin la marca en el nombre: sigue siendo Samsung.
printf '*Manufacturer: "Samsung"\n*NickName: "ML-2165, SpliX V. 2.0.1"\n' > "$C/splix/usr/share/cups/model/samsung/ml2165.ppd"
mkdir -p "$C/gutenprint-cups/usr/share/cups/model/gutenprint/5.3/Global"
printf '*Manufacturer: "Canon"\n*ModelName: "Canon PIXMA iP4200"\n*NickName: "Canon PIXMA iP4200 - CUPS+Gutenprint v5.3.5 Simplified"\n' \
	| gzip > "$C/gutenprint-cups/usr/share/cups/model/gutenprint/5.3/Global/stp-bjc-PIXMA-iP4200.5.3.sim.ppd.gz"
# Un controlador genérico: no es una marca de impresora.
printf '*Manufacturer: "Generic"\n*NickName: "PCL 5e Printer - CUPS+Gutenprint v5.3.5"\n' \
	| gzip > "$C/gutenprint-cups/usr/share/cups/model/gutenprint/5.3/Global/stp-pcl-5e.5.3.ppd.gz"
printf '*Manufacturer: "Generic"\n*NickName: "Generic PCL 6 Printer - CUPS+Gutenprint v5.3.5"\n' \
	| gzip > "$C/gutenprint-cups/usr/share/cups/model/gutenprint/5.3/Global/stp-pcl-6.5.3.ppd.gz"
cat > "$C/gutenprint.txt" <<'EOF'
"gutenprint.5.3://escp2-l3250/expert" en "Epson" "Epson L3250 - CUPS+Gutenprint v5.3.5" ""
"gutenprint.5.3://escp2-l3250/simple" en "Epson" "Epson L3250 - CUPS+Gutenprint v5.3.5 Simplified" ""
"gutenprint.5.3://bjc-MG2500/simple" en "Canon" "Canon PIXMA MG2500 - CUPS+Gutenprint v5.3.5 Simplified" ""
"gutenprint.5.3://hp-lj_p1102/simple" en "HP" "HP LaserJet Professional P1102 - CUPS+Gutenprint v5.3.5 Simplified" ""
EOF
rc=0; LAZARO_CATALOGO_MINIMO=1 python3 "$DIR/perfil/catalogo-impresoras.py" "$C" > "$TMP/gen.tsv" 2> "$TMP/gen.err" || rc=$?
cat "$TMP/gen.err" >&2
es "catálogo: se arma" '[ "$rc" = 0 ] && [ "$(grep -vc "^#" "$TMP/gen.tsv")" = 8 ]'
es "catálogo: Epson con su controlador y Gutenprint de plan B" \
	'grep -qx "Epson	Epson L3250 Series	total	epson-inkjet-printer-escpr|Epson L3250 Series;gutenprint-cups|Epson L3250	si	" "$TMP/gen.tsv"'
es "catálogo: HP con escáner según hplip" 'grep -q "^HP	HP Deskjet 2130 Series	total	hplip|HP Deskjet 2130 Series	si" "$TMP/gen.tsv"'
es "catálogo: HP que pide el complemento cerrado pasa a Gutenprint" \
	'grep -q "^HP	HP LaserJet Professional P1102	basico	gutenprint-cups|.*	hp-plugin$" "$TMP/gen.tsv"'
es "catálogo: Brother (brlaser) y Samsung (splix)" \
	'grep -q "^Brother	Brother HL-1210W series	total	brlaser|" "$TMP/gen.tsv" && grep -q "^Samsung	Samsung ML-2160	total	splix|" "$TMP/gen.tsv"'
es "catálogo: un PPD sin la marca en el nombre no inventa una marca" \
	'grep -q "^Samsung	ML-2165	total	splix|" "$TMP/gen.tsv" && ! grep -qi "^Ml" "$TMP/gen.tsv"'
es "catálogo: «Generic» no aparece como marca (ni inventa «Pcl»)" '! grep -q "^Generic" "$TMP/gen.tsv" && ! grep -qi "^Pcl" "$TMP/gen.tsv"'
es "catálogo: Canon solo con Gutenprint es compatible básica" 'grep -q "^Canon	Canon PIXMA MG2500	basico	gutenprint-cups|" "$TMP/gen.tsv"'
es "catálogo: también lee los PPD de Gutenprint" 'grep -q "^Canon	Canon PIXMA iP4200	basico	gutenprint-cups|Canon PIXMA iP4200	" "$TMP/gen.tsv"'
rc=0; python3 "$DIR/perfil/catalogo-impresoras.py" "$C" > /dev/null 2>&1 || rc=$?
es "catálogo: falla si un controlador trae muy pocos modelos" '[ "$rc" = 1 ]'

# El catálogo de verdad: dentro de Alpine (como root, con internet).
if [ -f /etc/alpine-release ] && [ "$(id -u)" = 0 ]; then
	if sh "$DIR/perfil/catalogo-impresoras.sh" "$TMP/real.tsv" > "$TMP/real.err" 2>&1; then
		ok "catálogo real: se arma con los controladores de Alpine"
		cat "$TMP/real.err"
		export LAZARO_IMPRESORAS_CATALOGO="$TMP/real.tsv"
		for par in "l3250|epson-inkjet-printer-escpr" "deskjet 2130|hplip" "HL-L2350DW|brlaser" \
			"pixma ip4200|gutenprint-cups"; do
			q="${par%|*}"; p="${par#*|}"
			r="$(python3 "$PROG" --buscar "$q" | head -n 1)"
			echo "  $q -> $r"
			es "catálogo real: «$q» usa $p" 'printf "%s\n" "$r" | cut -f4 | grep -q "^$p"'
		done
		grep "^Samsung	.*	total	splix|" "$TMP/real.tsv" | head -n 3 | sed 's/^/  /'
		es "catálogo real: impresoras Samsung con splix" '[ "$(grep -c "^Samsung	.*	total	splix|" "$TMP/real.tsv")" -ge 20 ]'
		es "catálogo real: un error de tipeo no salta a otra marca («ML-2160»)" \
			'! python3 "$PROG" --buscar ML-2160 | head -n 1 | grep -q "^Epson"'
	else
		mal "catálogo real: no se pudo armar"
		cat "$TMP/real.err" >&2
	fi
else
	echo "(el catálogo de verdad se prueba dentro de Alpine, como root)"
fi

# Que llegue a los equipos.
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-impresoras" "$DIR/live/usr/sbin/lazaro-instalar"'
es "el instalador copia el catálogo" 'grep -q "impresoras.tsv" "$DIR/live/usr/sbin/lazaro-instalar"'
es "va en lazaro-herramientas (con su catálogo y su menú)" \
	'grep -qw "lazaro-impresoras" "$DIR/repo/herramientas.sh" && grep -q "catalogo-impresoras.sh" "$DIR/repo/herramientas.sh" && grep -q "lazaro-impresoras.desktop" "$DIR/repo/herramientas.sh"'
es "la ISO arma el catálogo" 'grep -q "catalogo-impresoras.sh" "$DIR/build.sh"'
es "menú de aplicaciones: Impresoras" 'grep -qx "Name=Impresoras" "$DIR/live/usr/share/lazaro/lazaro-impresoras.desktop" && grep -qx "Exec=lazaro-impresoras" "$DIR/live/usr/share/lazaro/lazaro-impresoras.desktop"'
es "el menú abre el programa aunque /usr/local/sbin no esté en el PATH" \
	'grep -q "s|^Exec=lazaro-impresoras|Exec=/usr/local/sbin/lazaro-impresoras|" "$DIR/live/usr/sbin/lazaro-instalar" && grep -q "s|^Exec=lazaro-impresoras|Exec=/usr/local/sbin/lazaro-impresoras|" "$DIR/repo/herramientas.sh"'
es "botón de la Bienvenida" 'grep -qx "Ejecutar=lazaro-impresoras" "$DIR/live/usr/share/lazaro/bienvenida/funciones/15-impresoras.conf"'
es "el diagnóstico junta lo de las impresoras" 'grep -q "lazaro-impresoras.log" "$DIR/live/usr/sbin/lazaro-diagnostico" && grep -q "corre lpstat -t" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "usa el candado de apk de Lázaro" 'grep -q "/run/lazaro-apk.lock" "$PROG"'

echo
if [ "$fallos" -eq 0 ]; then
	echo "Las $n pruebas pasaron."
else
	echo "Fallaron $fallos de $n pruebas." >&2
	exit 1
fi
