#!/bin/sh
# Prueba lazaro-red (botón "Carpetas en red" de la Bienvenida) sin
# ventanas, sin ser administrador y sin otros equipos en la red: respuestas
# mDNS y WS-Discovery de ejemplo, apk y exploradores de archivos de
# mentira:
#   - las direcciones que escribe la persona (\\equipo\carpeta, smb://,
#     solo la IP) y las que no sirven;
#   - leer las respuestas de los equipos (Mac/Linux por mDNS, Windows por
#     WS-Discovery), sin mostrarse a sí mismo y sin pedirle nada a una
#     dirección distinta de la que respondió;
#   - abrir en el explorador de cada escritorio y guardar en la barra
#     lateral;
#   - instalar el soporte smb:// (desde el USB de la Completa o internet),
#     el candado y el registro;
#   - que llegue a la ISO, al instalador y a los equipos instalados.
#
#   pruebas/red.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-red"
TMP="$(mktemp -d)"
trap '[ -n "${GUARDAR:-}" ] || rm -rf "$TMP"' EXIT
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE XDG_CURRENT_DESKTOP DESKTOP_SESSION XDG_CONFIG_HOME
export LANG=C
export LAZARO_RED_SIN_RED=1

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() {
	n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2
	[ ! -f "$TMP/sal.txt" ] || sed 's/^/    sal: /' "$TMP/sal.txt" | tail -n 15 >&2
}
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# 1. Direcciones.
norm() { python3 "$PROG" --normalizar "$1" 2>/dev/null || echo "NO"; }
es "barras invertidas (como en Windows)" '[ "$(norm "\\\\192.168.1.20\\Fotos")" = "smb://192.168.1.20/Fotos" ]'
es "solo la IP" '[ "$(norm 192.168.1.20)" = "smb://192.168.1.20/" ]'
es "smb:// con tildes y espacios" '[ "$(norm "smb://PC-Sala/Música compartida/")" = "smb://pc-sala/M%C3%BAsica%20compartida/" ]'
es "//equipo/carpeta" '[ "$(norm //nas/datos)" = "smb://nas/datos" ]'
es "subcarpetas con espacios" '[ "$(norm "\\\\nas\\datos\\sub dir\\x")" = "smb://nas/datos/sub%20dir/x" ]'
es "lo ya codificado no se codifica dos veces" '[ "$(norm "smb://nas/Mis%20fotos")" = "smb://nas/Mis%20fotos" ]'
es "http:// no es una carpeta compartida" '[ "$(norm http://192.168.1.1)" = NO ]'
es "espacios en el nombre del equipo: no" '[ "$(norm "pc sala")" = NO ]'
es "vacío: no" '[ "$(norm "")" = NO ]'
es ".. en la ruta: no" '[ "$(norm "smb://nas/a/../b")" = NO ]'
es ".. codificado (%2e%2e) tampoco" '[ "$(norm "smb://nas/a/%2e%2e/b")" = NO ] && [ "$(norm "smb://nas/a%2F..%2Fb")" = NO ]'
es "nombres .local: no (Alpine no los resuelve; por IP)" '[ "$(norm "\\\\pc-sala.local\\Fotos")" = NO ] && [ "$(norm smb://NAS.LOCAL./x)" = NO ]'
es "usuario@ y puertos: no" '[ "$(norm smb://ana@nas/x)" = NO ] && [ "$(norm smb://nas:4450/x)" = NO ]'
es "IP imposible (192.168.1.999): no" '[ "$(norm 192.168.1.999)" = NO ] && [ "$(norm "\\\\10.0.0.256\\x")" = NO ]'
es "nombres con números siguen sirviendo" '[ "$(norm nas2)" = "smb://nas2/" ] && [ "$(norm 2nas.casa)" = "smb://2nas.casa/" ]'
es "saltos de línea: no" '[ "$(norm "$(printf "nas/x\nmalo")")" = NO ]'

# 2. Respuestas de la red (sin red: paquetes de ejemplo).
rc=0
python3 - "$PROG" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import runpy, socket, struct, sys
g = runpy.run_path(sys.argv[1])
casos = []

def nombre(n):
    return b"".join(bytes([len(p)]) + p for p in (x.encode() for x in n.split("."))) + b"\0"
def rr(n, tipo, datos):
    return nombre(n) + struct.pack("!HHIH", tipo, 0x8001, 120, len(datos)) + datos
inst = "MacBook de Ana._smb._tcp.local"
pkt = struct.pack("!6H", 0, 0x8400, 0, 3, 0, 1)
pkt += rr("_smb._tcp.local", 12, nombre(inst))
pkt += rr(inst, 33, struct.pack("!HHH", 0, 0, 445) + nombre("macbook.local"))
pkt += rr("Disco._smb._tcp.local", 33, struct.pack("!HHH", 0, 0, 445) + nombre("nas.local"))
pkt += rr("macbook.local", 1, socket.inet_aton("192.168.1.31"))
eq = g["equipos_de_mdns"](g["leer_respuesta_mdns"](pkt))
casos.append(("mDNS: el Mac, con su nombre, IP y puerto",
              eq == [{"origen": "mdns", "nombre": "MacBook de Ana", "ip": "192.168.1.31", "puerto": 445}]))
try:
    g["leer_respuesta_mdns"](pkt[:20])
    roto = False
except (ValueError, struct.error, IndexError):
    roto = True
casos.append(("mDNS: un paquete cortado no rompe nada (se descarta)", roto))
def descartado(p):
    try:
        g["leer_respuesta_mdns"](p)
        return False
    except (ValueError, struct.error, IndexError):
        return True
cab = struct.pack("!6H", 0, 0x8400, 0, 1, 0, 0)
casos.append(("mDNS: registro más largo que el paquete, se descarta",
              descartado(cab + nombre("x.local") + struct.pack("!HHIH", 1, 1, 120, 50) + b"\1\2\3\4")))
casos.append(("mDNS: etiqueta más larga que el paquete, se descarta", descartado(cab + b"\x30abc")))
casos.append(("mDNS: etiquetas reservadas (0x40, 0x80), se descartan",
              descartado(cab + b"\x41a\0" + struct.pack("!HHIH", 1, 1, 120, 4) + b"\1\2\3\4")))
casos.append(("mDNS: SRV demasiado corto, se ignora",
              g["leer_respuesta_mdns"](cab + rr("x._smb._tcp.local", 33, b"\0\0\1")) == []))

mid = "urn:uuid:11111111-2222-3333-4444-555555555555"
EPR = "urn:uuid:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
def pm(tipos="wsdp:Device pub:Computer", x="http://192.168.1.20:5357/abc", rel=mid,
       accion="http://schemas.xmlsoap.org/ws/2005/04/discovery/ProbeMatches", epr=EPR):
    return ('<?xml version="1.0"?><soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope" '
            'xmlns:wsa="http://schemas.xmlsoap.org/ws/2004/08/addressing" '
            'xmlns:wsd="http://schemas.xmlsoap.org/ws/2005/04/discovery" '
            'xmlns:wsdp="http://schemas.xmlsoap.org/ws/2006/02/devprof" '
            'xmlns:pub="http://schemas.microsoft.com/windows/pub/2005/07"><soap:Header>'
            '<wsa:Action>%s</wsa:Action><wsa:RelatesTo>%s</wsa:RelatesTo></soap:Header><soap:Body>'
            '<wsd:ProbeMatches><wsd:ProbeMatch><wsa:EndpointReference><wsa:Address>%s</wsa:Address>'
            '</wsa:EndpointReference><wsd:Types>%s</wsd:Types><wsd:XAddrs>%s</wsd:XAddrs>'
            '</wsd:ProbeMatch></wsd:ProbeMatches></soap:Body></soap:Envelope>' % (accion, rel, epr, tipos, x)).encode()
