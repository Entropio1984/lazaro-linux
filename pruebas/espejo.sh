#!/bin/sh
# Prueba lazaro-espejo (botón "Espejo más rápido" de la Bienvenida) sin
# internet ni ventanas, con espejos de mentira servidos en 127.0.0.1:
#   - al cambiar de espejo solo cambian las líneas de Alpine: la versión,
#     las etiquetas, el repositorio de Lázaro, el del USB y los
#     comentarios quedan como estaban;
#   - la versión que se mide es la que el equipo usa de verdad;
#   - un espejo sin esa versión, o atrasado, se descarta;
#   - la lista de respaldo cuando la oficial no responde;
#   - --aplicar deja copia, y vuelve atrás si apk update falla.
#
#   pruebas/espejo.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/live/usr/sbin/lazaro-espejo"
TMP="$(mktemp -d)"
export PYTHONDONTWRITEBYTECODE=1
export LAZARO_TEXTO_DIR="$DIR/live/usr/share/lazaro"
unset LC_ALL LC_MESSAGES LANGUAGE
export LANG=C
# Los espejos de mentira están en esta máquina: sin proxy.
export NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# Espejos de mentira: rapido y lento tienen v3.25; sin325 solo v3.24;
# viejo tiene v3.25 pero su índice es de hace una semana. rapido tarda
# más en contestar pero descarga rápido; lento contesta enseguida pero
# descarga despacio: tiene que ganar rapido (manda la velocidad).
W="$TMP/web"
for e in rapido lento viejo; do
	for r in main community; do
		mkdir -p "$W/$e/v3.25/$r/x86_64"
		head -c 300000 /dev/urandom > "$W/$e/v3.25/$r/x86_64/APKINDEX.tar.gz"
	done
