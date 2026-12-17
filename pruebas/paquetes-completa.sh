#!/bin/sh
# Prueba perfil/paquetes-completa.sh (lista de paquetes de la Completa y
# de la ISO de 32 bits) con índices de mentira:
#   - entra lo que pide desktop-postinstall.sh, con sus dependencias;
#   - pipewire-pulse nunca entra, aunque el script lo nombre: con él en
#     la lista, "apk fetch --recursive" de mkimage elegía pipewire-pulse
#     para el nombre "pulseaudio" y el PulseAudio real no llegaba a la ISO
#     (GT 740, 2026-12-10: sin sonido hasta la primera actualización);
#   - LAZARO_EXCLUIR y LAZARO_NUNCA siguen funcionando.
#
#   pruebas/paquetes-completa.sh

set -eu

DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$DIR/perfil/paquetes-completa.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fallos=0
n=0
ok() { n=$((n + 1)); echo "ok   $n $1"; }
mal() { n=$((n + 1)); fallos=$((fallos + 1)); echo "FALLO $n $1" >&2; }
es() { if eval "$2"; then ok "$1"; else mal "$1"; fi; }

# Índice de mentira, con lo que importa del de Alpine 3.25: pipewire-pulse
# provee "pulseaudio" con prioridad 1, el real tiene 10.
mkdir -p "$TMP/i"
cat > "$TMP/i/APKINDEX" <<'IDX'
P:pulseaudio
D:so:libwebrtc-audio-processing-1.so.3
k:10
S:1000

P:webrtc-audio-processing-1
p:so:libwebrtc-audio-processing-1.so.3=3
S:1000

P:pulseaudio-alsa
i:pulseaudio=17.0-r10 alsa-lib
S:1000

P:alsa-lib
S:1000

P:pipewire
S:1000

P:wireplumber
S:1000

P:pipewire-pulse
D:pipewire
p:pulseaudio=1.6.12-r2 pulseaudio-bluez=1.6.12-r2
k:1
S:1000

P:pipewire-pulse-openrc
i:pipewire-pulse openrc
S:1000

P:openrc
S:1000

P:xfce4-pulseaudio-plugin
D:pulseaudio
S:1000

P:vlc
S:1000

P:mate-media
S:1000

P:libfalsa-pw
p:so:libfalsa.so.1=1
k:5
S:1000

P:libfalsa-real
p:so:libfalsa.so.1=1
S:1000

P:usa-falsa
D:so:libfalsa.so.1
S:1000

P:gtk+3.0
S:1000

P:gtkx3.0
S:1000
IDX
tar -czf "$TMP/main.tar.gz" -C "$TMP/i" APKINDEX
# Los otros dos índices, vacíos.
mkdir -p "$TMP/v"
: > "$TMP/v/APKINDEX"
tar -czf "$TMP/vacio.tar.gz" -C "$TMP/v" APKINDEX

# Script de mentira: los dos caminos del Bloque 11 (sin pulseaudio-alsa,
# que tiene que entrar solo, por su install_if).
cat > "$TMP/script.sh" <<'SCR'
install_pkgs pipewire wireplumber pipewire-pulse pipewire-alsa
install_pkgs pulseaudio
install_pkgs xfce4-pulseaudio-plugin vlc mate-media usa-falsa gtk+3.0 gtkx3.0
SCR

lista() {
	sh "$PROG" "$TMP/lista" "$TMP/script.sh" "$TMP/main.tar.gz" "$TMP/vacio.tar.gz" "$TMP/vacio.tar.gz" -- "$@" > /dev/null 2>&1
}

lista openrc alsa-lib
es "entra el PulseAudio real" 'grep -qx pulseaudio "$TMP/lista"'
es "con sus dependencias" 'grep -qx webrtc-audio-processing-1 "$TMP/lista"'
es "y su complemento de ALSA (install_if)" 'grep -qx pulseaudio-alsa "$TMP/lista"'
es "pipewire-pulse no entra, aunque el script lo nombre" '! grep -qx pipewire-pulse "$TMP/lista"'
es "ni su servicio (install_if)" '! grep -qx pipewire-pulse-openrc "$TMP/lista"'
es "PipeWire en sí sí entra" 'grep -qx pipewire "$TMP/lista" && grep -qx wireplumber "$TMP/lista"'

LAZARO_EXCLUIR="vlc" LAZARO_NUNCA="mate-media" lista openrc
es "LAZARO_EXCLUIR y LAZARO_NUNCA siguen funcionando" '! grep -qx vlc "$TMP/lista" && ! grep -qx mate-media "$TMP/lista" && ! grep -qx pipewire-pulse "$TMP/lista" && grep -qx openrc "$TMP/lista" && grep -qx pulseaudio "$TMP/lista"'

# Un paquete vetado no cumple dependencias de otro, aunque tenga más
# prioridad: entra el otro que da lo mismo.
LAZARO_NUNCA="libfalsa-pw" lista openrc
es "un vetado no gana una dependencia: entra el otro proveedor" 'grep -qx usa-falsa "$TMP/lista" && grep -qx libfalsa-real "$TMP/lista" && ! grep -qx libfalsa-pw "$TMP/lista"'
# LAZARO_EXCLUIR con un nombre que tiene "+" (texto, no expresión regular).
LAZARO_EXCLUIR="gtk+3.0" lista openrc
es "LAZARO_EXCLUIR con gtk+3.0 lo saca a él y a nadie más" '! grep -qx "gtk+3.0" "$TMP/lista" && grep -qx gtkx3.0 "$TMP/lista"'
echo
if [ "$fallos" -eq 0 ]; then
	echo "Las $n pruebas pasaron."
else
	echo "$fallos de $n pruebas fallaron."
	exit 1
fi