lpm = lambda *a: g["leer_probe_match"](*a)[0]
casos.append(("WS-Discovery: un Windows que responde, con su identificador",
              g["leer_probe_match"](pm(), mid, "192.168.1.20") == ("http://192.168.1.20:5357/abc", EPR)))
casos.append(("WS-Discovery: dirección con & (escapada en el XML)",
              lpm(pm(x="http://192.168.1.20:5357/a?b=1&amp;c=2"), mid, "192.168.1.20") == "http://192.168.1.20:5357/a?b=1&c=2"))
sobre = g["_sobre"]("http://192.168.1.20/a?b=1&c=<x>", g["WSD_GET"], "urn:uuid:1", responder=True)
casos.append(("WS-Discovery: lo que viene de la red se escapa en el mensaje",
              g["_xml"](sobre) is not None and b"&amp;c=&lt;x&gt;" in sobre))
casos.append(("WS-Discovery: el pedido del nombre lleva ReplyTo anónimo",
              b"<wsa:ReplyTo><wsa:Address>http://schemas.xmlsoap.org/ws/2004/08/addressing/role/anonymous"
              b"</wsa:Address></wsa:ReplyTo>" in sobre))
casos.append(("WS-Discovery: respuesta a otra búsqueda, no", lpm(pm(rel="urn:uuid:otra"), mid, "192.168.1.20") == ""))
casos.append(("WS-Discovery: una impresora (no es computadora), no",
              lpm(pm(tipos="wsdp:Device wprt:PrintDeviceType"), mid, "192.168.1.20") == ""))
casos.append(("WS-Discovery: la dirección tiene que ser la del que respondió",
              lpm(pm(x="http://10.0.0.1:5357/abc"), mid, "192.168.1.20") == ""))
casos.append(("WS-Discovery: solo http (ni file:// ni https raros)",
              lpm(pm(x="file:///etc/passwd"), mid, "192.168.1.20") == ""))
casos.append(("WS-Discovery: XML roto, no", lpm(b"<soap:Envelope", mid, "192.168.1.20") == ""))
casos.append(("WS-Discovery: demasiado largo, no", lpm(pm() + b" " * 40000, mid, "192.168.1.20") == ""))
entidad = (b'<?xml version="1.0"?><!DOCTYPE x [<!ENTITY e SYSTEM "file:///etc/passwd">]>'
           b'<x xmlns:pub="http://schemas.microsoft.com/windows/pub/2005/07"><pub:Computer>&e;</pub:Computer></x>')
try:
    sin_entidad = "root" not in g["leer_nombre_wsd"](entidad)
except Exception:
    sin_entidad = False
casos.append(("WS-Discovery: no lee entidades externas", sin_entidad))
meta = (b'<soap:Envelope xmlns:soap="http://www.w3.org/2003/05/soap-envelope" '
        b'xmlns:pub="http://schemas.microsoft.com/windows/pub/2005/07"><soap:Body><x><pub:Computer>'
        b'PC-SALA/Workgroup:WORKGROUP</pub:Computer></x></soap:Body></soap:Envelope>')
casos.append(("WS-Discovery: el nombre del equipo Windows", g["leer_nombre_wsd"](meta) == "PC-SALA"))
probe = g["mensaje_probe"](mid).decode()
casos.append(("WS-Discovery: la búsqueda pide computadoras", "pub:Computer" in probe and mid in probe))