done
mkdir -p "$W/sin325/v3.24/main/x86_64"
echo x > "$W/sin325/v3.24/main/x86_64/APKINDEX.tar.gz"
hace_semana=$(($(date +%s) - 7 * 86400))
python3 -c 'import os, sys; [os.utime(p, (int(sys.argv[1]),) * 2) for p in sys.argv[2:]]' \
	"$hace_semana" "$W"/viejo/v3.25/*/x86_64/APKINDEX.tar.gz

cat > "$TMP/servidor.py" <<'EOF'
import functools, http.server, sys, time
class Pedido(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass
    def do_GET(self):
        if self.path.startswith("/rapido/"):
            time.sleep(0.3)
        return super().do_GET()
    def copyfile(self, origen, destino):
        if not self.path.startswith("/lento/"):
            return super().copyfile(origen, destino)
        while True:
            trozo = origen.read(32768)
            if not trozo:
                break
            destino.write(trozo)
            time.sleep(0.05)
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Pedido, directory=sys.argv[1]))
with open(sys.argv[2], "w") as f:
    f.write(str(s.server_address[1]))
s.serve_forever()
EOF
python3 "$TMP/servidor.py" "$W" "$TMP/puerto" 2>/dev/null &
SERVIDOR=$!
trap 'kill $SERVIDOR 2>/dev/null; rm -rf "$TMP"' EXIT
i=0
while [ ! -s "$TMP/puerto" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
B="http://127.0.0.1:$(cat "$TMP/puerto")"
export B

cat > "$TMP/prueba.py" <<'EOF'
import importlib.machinery, importlib.util, os, sys
cargador = importlib.machinery.SourceFileLoader("espejo", sys.argv[1])
espec = importlib.util.spec_from_loader("espejo", cargador)
e = importlib.util.module_from_spec(espec)
cargador.exec_module(e)
B = os.environ["B"]
fallos = 0
def caso(nombre, obtenido, esperado):
    global fallos
    if obtenido == esperado:
        print("ok   %s" % nombre)
    else:
        fallos += 1
        print("FALLO %s: salió %r, se esperaba %r" % (nombre, obtenido, esperado))

lineas = [
    "/media/sdb/apks",
    "# https://viejo.example/alpine/v3.20/main",
    "https://dl-cdn.alpinelinux.org/alpine/v3.25/main",
    "https://dl-cdn.alpinelinux.org/alpine/v3.25/community/",
    "@testing https://otro.example/alpine/edge/testing",
    "@lazaro /var/lib/lazaro-repositorio",
]
caso("espejo actual", e.espejo_actual(lineas), "https://dl-cdn.alpinelinux.org/alpine")
caso("versión: la de los repositorios", e.rama_de_alpine(lineas, "3.24.0"), "v3.25")
caso("versión: sin repositorios, la de alpine-release", e.rama_de_alpine(["/media/sdb/apks"], "3.25.1"), "v3.25")
caso("versión: edge", e.rama_de_alpine([], "3.26_alpha20261201"), "edge")
caso("lo que se usa", e.lo_que_se_usa(lineas),
     [("v3.25", "main"), ("v3.25", "community"), ("edge", "testing")])
caso("cambiar el espejo: solo las líneas de Alpine", e.cambiar_espejo(lineas, "https://nuevo.example/alpine"), [
    "/media/sdb/apks",
    "# https://viejo.example/alpine/v3.20/main",
    "https://nuevo.example/alpine/v3.25/main",
    "https://nuevo.example/alpine/v3.25/community",
    "@testing https://nuevo.example/alpine/edge/testing",
    "@lazaro /var/lib/lazaro-repositorio",
])
caso("direcciones válidas", [e.normalizar(u) for u in (
    "https://a.example/alpine/", "http://b.example", "https://c.example/x y", "ftp://d.example",
    "https://e.example/$(reboot)", "https://f.example/a/../b")],
    ["https://a.example/alpine", "http://b.example", None, None, None, "https://f.example/a/../b"])
caso("lista de espejos", e.leer_lista("https://a.example/alpine/\n\n# nada\nbasura\nhttp://b.example\nhttps://a.example/alpine\n"),
     ["https://a.example/alpine", "http://b.example"])

def sin_red(url):
    raise OSError("sin red")
c = e.candidatos("https://mio.example/alpine", sin_red)
caso("sin la lista oficial: la de respaldo, con el actual primero",
     (c[0], e.PRINCIPAL in c, len(c) > 5), ("https://mio.example/alpine", True, True))
c = e.candidatos(None, lambda url: "https://x.example\nhttps://y.example\nhttps://z.example\n")
caso("con la lista oficial: esa más el principal", c,
     [e.PRINCIPAL, "https://x.example", "https://y.example", "https://z.example"])

espejos = ["%s/%s" % (B, x) for x in ("lento", "sin325", "rapido", "viejo", "noexiste")]
avisos = []
r = e.medir(espejos, "v3.25", "x86_64", lambda *a: avisos.append(a))
caso("medir: sin la versión, atrasado o inexistente, fuera; el rápido primero",
     [x["url"] for x in r], ["%s/rapido" % B, "%s/lento" % B])
caso("medir: velocidad medida", all(x["kbs"] for x in r), True)
caso("medir: avisa el avance", avisos[-1], ("velocidad", 2, 2))
caso("medir: el que contesta primero (lento) no gana si descarga despacio",
     [x["url"] for x in sorted(r, key=lambda x: x["ms"])][0], "%s/lento" % B)

# Con un probador de mentira: fechas y velocidades a gusto.
import time as reloj
ahora = reloj.time()
def falso(datos):
    def probador(url, cuanto, espera=None, tope=None):
        for base, (t, fecha, velocidad) in datos.items():
            if url.startswith(base + "/"):
                if cuanto > 1024 and velocidad is None:
                    raise OSError("se cortó")
                return t, cuanto, cuanto / 1024 / (velocidad or 1), fecha
        raise OSError("no existe")
    return probador
r = e.medir(["a", "b", "c"], "v3.25", "x86_64", probador=falso({
    "a": (0.2, ahora, 100), "b": (0.1, None, 900), "c": (0.3, ahora - 3600, 500)}))
caso("medir: sin fecha, cuando los demás la dicen, fuera", [x["url"] for x in r], ["c", "a"])
r = e.medir(["a", "b"], "v3.25", "x86_64", probador=falso({
    "a": (0.2, ahora, None), "b": (0.1, ahora, None)}))
caso("medir: sin velocidad medida, ninguno queda como más rápido",
     [(x["url"], x["kbs"]) for x in r], [("b", None), ("a", None)])

# Candado: con otro programa instalando paquetes, no se toca nada.
import fcntl, subprocess
os.environ["LAZARO_ESPEJO_APK"] = ""
otro = open(e.CANDADO, "a")
fcntl.flock(otro, fcntl.LOCK_EX)
antes = open(e.REPOS).read()
caso("aplicar: espera el candado de apk y, si no se suelta, no cambia nada",
     (e.aplicar("%s/rapido" % B, espera=1), open(e.REPOS).read() == antes), (75, True))
otro.close()
os.makedirs(e.OCUPADO, exist_ok=True)
with open(os.path.join(e.OCUPADO, "pid"), "w") as f:
    f.write(str(os.getpid()))
caso("aplicar: con Actualizar el sistema en curso, no cambia nada",
     (e.aplicar("%s/rapido" % B), open(e.REPOS).read() == antes), (75, True))
os.unlink(os.path.join(e.OCUPADO, "pid"))
caso("aplicar: sin nadie más, sí", e.aplicar("%s/rapido" % B), 0)

caso("medir: la versión que se pide es la del equipo",
     e.medir(["%s/sin325" % B], "v3.24", "x86_64")[0]["url"], "%s/sin325" % B)
sys.exit(1 if fallos else 0)
EOF
printf '%s\n' "$B/lento/v3.25/main" > "$TMP/repos-py"
export LAZARO_ESPEJO_CANDADO="$TMP/candado" LAZARO_ESPEJO_OCUPADO="$TMP/actualizando" \
	LAZARO_ESPEJO_LOG="$TMP/espejo.log"
if LAZARO_ESPEJO_REPOS="$TMP/repos-py" LAZARO_ESPEJO_ARQ=x86_64 python3 "$TMP/prueba.py" "$PROG" > "$TMP/py.txt" 2>&1; then
	ok "funciones de lazaro-espejo"
else
	mal "funciones de lazaro-espejo"
fi
sed 's/^/     /' "$TMP/py.txt"

# --aplicar, con un archivo de repositorios de mentira.
R="$TMP/repositories"
cat > "$R" <<EOF
@lazaro /var/lib/lazaro-repositorio
$B/lento/v3.25/main
$B/lento/v3.25/community
EOF
cp "$R" "$TMP/original"
export LAZARO_ESPEJO_REPOS="$R" LAZARO_ESPEJO_ARQ=x86_64

rc=0
LAZARO_ESPEJO_APK="false" python3 "$PROG" --aplicar "$B/rapido/" > "$TMP/s.txt" 2>&1 || rc=$?
es "si apk update falla, vuelve a la lista anterior" '[ "$rc" = 5 ] && cmp -s "$R" "$TMP/original"'
# Cada paso, para la ventana ("# …") y para el registro.
es "aplicar: dice cada paso" 'grep -q "^# Comprobando que $B/rapido tenga Alpine v3.25/main" "$TMP/s.txt" &&
	grep -q "^# Bajando la lista de paquetes del espejo nuevo" "$TMP/s.txt"'
es "aplicar: el registro dice que no se cambió" 'grep -q "No se cambió a $B/rapido: apk no pudo leer" "$TMP/espejo.log"'

rc=0
LAZARO_ESPEJO_APK="" python3 "$PROG" --aplicar "$B/sin325" > "$TMP/s.txt" 2>&1 || rc=$?
es "un espejo sin la versión del equipo no se pone" '[ "$rc" = 4 ] && cmp -s "$R" "$TMP/original"'

rc=0
LAZARO_ESPEJO_APK="" python3 "$PROG" --aplicar 'https://x.example/$(reboot)' > "$TMP/s.txt" 2>&1 || rc=$?
es "una dirección rara no se acepta" '[ "$rc" = 2 ] && cmp -s "$R" "$TMP/original"'

: > "$TMP/espejo.log"
rc=0
LAZARO_ESPEJO_APK="true" python3 "$PROG" --aplicar "$B/rapido/" > "$TMP/s.txt" 2>&1 || rc=$?
es "aplicar: cambia el espejo y deja la versión" '[ "$rc" = 0 ] && grep -q "^LAZARO-ESPEJO-OK $B/rapido$" "$TMP/s.txt" &&
	[ "$(cat "$R")" = "@lazaro /var/lib/lazaro-repositorio
$B/rapido/v3.25/main
$B/rapido/v3.25/community" ]'
es "aplicar: el registro dice que quedó" 'grep -q "Listo: ahora se usa $B/rapido\.$" "$TMP/espejo.log"'
es "aplicar: guarda la lista anterior" 'cmp -s "$R.lazaro-espejo-antes" "$TMP/original"'
es "aplicar: el archivo queda legible para todos" '[ "$(stat -c %a "$R")" = 644 ]'
es "--actual" '[ "$(python3 "$PROG" --actual)" = "$B/rapido	v3.25" ]'

rc=0
python3 "$PROG" --otra > /dev/null 2> "$TMP/otra.txt" || rc=$?
es "una orden desconocida se rechaza" '[ "$rc" = 2 ] && grep -q "^Uso: lazaro-espejo" "$TMP/otra.txt"'

# El programa llega a los equipos instalados (paquete e instalador).
es "va en lazaro-herramientas" 'grep -qE "lazaro-espejo( lazaro-[a-z-]+)*; do" "$DIR/repo/herramientas.sh"'
es "el instalador lo copia" 'grep -q "install -Dm755 /usr/sbin/lazaro-espejo" "$DIR/live/usr/sbin/lazaro-instalar"'

echo
if [ "$fallos" -gt 0 ]; then
	echo "$fallos de $n pruebas fallaron." >&2
	exit 1
fi
echo "Las $n pruebas pasaron."