import http.server, threading
pedidos = []
cuerpos = []
class Manejador(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        pedidos.append(self.path)
        cuerpos.append(self.rfile.read(int(self.headers.get("Content-Length") or 0)))
        if self.path == "/redirige":
            self.send_response(302)
            self.send_header("Location", "http://127.0.0.1:%d/otro" % self.server.server_port)
            self.send_header("Content-Length", "0")
            self.end_headers()
        else:
            self.send_response(200)
            self.send_header("Content-Length", str(len(meta)))
            self.end_headers()
            self.wfile.write(meta)
    def log_message(self, *_a):
        pass
srv = http.server.HTTPServer(("127.0.0.1", 0), Manejador)
threading.Thread(target=srv.serve_forever, daemon=True).start()
base = "http://127.0.0.1:%d" % srv.server_port
casos.append(("WS-Discovery: pide el nombre a la dirección revisada", g["pedir_nombre_wsd"](base + "/meta") == "PC-SALA"))
casos.append(("WS-Discovery: con identificador, wsa:To es el identificador (como espera Windows)",
              g["pedir_nombre_wsd"](base + "/meta", EPR) == "PC-SALA" and
              ("<wsa:To>%s</wsa:To>" % EPR).encode() in cuerpos[-1]))
casos.append(("WS-Discovery: no sigue redirecciones a otra dirección",
              g["pedir_nombre_wsd"](base + "/redirige") == "" and "/otro" not in pedidos))
srv.shutdown()

j = g["juntar"]([[{"origen": "wsd", "nombre": "192.168.1.20", "ip": "192.168.1.20", "puerto": 445},
                  {"origen": "wsd", "nombre": "YO", "ip": "192.168.1.5", "puerto": 445}],
                 [{"origen": "mdns", "nombre": "PC-SALA", "ip": "192.168.1.20", "puerto": 445},
                  {"origen": "mdns", "nombre": "Mac", "ip": "192.168.1.31", "puerto": 445},
                  {"origen": "mdns", "nombre": "raro", "ip": "fe80::1", "puerto": 445}]],
                {"192.168.1.5"})
casos.append(("una entrada por equipo, con su nombre, sin el propio", [e["nombre"] for e in j] == ["Mac", "PC-SALA"]))
casos.append(("las direcciones propias incluyen 127.0.0.1", "127.0.0.1" in g["direcciones_propias"]()))

for nombre_caso, bien in casos:
    print(("ok    " if bien else "FALLO ") + nombre_caso)
sys.exit(0 if all(b for _n, b in casos) else 1)
EOF
grep "^FALLO" "$TMP/sal.txt" >&2 || true
es "respuestas de mDNS y WS-Discovery" '[ "$rc" = 0 ]'

printf 'wsd\tPC-SALA\t192.168.1.20\t445\nmdns\tMac\t192.168.1.31\t445\nmdns\tmalo\tno-es-ip\t445\nmdns\tNAS\033[2J\007falso\t192.168.1.40\t445\n' > "$TMP/equipos.tsv"
LAZARO_RED_EQUIPOS="$TMP/equipos.tsv" python3 "$PROG" --equipos > "$TMP/sal.txt" 2>&1
es "--equipos: TSV ordenado, sin lo que no es una IP" '[ "$(cut -f2,3 "$TMP/sal.txt" | tr "\t\n" " ;")" = "Mac 192.168.1.31;NAS [2J falso 192.168.1.40;PC-SALA 192.168.1.20;" ]'
es "--equipos: el nombre de otro equipo no trae códigos de la terminal" '! LC_ALL=C grep -q "$(printf "[\033\007]")" "$TMP/sal.txt"'
LAZARO_RED_SIN_RED=1 python3 "$PROG" --equipos > "$TMP/sal.txt" 2>&1
es "--equipos sin red: nada (sin error)" '[ ! -s "$TMP/sal.txt" ]'

# 3. Abrir en el explorador de cada escritorio.
B="$TMP/bin"
mkdir -p "$B"
for p in thunar caja pcmanfm dolphin xdg-open; do
	printf '#!/bin/sh\necho "%s $*" >> "%s/abrir.log"\n' "$p" "$TMP" > "$B/$p"
	chmod +x "$B/$p"
done
ln -s "$(command -v python3)" "$B/python3"
mkdir -p "$TMP/con-smb/lib/apk/db"
printf 'P:gvfs-smb\nV:1\n\nP:kio-extras\nV:1\n\n' > "$TMP/con-smb/lib/apk/db/installed"
abrir() { # ESCRITORIO DIRECCIÓN
	rm -f "$TMP/abrir.log"
	LAZARO_DESTINO="${DESTINO_ABRIR:-$TMP/con-smb}" PATH="$B" XDG_CURRENT_DESKTOP="$1" \
		python3 "$PROG" --abrir "$2" > "$TMP/sal.txt" 2>&1 || true
	sleep 0.3
}
abrir XFCE '\\192.168.1.20\Fotos'
es "XFCE: Thunar abre smb://" 'grep -qx "thunar smb://192.168.1.20/Fotos" "$TMP/abrir.log"'
abrir MATE 192.168.1.20
es "MATE: Caja" 'grep -qx "caja smb://192.168.1.20/" "$TMP/abrir.log"'
abrir KDE 192.168.1.20
es "Plasma: Dolphin" 'grep -qx "dolphin smb://192.168.1.20/" "$TMP/abrir.log"'
abrir ICEWM 192.168.1.20
es "IceWM: PCManFM" 'grep -qx "pcmanfm smb://192.168.1.20/" "$TMP/abrir.log"'
rm -f "$B/thunar" "$B/caja" "$B/pcmanfm" "$B/dolphin"
abrir XFCE 192.168.1.20
es "sin explorador conocido: xdg-open" 'grep -qx "xdg-open smb://192.168.1.20/" "$TMP/abrir.log"'
abrir XFCE "http://malo"
es "una dirección que no sirve no abre nada" '[ ! -e "$TMP/abrir.log" ]'
mkdir -p "$TMP/sin-smb"
DESTINO_ABRIR="$TMP/sin-smb" abrir XFCE 192.168.1.20
es "--abrir sin gvfs-smb: no abre y dice qué falta" '[ ! -e "$TMP/abrir.log" ] && grep -q "Falta gvfs-smb" "$TMP/sal.txt"'

# 4. Barra lateral (marcadores de GTK).
export HOME="$TMP/casa"
mkdir -p "$HOME"
rc=0
python3 - "$PROG" > "$TMP/sal.txt" 2>&1 <<'EOF' || rc=$?
import os, runpy, sys
g = runpy.run_path(sys.argv[1])
casos = []
ruta = os.path.join(os.environ["HOME"], ".config", "gtk-3.0", "bookmarks")
casos.append(("crea la carpeta y guarda", g["agregar_marcador"]("smb://192.168.1.20/Mis%20fotos", "Mis fotos en PC-SALA") == "agregado"
              and open(ruta).read() == "smb://192.168.1.20/Mis%20fotos Mis fotos en PC-SALA\n"))
casos.append(("no repite", g["agregar_marcador"]("smb://192.168.1.20/Mis%20fotos/", "otra vez") == "ya"))
open(ruta, "a").write("file:///home/ana/Documentos Documentos\n")
g["agregar_marcador"]("smb://192.168.1.31/", "Mac\nmalo")
contenido = open(ruta).read().splitlines()
casos.append(("conserva los demás y no deja saltos de línea en el nombre",
              contenido == ["smb://192.168.1.20/Mis%20fotos Mis fotos en PC-SALA",
                            "file:///home/ana/Documentos Documentos", "smb://192.168.1.31/ Mac malo"]))
try:
    g["agregar_marcador"]("smb://nas/x y", "")
    casos.append(("una dirección sin normalizar, no", False))
except ValueError:
    casos.append(("una dirección sin normalizar, no", True))
casos.append(("el nombre que se ve: carpeta en equipo",
              g["nombre_de_direccion"]("smb://192.168.1.20/M%C3%BAsica/", "PC-SALA") == "Música en PC-SALA"
              and g["nombre_de_direccion"]("smb://192.168.1.20/") == "192.168.1.20"))
os.environ["XDG_CURRENT_DESKTOP"] = "KDE"
casos.append(("en Plasma no se ofrece (Dolphin usa otro archivo)", not g["puede_marcar"]()))
for nombre_caso, bien in casos:
    print(("ok    " if bien else "FALLO ") + nombre_caso)
sys.exit(0 if all(b for _n, b in casos) else 1)
EOF
grep "^FALLO" "$TMP/sal.txt" >&2 || true
es "barra lateral" '[ "$rc" = 0 ]'

# 5. Instalar el soporte smb:// (parte de administrador).
A="$TMP/apk-bin"
mkdir -p "$A"
cat > "$A/apk" <<'EOF'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
echo "$*" >> "$T/apk.log"
case "$1" in
	info) [ -e "$T/ya-instalado" ] && exit 0; exit 1 ;;
	audit) [ ! -e "$T/smbconf-cambiado" ] || echo "U etc/samba/smb.conf" ;;
	add) [ ! -e "$T/apk-falla" ] || { echo "ERROR: unable to select packages"; exit 1; } ;;
esac
exit 0
EOF
chmod +x "$A/apk"
export T="$TMP"
LLAVES="$TMP/llaves"
mkdir -p "$LLAVES"
: > "$LLAVES/lazaro.rsa.pub"
echo 3.25.1 > "$TMP/alpine-release"
export LAZARO_ALPINE_RELEASE="$TMP/alpine-release"
usb() { # CARPETA LLAVE PAQUETES...
	carpeta=$1 llave=$2
	shift 2
	mkdir -p "$carpeta/apks/x86_64"
	echo "${RAMA_USB:-3.25.0}" > "$carpeta/.alpine-release"
	python3 - "$carpeta/apks/x86_64/APKINDEX.tar.gz" "$llave" "$@" <<'EOP'
import io, sys, tarfile
indice = "".join("P:%s\nV:1-r0\n\n" % p for p in sys.argv[3:]).encode()
with tarfile.open(sys.argv[1], "w:gz") as t:
    for nombre, datos in ((".SIGN.RSA." + sys.argv[2], b"x"), ("APKINDEX", indice)):
        i = tarfile.TarInfo(nombre)
        i.size = len(datos)
        t.addfile(i, io.BytesIO(datos))
EOP
}
raiz() {
	rm -f "$TMP/apk.log"
	rc=0
	LAZARO_RED_PATH="$A" LAZARO_RED_LOG="$TMP/red.log" LAZARO_RED_CANDADO="$TMP/red.lock" \
		LAZARO_RED_CANDADO_APK="$TMP/apk.lock" LAZARO_MEDIA="$TMP/media" LAZARO_APK_KEYS="$LLAVES" \
		LAZARO_APK_ARCH=x86_64 python3 "$PROG" --raiz "$@" > "$TMP/sal.txt" 2>&1 || rc=$?
}
raiz borrar
es "orden desconocida: código 2" '[ "$rc" = 2 ]'
raiz cliente samba
es "solo gvfs-smb o kio-extras" '[ "$rc" = 2 ] && [ ! -e "$TMP/apk.log" ]'
if [ "$(id -u)" != 0 ]; then
	rc=0; python3 "$PROG" --raiz cliente gvfs-smb > "$TMP/sal.txt" 2>&1 || rc=$?
	es "--raiz sin ser administrador: código 1" '[ "$rc" = 1 ] && grep -q "Hace falta ser administrador" "$TMP/sal.txt"'
fi
raiz cliente gvfs-smb
es "con internet: apk update y add gvfs-smb" '[ "$rc" = 0 ] && grep -q "^update" "$TMP/apk.log" && grep -qx "add --no-progress gvfs-smb" "$TMP/apk.log"'
es "avisa el avance a la ventana" 'grep -q "^#% 100 " "$TMP/sal.txt"'
es "queda anotado en el registro" 'grep -q "instalado gvfs-smb" "$TMP/red.log"'
: > "$TMP/ya-instalado"
raiz cliente gvfs-smb
rm -f "$TMP/ya-instalado"
es "ya instalado: no llama a apk add" '[ "$rc" = 0 ] && ! grep -q "^add" "$TMP/apk.log"'
usb "$TMP/media/LAZARO" lazaro.rsa.pub gvfs-smb samba-client-libs
raiz cliente gvfs-smb
es "con el USB de la Completa: solo desde el USB" \
	'[ "$rc" = 0 ] && grep -q -- "--no-network --repositories-file /dev/null --repository $TMP/media/LAZARO/apks gvfs-smb" "$TMP/apk.log" && ! grep -q "^update" "$TMP/apk.log"'
rm -rf "$TMP/media/LAZARO"
usb "$TMP/media/julian/LAZARO" lazaro.rsa.pub gvfs-smb
raiz cliente gvfs-smb
es "USB montado por el escritorio (/media/USUARIO/USB): también" \
	'[ "$rc" = 0 ] && grep -q -- "--repository $TMP/media/julian/LAZARO/apks gvfs-smb" "$TMP/apk.log"'
rm -rf "$TMP/media/julian"
RAMA_USB=3.24.2 usb "$TMP/media/VIEJA" lazaro.rsa.pub gvfs-smb
raiz cliente gvfs-smb
es "un USB de otra versión de Alpine no se usa" '[ "$rc" = 0 ] && ! grep -q -- "--repository" "$TMP/apk.log" && grep -q "no es de Alpine 3.25" "$TMP/red.log"'
rm -rf "$TMP/media/VIEJA"
usb "$TMP/media/OTRO" otra.rsa.pub gvfs-smb
raiz cliente gvfs-smb
es "un USB sin la firma de Lázaro no se usa" '[ "$rc" = 0 ] && ! grep -q -- "--repository" "$TMP/apk.log"'
rm -rf "$TMP/media/OTRO"
usb "$TMP/media/LIGERA" lazaro.rsa.pub firefox
raiz cliente gvfs-smb
es "un USB que no lo trae (Ligera) no se usa" '[ "$rc" = 0 ] && ! grep -q -- "--repository" "$TMP/apk.log"'
rm -rf "$TMP/media/LIGERA"
: > "$TMP/apk-falla"
raiz cliente gvfs-smb
rm -f "$TMP/apk-falla"
es "sin internet ni USB: falla y lo dice" '[ "$rc" = 1 ] && grep -q "Conecta el equipo a internet o el USB de la Completa" "$TMP/sal.txt"'

# Dos a la vez no se pisan. El otro suelta el candado cuando esta termina
# (por las tuberías, sin esperas fijas).
mkfifo "$TMP/tomado" "$TMP/suelta"
python3 - "$TMP/red.lock" "$TMP/tomado" "$TMP/suelta" <<'EOF' &
import fcntl, sys
f = open(sys.argv[1], "w")
fcntl.flock(f, fcntl.LOCK_EX)
open(sys.argv[2], "w").write("tomado\n")
open(sys.argv[3]).read()
EOF
# Con tiempo límite: si el que toma el candado falla, la prueba no se
# queda esperando para siempre.
timeout 60 sh -c 'read -r _ < "$1"' sh "$TMP/tomado" || { echo "FALLO: el candado de prueba no se tomó" >&2; exit 1; }
raiz cliente gvfs-smb
echo > "$TMP/suelta"
wait
es "con otra ventana trabajando: código 75" '[ "$rc" = 75 ] && [ ! -e "$TMP/apk.log" ]'

# 6. Compartir mis carpetas (Samba): programas de mentira que anotan lo
# que se les pide.
for p in smbpasswd pdbedit rc-update rc-service smbcontrol testparm; do
	cat > "$A/$p" <<'FAKE'
#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
p=${0##*/}
echo "$p $*" >> "$T/servicios.log"
case "$p" in
	smbpasswd)
		[ "$1" != -a ] || { cat > "$T/smbpasswd.in"; [ ! -e "$T/smbpasswd-falla" ] || { echo "Failed to add entry for user"; exit 1; }; } ;;
	pdbedit) [ -e "$T/con-clave" ] || exit 1 ;;
	testparm)
		[ ! -e "$T/testparm-falla" ] || { echo "Unknown parameter encountered: x"; exit 1; }
		grep -q '^\[global\]$' "$2" || exit 1
		;;
	rc-update)
		case "$1" in
			add) ln -sf "/etc/init.d/$2" "$T/srv/etc/runlevels/default/$2" ;;
			del) rm -f "$T/srv/etc/runlevels/default/$2" ;;
		esac ;;
	rc-service) [ ! -e "$T/rc-falla-$1" ] || exit 1 ;;
esac
exit 0
FAKE
	chmod +x "$A/$p"
done
SRV="$TMP/srv"
CASA="$TMP/srvcasa"
mkdir -p "$SRV/etc/runlevels/default" "$SRV/etc/samba" "$SRV/etc/conf.d" "$CASA/Fotos" "$CASA/Música de mamá" \
	"$CASA/a/b" "$TMP/afuera"
echo "lazaro-pentium-dual-core" > "$SRV/etc/hostname"
printf '# conf.d de Alpine\ndaemon_list="smbd nmbd"\n' > "$SRV/etc/conf.d/samba"
printf '#WSDD_OPTS="-i eth0"\n' > "$SRV/etc/conf.d/wsdd"
ln -s "$TMP/afuera" "$CASA/enlace"
ln -s "$CASA/Fotos" "$CASA/a/fotos-enlace"
printf '[global]\nworkgroup = WORKGROUP\n[homes]\nbrowseable = no\n[printers]\npath = /var/tmp\n' > "$SRV/etc/samba/smb.conf"
CONF="$SRV/etc/samba/smb.conf"
JSON="$SRV/etc/samba/lazaro-compartidos.json"
YO=$(id -u)
servidor() { # ENTRADA ORDEN...
	entrada=$1
	shift
	rm -f "$TMP/servicios.log" "$TMP/apk.log"
	rc=0
	printf '%s' "$entrada" | LAZARO_DESTINO="$SRV" PKEXEC_UID="$YO" LAZARO_RED_CASA="$CASA" \
		LAZARO_RED_PATH="$A" LAZARO_RED_LOG="$TMP/red.log" LAZARO_RED_CANDADO="$TMP/red.lock" \
		LAZARO_RED_CANDADO_APK="$TMP/apk.lock" LAZARO_MEDIA="$TMP/media" LAZARO_APK_KEYS="$LLAVES" \
		LAZARO_APK_ARCH=x86_64 python3 "$PROG" --raiz "$@" > "$TMP/sal.txt" 2>&1 || rc=$?
}
seccion() { # NOMBRE: la sección [NOMBRE] de smb.conf
	awk -v s="[$1]" '$0 == s {d=1; next} /^\[/ {d=0} d' "$CONF"
}

servidor "corta
" activar
es "contraseña corta: no, antes de instalar nada" '[ "$rc" = 2 ] && ! grep -qs "^add" "$TMP/apk.log"'
servidor "" activar
es "activar sin contraseña de red la primera vez: no" '[ "$rc" = 2 ] && grep -q "Falta la contraseña de red" "$TMP/sal.txt" && [ ! -e "$SRV/etc/runlevels/default/samba" ]'
es "instala samba, wsdd y avahi" 'grep -q "^add --no-progress samba-server samba-server-openrc samba-common-tools wsdd wsdd-openrc avahi avahi-openrc$" "$TMP/apk.log"'
es "el smb.conf de ejemplo de Alpine se guarda y se reemplaza" 'grep -q "^\[homes\]" "$CONF.alpine" && head -n1 "$CONF" | grep -q "Generado por Lázaro"'
servidor "clave-secreta
" activar
es "activar: enciende samba, wsdd y avahi al arrancar" '[ "$rc" = 0 ] && [ -L "$SRV/etc/runlevels/default/samba" ] && [ -L "$SRV/etc/runlevels/default/wsdd" ] && [ -L "$SRV/etc/runlevels/default/avahi-daemon" ] && [ -e "$SRV/etc/lazaro/red-avahi" ]'
es "activar: arranca los servicios" 'grep -q "^rc-service samba restart$" "$TMP/servicios.log" && grep -q "^rc-service wsdd restart$" "$TMP/servicios.log" && grep -q "^rc-service avahi-daemon start$" "$TMP/servicios.log"'
es "la contraseña va por la entrada (nunca en argumentos ni en el registro)" \
	'[ "$(cat "$TMP/smbpasswd.in")" = "$(printf "clave-secreta\nclave-secreta")" ] && ! grep -q clave-secreta "$TMP/servicios.log" "$TMP/red.log" "$TMP/sal.txt"'
es "queda anotado quién tiene contraseña de red" 'grep -q "\"con_clave\"" "$JSON" && python3 -c "import json,sys; sys.exit(0 if json.load(open(sys.argv[1]))[\"con_clave\"] else 1)" "$JSON"'
es "smb.conf: sin [homes] ni [printers], sin SMB1 ni NetBIOS, solo redes privadas" \
	'! grep -q "^\[homes\]\|^\[printers\]" "$CONF" && grep -qx "server min protocol = SMB2_10" "$CONF" && grep -qx "disable netbios = yes" "$CONF" && grep -q "^hosts allow = 127\. ::1 10\. 172\.16\.0\.0/12 192\.168\." "$CONF" && grep -qx "wide links = no" "$CONF" && grep -qx "usershare max shares = 0" "$CONF"'
es "smb.conf: sin invitados, map to guest Never y restrict anonymous 2" 'grep -qx "map to guest = Never" "$CONF" && grep -qx "restrict anonymous = 2" "$CONF"'
es "nombre del equipo para Windows: 15 letras" 'grep -qx "netbios name = LAZARO-PENTIUM" "$CONF"'
es "solo smbd (sin nmbd)" 'grep -q "^daemon_list=\"smbd\"" "$SRV/etc/conf.d/samba" && [ "$(grep -c "^daemon_list=" "$SRV/etc/conf.d/samba")" = 1 ]'
es "wsdd con el mismo nombre, sin pisar sus otras opciones" 'grep -qx "WSDD_OPTS=\"\${WSDD_OPTS:-} -n LAZARO-PENTIUM\"" "$SRV/etc/conf.d/wsdd" && grep -q "^#WSDD_OPTS=\"-i eth0\"" "$SRV/etc/conf.d/wsdd"'
es "avahi anuncia _smb._tcp" 'grep -q "<type>_smb._tcp</type>" "$SRV/etc/avahi/services/lazaro-smb.service"'
: > "$TMP/con-clave"
servidor "" activar
es "activar otra vez sin contraseña (ya tiene): sirve, sin repetir bloques" '[ "$rc" = 0 ] && ! grep -q "^smbpasswd -a" "$TMP/servicios.log" && [ "$(grep -c "lazaro-red: inicio" "$SRV/etc/conf.d/wsdd")" = 1 ]'

servidor "" agregar "$CASA/Fotos" Fotos lectura
es "agregar una carpeta de solo lectura" '[ "$rc" = 0 ] && seccion Fotos | grep -qx "read only = yes" && seccion Fotos | grep -qx "valid users = $(id -un)" && seccion Fotos | grep -qx "force user = $(id -un)" && seccion Fotos | grep -qx "path = $CASA/Fotos"'
es "testparm antes de recargar" 'grep -n "" "$TMP/servicios.log" | grep -q "testparm" && [ "$(grep -n "" "$TMP/servicios.log" | grep testparm | cut -d: -f1)" -lt "$(grep -n "" "$TMP/servicios.log" | grep reload-config | cut -d: -f1)" ]'
servidor "" agregar "$CASA/Música de mamá" "Música de mamá" escritura
es "nombres con tildes y espacios; lectura y escritura" '[ "$rc" = 0 ] && seccion "Música de mamá" | grep -qx "read only = no"'
servidor "" agregar "$CASA/a/b" Datos escritura invitado
es "sin contraseña con escritura: no" '[ "$rc" = 2 ] && ! grep -q "^\[Datos\]" "$CONF"'
servidor "" agregar "$CASA/a/b" Datos lectura invitado
es "sin contraseña: solo lectura, guest ok, sin valid users" '[ "$rc" = 0 ] && seccion Datos | grep -qx "guest ok = yes" && seccion Datos | grep -qx "read only = yes" && ! seccion Datos | grep -q "valid users" && seccion Datos | grep -qx "force user = $(id -un)"'
es "con una carpeta sin contraseña: Bad User y restrict anonymous 1" 'grep -qx "map to guest = Bad User" "$CONF" && grep -qx "restrict anonymous = 1" "$CONF"'
cp "$CONF" "$TMP/conf-antes"
for malo in / /etc "$CASA" "$CASA/enlace" "$CASA/a/fotos-enlace" "$CASA/no-existe" "$CASA/../afuera" "$TMP/afuera"; do
	servidor "" agregar "$malo" Malo lectura
	es "no se comparte: $malo" '[ "$rc" = 2 ] && ! grep -q "^\[Malo\]" "$CONF"'
done
mkdir -p "$CASA/100%" "$CASA/Fotos "
servidor "" agregar "$CASA/Fotos " Espacio lectura
es "carpeta que termina en espacio: no (Samba lo recortaría y abriría otra)" '[ "$rc" = 2 ] && grep -q "termina en espacio" "$TMP/sal.txt"'
servidor "" agregar "$CASA/Fotos /" Espacio lectura
es "tampoco con una barra después del espacio" '[ "$rc" = 2 ] && grep -q "termina en espacio" "$TMP/sal.txt"'
servidor "" agregar "" Vacia lectura
es "sin carpeta: pide elegir una" '[ "$rc" = 2 ] && grep -q "Elige una carpeta" "$TMP/sal.txt"'
servidor "" agregar "$CASA/100%" Cien lectura
es "una ruta con % no (Samba la expandiría)" '[ "$rc" = 2 ]'
for malo in global HOMES 'IPC$' '[malo]' 'a/b' 'fotos' -fotos --help 'fotos.' "$(printf 'x\ny')" ' Fotos' 'un-nombre-de-mas-de-treinta-y-dos-letras'; do
	servidor "" agregar "$CASA/a" "$malo" lectura
	es "nombre que no sirve: $(printf '%s' "$malo" | tr '\n' ' ')" '[ "$rc" = 2 ] && cmp -s "$CONF" "$TMP/conf-antes"'
done
servidor "" agregar "$CASA/Fotos" Otra lectura
es "la misma carpeta dos veces: no" '[ "$rc" = 2 ] && grep -q "ya está compartida como «Fotos»" "$TMP/sal.txt"'
: > "$TMP/testparm-falla"
servidor "" agregar "$CASA/a" Nueva lectura
rm -f "$TMP/testparm-falla"
es "si testparm falla no se cambia nada" '[ "$rc" = 1 ] && cmp -s "$CONF" "$TMP/conf-antes" && [ ! -e "$CONF.nuevo" ] && ! grep -q "\"Nueva\"" "$JSON" && ! grep -q reload "$TMP/servicios.log"'

servidor "" quitar fotos
es "quitar: sale de smb.conf, recarga y cierra la carpeta" '[ "$rc" = 0 ] && ! grep -q "^\[Fotos\]" "$CONF" && grep -q "^smbcontrol smbd reload-config$" "$TMP/servicios.log" && grep -q "^smbcontrol smbd close-share Fotos$" "$TMP/servicios.log"'
python3 - "$JSON" <<'EOP'
import json, sys
d = json.load(open(sys.argv[1]))
d["recursos"].append({"nombre": "DeOtra", "ruta": "/home/otra/x", "usuario": "otra", "uid": 4242, "permiso": "lectura", "invitado": False})
json.dump(d, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
EOP
python3 - "$JSON" <<'EOP'
import json, os, pwd, sys
d = json.load(open(sys.argv[1]))
# Otra cuenta que sí existe (daemon, del sistema).
o = pwd.getpwnam("daemon")
d["recursos"].append({"nombre": "DeOtraViva", "ruta": o.pw_dir + "/x", "usuario": o.pw_name, "uid": o.pw_uid, "permiso": "lectura", "invitado": False})
json.dump(d, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
EOP
servidor "" quitar DeOtraViva
es "no se puede quitar la carpeta de otra persona" '[ "$rc" = 2 ] && grep -q "compartió otra persona" "$TMP/sal.txt" && grep -q "DeOtraViva" "$JSON"'
servidor "" quitar DeOtra
es "la de una cuenta eliminada no se ofrece para quitar (ya no cuenta)" '[ "$rc" = 2 ] && grep -q "No hay ninguna carpeta" "$TMP/sal.txt"'
# «otra» no existe en este equipo: su cuenta se eliminó.
es "Samba no deja entrar a la carpeta de una cuenta eliminada" '! LAZARO_DESTINO="$SRV" python3 "$PROG" --revisar-recurso DeOtra'
python3 - "$JSON" <<'EOP'
import json, os, pwd, sys
d = json.load(open(sys.argv[1]))
yo = pwd.getpwuid(os.getuid()).pw_name
# La misma persona por nombre, pero con otro uid: una cuenta nueva con el
# nombre de una eliminada.
d["recursos"].append({"nombre": "Heredada", "ruta": "/home/x/y", "usuario": yo, "uid": os.getuid() + 7777, "permiso": "lectura", "invitado": False})
d["con_clave"].append("cuenta-que-no-existe")
# Una de otra persona que tenía este mismo uid (cuenta eliminada).
d["recursos"].append({"nombre": "UidReusado", "ruta": "/home/vieja/z", "usuario": "cuenta-vieja", "uid": os.getuid(), "permiso": "lectura", "invitado": False})
json.dump(d, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
EOP
es "ni a la de otra cuenta que tenía el mismo nombre" '! LAZARO_DESTINO="$SRV" python3 "$PROG" --revisar-recurso Heredada'
es "la ventana no muestra como mías las de otra cuenta con mi uid o mi nombre" \
	'[ "$(LAZARO_DESTINO="$SRV" python3 "$PROG" --estado | sed -n "s/^COMPARTIDOS=//p")" = "$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(sum(1 for r in d[\"recursos\"] if r[\"nombre\"] in (\"Música de mamá\", \"Datos\")))" "$JSON")" ]'
mkdir -p "$CASA/libre"
servidor "" agregar "$CASA/libre" DeOtra lectura
es "el nombre de una carpeta de cuenta eliminada queda libre" '[ "$rc" = 0 ] && seccion DeOtra | grep -qx "path = $CASA/libre"'
servidor "" quitar DeOtra
servidor "" quitar NoExiste
es "quitar una que no existe: código 2" '[ "$rc" = 2 ]'
servidor "" agregar "$CASA/a" Limpieza lectura
es "al cambiar la lista se descarta lo de cuentas eliminadas" '[ "$rc" = 0 ] && ! grep -q "\"DeOtra\"\|Heredada\|UidReusado\|cuenta-que-no-existe" "$JSON" && ! seccion DeOtra | grep -q . && grep -q "sin dueño (cuenta eliminada)" "$TMP/red.log"'
servidor "" quitar Limpieza

servidor "otra-clave
" clave
es "cambiar la contraseña de red (por la entrada)" '[ "$rc" = 0 ] && [ "$(head -n1 "$TMP/smbpasswd.in")" = otra-clave ] && grep -q "^smbpasswd -a -s $(id -un)$" "$TMP/servicios.log" && ! grep -q otra-clave "$TMP/red.log"'
servidor "corta12
" clave
es "contraseña de red de menos de 8: no" '[ "$rc" = 2 ]'
servidor "$(python3 -c 'print("x" * 128)')
" clave
es "más de 127: lo dice tal cual" '[ "$rc" = 2 ] && grep -q "hasta 127" "$TMP/sal.txt"'
servidor "$(printf 'clave\tcon-tab')
" clave
es "con tabulación: lo dice tal cual" '[ "$rc" = 2 ] && grep -q "sin saltos de línea ni tabulaciones" "$TMP/sal.txt"'

servidor "" agregar "$CASA/Fotos" Fotos lectura invitado
es "antes de cada conexión Samba revisa la carpeta" 'seccion Fotos | grep -qx "root preexec = $(cd "$DIR" && pwd -P)/live/usr/sbin/lazaro-red --revisar-recurso Fotos" && seccion "Música de mamá" | grep -qx "root preexec = .* --revisar-recurso '"'"'Música de mamá'"'"'" && seccion Fotos | grep -qx "root preexec close = yes"'
revisar() { LAZARO_DESTINO="$SRV" LAZARO_RED_CASA="$CASA" python3 "$PROG" --revisar-recurso "$1"; }
es "la carpeta de verdad: se entra" 'revisar fotos'
mv "$CASA/Fotos" "$CASA/Fotos-movida"
ln -s "$CASA" "$CASA/Fotos"
es "cambiada por un enlace a la carpeta personal: no se entra" '! revisar Fotos'
rm "$CASA/Fotos"
es "borrada: no se entra" '! revisar Fotos'
mv "$CASA/Fotos-movida" "$CASA/Fotos"
es "una que no está en la lista: no se entra" '! revisar Otra'
servidor "" quitar Fotos

servidor "" desactivar
es "apagar: samba y wsdd fuera del arranque, avahi también (lo encendió Lázaro)" '[ "$rc" = 0 ] && [ ! -e "$SRV/etc/runlevels/default/samba" ] && [ ! -e "$SRV/etc/runlevels/default/wsdd" ] && [ ! -e "$SRV/etc/runlevels/default/avahi-daemon" ] && [ ! -e "$SRV/etc/lazaro/red-avahi" ]'
es "apagar: quita el anuncio y el bloque de wsdd, conserva la lista" '[ ! -e "$SRV/etc/avahi/services/lazaro-smb.service" ] && ! grep -q lazaro-red "$SRV/etc/conf.d/wsdd" && grep -q "Música de mamá" "$JSON"'
ln -s /etc/init.d/avahi-daemon "$SRV/etc/runlevels/default/avahi-daemon"
servidor "" activar
servidor "" desactivar
es "avahi ya encendido (Impresoras): apagar no lo toca" '[ -L "$SRV/etc/runlevels/default/avahi-daemon" ] && ! grep -q "rc-service avahi-daemon stop" "$TMP/servicios.log"'
rm -f "$SRV/etc/runlevels/default/avahi-daemon"
servidor "" activar
ln -s /etc/init.d/cupsd "$SRV/etc/runlevels/default/cupsd"
servidor "" desactivar
es "avahi encendido por Lázaro pero Impresoras (CUPS) lo usa: se queda" '[ -L "$SRV/etc/runlevels/default/avahi-daemon" ] && [ ! -e "$SRV/etc/lazaro/red-avahi" ]'
rm -f "$SRV/etc/runlevels/default/avahi-daemon" "$SRV/etc/runlevels/default/cupsd"

printf '[global]\nworkgroup = CASA\n[mio]\npath = /srv\n' > "$CONF"
: > "$TMP/smbconf-cambiado"
servidor "" activar
es "smb.conf cambiado a mano: código 3, no se toca ni se instala nada" '[ "$rc" = 3 ] && grep -q "^\[mio\]" "$CONF" && [ ! -e "$SRV/etc/runlevels/default/samba" ] && ! grep -qs "^add" "$TMP/apk.log"'
rm -f "$TMP/smbconf-cambiado" "$CONF"
servidor "" activar
es "sin smb.conf: se escribe el de Lázaro" '[ "$rc" = 0 ] && head -n1 "$CONF" | grep -q "Generado por Lázaro"'
: > "$TMP/rc-falla-samba"
servidor "" desactivar
es "si Samba no se detiene: sigue en el arranque (la ventana lo muestra encendido)" '[ "$rc" = 1 ] && [ -L "$SRV/etc/runlevels/default/samba" ] && grep -q "Samba no se detuvo" "$TMP/sal.txt"'
rm -f "$TMP/rc-falla-samba"
servidor "" desactivar
: > "$TMP/rc-falla-samba"
servidor "" activar
rm -f "$TMP/rc-falla-samba"
es "si Samba no arranca, lo dice y no queda al arrancar" '[ "$rc" = 1 ] && grep -q "Samba no arrancó" "$TMP/sal.txt" && [ ! -e "$SRV/etc/runlevels/default/samba" ] && [ ! -e "$SRV/etc/runlevels/default/wsdd" ]'
es "ni se anuncia un Samba apagado (avahi, wsdd)" '[ ! -e "$SRV/etc/avahi/services/lazaro-smb.service" ] && ! grep -q lazaro-red "$SRV/etc/conf.d/wsdd"'
: > "$TMP/rc-falla-wsdd"
servidor "" activar
rm -f "$TMP/rc-falla-wsdd"
es "si wsdd no arranca: se comparte igual, con un aviso" '[ "$rc" = 0 ] && grep -q "^AVISO: Windows puede no ver" "$TMP/sal.txt"'
# Contraseña perdida (se borró /var/lib/samba): se olvida para volver a
# pedirla, en vez de quedar en un bucle.
rm -f "$TMP/con-clave"
servidor "" activar
con_clave() { python3 -c "import json,sys; sys.exit(0 if sys.argv[2] in json.load(open(sys.argv[1]))[\"con_clave\"] else 1)" "$JSON" "$(id -un)"; }
es "contraseña de red perdida: se pide de nuevo" '[ "$rc" = 2 ] && ! con_clave'
LAZARO_DESTINO="$SRV" python3 "$PROG" --estado > "$TMP/sal.txt" 2>&1
es "--estado: CLAVE_RED=no" 'grep -qx CLAVE_RED=no "$TMP/sal.txt"'
servidor "clave-de-ana
" agregar "$CASA/a" Ana lectura
es "otra cuenta con Compartir ya encendido: la contraseña llega al añadir la carpeta" \
	'[ "$rc" = 0 ] && [ "$(head -n1 "$TMP/smbpasswd.in")" = clave-de-ana ] && con_clave && seccion Ana | grep -qx "valid users = $(id -un)"'
servidor "" quitar Ana
python3 - "$JSON" <<'EOP'
import json, sys
d = json.load(open(sys.argv[1]))
d["con_clave"] = []
json.dump(d, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
EOP
: > "$TMP/smbpasswd-falla"
servidor "clave-de-ana
" agregar "$CASA/a" Ana lectura
rm -f "$TMP/smbpasswd-falla"
es "si la contraseña no se guarda, la carpeta no se publica" '[ "$rc" = 1 ] && ! seccion Ana | grep -q . && ! grep -q "\"Ana\"" "$JSON" && ! con_clave'
: > "$TMP/con-clave"
servidor "" activar
es "ya tenía contraseña en Samba (puesta a mano): queda anotada" '[ "$rc" = 0 ] && con_clave'
# /home por un enlace: la carpeta se guarda con la ruta real.
ln -s "$CASA" "$TMP/casa-enlace"
CASA_REAL=$CASA
CASA="$TMP/casa-enlace"
mkdir -p "$CASA/c"
servidor "" agregar "$TMP/casa-enlace/c" Enlazada lectura
CASA=$CASA_REAL
es "carpeta personal por un enlace: se comparte con la ruta real" '[ "$rc" = 0 ] && seccion Enlazada | grep -qx "path = $CASA/c"'
es "y Samba la deja entrar" 'LAZARO_DESTINO="$SRV" LAZARO_RED_CASA="$TMP/casa-enlace" python3 "$PROG" --revisar-recurso Enlazada'
servidor "" quitar Enlazada
rc=0; printf '' | LAZARO_DESTINO="$SRV" LAZARO_RED_PATH="$A" LAZARO_RED_LOG="$TMP/red.log" LAZARO_RED_CANDADO="$TMP/red.lock" \
	python3 "$PROG" --raiz agregar "$CASA/a" X lectura > "$TMP/sal.txt" 2>&1 || rc=$?
es "sin PKEXEC_UID no se sabe de quién es: código 2" '[ "$rc" = 2 ]'
servidor "" activar

# Lo que ve la persona (sin ser administrador).
if [ "$YO" = 0 ]; then n_mias=2; else n_mias=2; fi
LAZARO_DESTINO="$SRV" python3 "$PROG" --estado > "$TMP/sal.txt" 2>&1
es "--estado: compartir encendido, sus carpetas, el nombre y la IP" 'grep -qx COMPARTIR=si "$TMP/sal.txt" && grep -qx COMPARTIDOS=$n_mias "$TMP/sal.txt" && grep -qx EQUIPO=LAZARO-PENTIUM "$TMP/sal.txt" && grep -q "^IP=" "$TMP/sal.txt" && grep -qx SMBCONF=lazaro "$TMP/sal.txt"'

# La orden de cada conexión, como la corre Samba (por sh), con un nombre
# con tildes y espacios.
orden=$(seccion "Música de mamá" | sed -n "s/^root preexec = //p")
es "la revisión de Samba anda con tildes y espacios (por sh)" \
	'[ -n "$orden" ] && LAZARO_DESTINO="$SRV" LAZARO_RED_CASA="$CASA" sh -c "$orden"'
# La marca de contraseña va con el uid: otra cuenta con el mismo nombre no
# la hereda.
python3 - "$JSON" <<'EOP'
import json, sys
d = json.load(open(sys.argv[1]))
d["uid_clave"] = {u: n + 7777 for u, n in d.get("uid_clave", {}).items()}
json.dump(d, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False)
EOP
es "marca de contraseña de otra cuenta con mi nombre: no vale" 'LAZARO_DESTINO="$SRV" python3 "$PROG" --estado | grep -qx CLAVE_RED=no'
servidor "" activar
es "y al encender se vuelve a anotar con el uid de verdad" '[ "$rc" = 0 ] && LAZARO_DESTINO="$SRV" python3 "$PROG" --estado | grep -qx CLAVE_RED=si'

# El smb.conf con el testparm de verdad, si está (Alpine en el CI).
if command -v testparm >/dev/null 2>&1; then
	rc=0; testparm -s "$CONF" > "$TMP/testparm.txt" 2>&1 || rc=$?
	# Los avisos van al principio (la prueba muestra solo el final).
	grep -iE "unknown|invalid|error|warn|deprecat" "$TMP/testparm.txt" > "$TMP/sal.txt" || true
	echo "testparm: código $rc" >> "$TMP/sal.txt"
	es "el testparm de verdad acepta el smb.conf, sin parámetros desconocidos" \
		'[ "$rc" = 0 ] && ! grep -qiE "unknown parameter|ignoring unknown|invalid" "$TMP/testparm.txt"'
fi

# 7. Qué hay instalado (sin ser administrador).
mkdir -p "$TMP/sistema/lib/apk/db"
printf 'P:gvfs\nV:1\n\n' > "$TMP/sistema/lib/apk/db/installed"
LAZARO_DESTINO="$TMP/sistema" XDG_CURRENT_DESKTOP=XFCE python3 "$PROG" --estado > "$TMP/sal.txt" 2>&1
es "--estado: sin gvfs-smb" 'grep -qx CLIENTE=no "$TMP/sal.txt" && grep -qx PAQUETE_CLIENTE=gvfs-smb "$TMP/sal.txt"'
printf 'P:gvfs-smb\nV:1\n\n' >> "$TMP/sistema/lib/apk/db/installed"
LAZARO_DESTINO="$TMP/sistema" XDG_CURRENT_DESKTOP=XFCE python3 "$PROG" --estado > "$TMP/sal.txt" 2>&1
es "--estado: con gvfs-smb" 'grep -qx CLIENTE=si "$TMP/sal.txt"'
LAZARO_DESTINO="$TMP/sistema" XDG_CURRENT_DESKTOP=KDE python3 "$PROG" --estado > "$TMP/sal.txt" 2>&1
es "--estado: en Plasma, kio-extras y sin marcadores" 'grep -qx PAQUETE_CLIENTE=kio-extras "$TMP/sal.txt" && grep -qx MARCADORES=no "$TMP/sal.txt"'

printf 'Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\n' > "$TMP/rutas"
printf 'docker0\t00000000\t010011AC\t0002\t0\t0\t0\t00000000\n' >> "$TMP/rutas"
printf 'wlan0\t00000000\t0101A8C0\t0003\t0\t0\t600\t00000000\n' >> "$TMP/rutas"
printf 'eth0\t00000000\t0101A8C0\t0003\t0\t0\t100\t00000000\n' >> "$TMP/rutas"
printf 'eth0\t0001A8C0\t00000000\t0001\t0\t0\t100\t00FFFFFF\n' >> "$TMP/rutas"
es "salida a la red: la ruta activa de menor métrica (cable antes que wifi)" \
	'[ "$(LAZARO_RED_RUTAS="$TMP/rutas" python3 -c "import runpy,sys; print(runpy.run_path(sys.argv[1])[\"interfaz_por_defecto\"]())" "$PROG")" = eth0 ]'

rc=0; python3 "$PROG" --comprobar > "$TMP/sal.txt" 2>&1 || rc=$?
es "--comprobar responde" 'grep -q "^red: " "$TMP/sal.txt"'

rm -f "$TMP/sal.txt"
# 8. Llega a la ISO, al instalador y a los equipos instalados.
es "va en lazaro-herramientas" 'grep -qw "lazaro-red" "$DIR/repo/herramientas.sh"'
es "menú con la ruta completa (paquete e instalador)" \
	'grep -q "s|^Exec=lazaro-red|Exec=/usr/local/sbin/lazaro-red|" "$DIR/repo/herramientas.sh" && grep -q "s|^Exec=lazaro-red|Exec=/usr/local/sbin/lazaro-red|" "$DIR/live/usr/sbin/lazaro-instalar"'
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-red " "$DIR/live/usr/sbin/lazaro-instalar"'
es "menú: Carpetas en red" 'grep -qx "Name=Carpetas en red" "$DIR/live/usr/share/lazaro/lazaro-red.desktop" && grep -qx "Exec=lazaro-red" "$DIR/live/usr/share/lazaro/lazaro-red.desktop"'
es "botón de la Bienvenida (38, solo en el sistema instalado)" 'grep -qx "Ejecutar=lazaro-red" "$DIR/live/usr/share/lazaro/bienvenida/funciones/38-red.conf" && grep -qx "Donde=instalado" "$DIR/live/usr/share/lazaro/bienvenida/funciones/38-red.conf" && grep -qx "Orden=380" "$DIR/live/usr/share/lazaro/bienvenida/funciones/38-red.conf"'
es "gvfs-smb en el USB de la Completa" 'grep -A3 "^LAZARO_HARDWARE_COMPLETA=" "$DIR/perfil/mkimg.lazaro.sh" | grep -qw gvfs-smb'
es "Samba, wsdd y avahi en el USB de la Completa" 'grep -A6 "^LAZARO_HARDWARE_COMPLETA=" "$DIR/perfil/mkimg.lazaro.sh" | grep -qw samba-server && grep -A6 "^LAZARO_HARDWARE_COMPLETA=" "$DIR/perfil/mkimg.lazaro.sh" | grep -qw wsdd-openrc && grep -A6 "^LAZARO_HARDWARE_COMPLETA=" "$DIR/perfil/mkimg.lazaro.sh" | grep -qw avahi-openrc'
es "el diagnóstico junta su registro" 'grep -q "lazaro-red.log" "$DIR/live/usr/sbin/lazaro-diagnostico"'
es "pkexec corre el programa de verdad (ruta real, también llamado por nombre)" 'grep -q "os.path.realpath(__file__)" "$PROG"'
es "capturas para el manual" 'grep -q "foto red " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start" && grep -q "foto red-compartir " "$DIR/live/usr/share/lazaro/pruebas/zz-lazaro-capturas.start"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
