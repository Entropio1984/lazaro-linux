# Controlador propietario de NVIDIA en Lázaro Linux

Estado: **opción A confirmada en la RTX 3060** (27-11-2026, ver la
sección 7). Este documento fija la arquitectura y los criterios con que se
probó. Se actualiza con los resultados reales de
`nvidia/prueba-viabilidad.sh` en cada equipo de prueba.

## 1. El problema de fondo

Lázaro Linux usa musl. Todo lo que NVIDIA entrega para el espacio de
usuario está compilado contra glibc:

| Pieza | Qué es | Quién la carga |
|---|---|---|
| `nvidia_drv.so`, `libglxserver_nvidia.so` | controlador 2D y GLX de Xorg | **el proceso de Xorg** |
| `libnvidia-egl-gbm.so`, `nvidia-drm_gbm.so` | GBM para compositores Wayland | **el proceso del compositor** |
| `libEGL_nvidia.so`, `libGLX_nvidia.so`, `libnvidia-glcore.so` | OpenGL y EGL | cada aplicación con OpenGL |
| `nvidia_icd.json` (apunta a `libGLX_nvidia.so`) | Vulkan | cada aplicación con Vulkan |
| `libcuda.so`, `libnvidia-encode.so`, `libnvcuvid.so` | CUDA, NVENC, NVDEC | cada aplicación que los use |
| `nvidia-smi`, `nvidia-persistenced`, `nvidia-settings` | programas | procesos propios |

Una biblioteca glibc no se puede cargar dentro de un proceso musl: el
cargador, el TLS, `pthread`, `malloc`, los símbolos versionados
(`memcpy@GLIBC_2.14`...) y los internos (`__libc_*`, `__register_atfork`,
`dlvsym`) son distintos. `gcompat` traduce lo básico, y alcanza para
programas sencillos, pero no para estas bibliotecas, que además cargan
otras (`libnvidia-tls`, `libnvidia-glsi`) con supuestos de glibc.

**La consecuencia que manda todo el diseño:** el proceso que dibuja la
pantalla (Xorg o el compositor Wayland) carga piezas de NVIDIA, así que
**tiene que ser un proceso glibc**. No basta con aislar las aplicaciones.

El kernel no tiene este problema: los módulos no usan libc y se compilan
con el `gcc` y `make` de Alpine sin cambios.

## 2. Opciones evaluadas

### A. Servidor gráfico glibc en un sysroot aislado (la elegida)

Un sistema glibc mínimo en `/opt/lazaro-nvidia/raiz` con Xorg y el
espacio de usuario de NVIDIA. LightDM o SDDM (musl, del sistema) arranca ese Xorg
en lugar del suyo. El escritorio (XFCE, MATE, LXQt, IceWM) y el
resto siguen siendo los programas musl de Alpine, que se conectan a Xorg
por el socket `/tmp/.X11-unix`, como siempre. El protocolo X no sabe de
libc. Firefox es la excepción: con el propietario activado, el
instalador pone el de Flathub (`org.mozilla.firefox`, en el USB de la
Completa) para que tenga aceleración con `GL.nvidia`, que queda
pendiente y se descarga sola al primer arranque con internet.

- **2D y escritorio**: acelerados por el propio `nvidia_drv.so` en Xorg.
  Resolución nativa, varios monitores, `xrandr`, cambio de modo.
- **Juegos, Steam, Proton y aplicaciones con 3D**: desde Flatpak, que ya
  es glibc. Flatpak instala solo la extensión
  `org.freedesktop.Platform.GL.nvidia-<versión>` que corresponde al
  módulo cargado (la lee de `/sys/module/nvidia/version`). Lázaro ya trae
  Flathub.
- **CUDA, NVENC, `nvidia-smi`**: dentro del sysroot y en Flatpak.
- **Aplicaciones musl de Alpine con OpenGL**: usan `llvmpipe` (Mesa por
  software). Es el precio de la arquitectura y hay que dejarlo escrito.
- **El sistema base no cambia**: nada glibc entra en `/usr` ni en
  `/lib`. Quitar el sysroot y los módulos deja el sistema como estaba.

### B. Compositor musl en el host y aceleración solo vía Flatpak

El servidor gráfico musl usa `nvidia-drm` en modo KMS (`modeset=1`) con
dibujo por software, y solo las aplicaciones Flatpak usan la GPU.

Probablemente no funciona. En X11, el `libGLX_nvidia` del cliente exige la
extensión GLX de NVIDIA en el servidor, y sin ella libglvnd elige Mesa.
En Wayland, un compositor sin GPU (renderizador pixman de wlroots) no
puede importar los buffers de la GPU que manda `egl-wayland`. La prueba la
descarta o la confirma en pocos minutos, así que se incluye como paso
opcional.

### C. Controladores libres: `nouveau` con GSP + NVK y Zink

Para Turing en adelante, Mesa ya tiene Vulkan (NVK) y OpenGL sobre Vulkan
(Zink), y el kernel usa el firmware GSP de NVIDIA. Todo es musl nativo,
sin sysroot. No es el controlador propietario y rinde menos en juegos,
pero es el **plan B** si A no pasa la prueba en la RTX 3060, y es lo que
ya usa Lázaro hoy.

### Descartadas

- **`gcompat` o `libc6-compat` solos**: ver la sección 1. La prueba lo
  intenta con `nvidia-smi` solo para dejar el resultado documentado.
- **Todo el escritorio dentro del sysroot**: funciona, pero convierte a
  Lázaro en una distribución glibc con Alpine debajo. Duplica el
  escritorio y las traducciones, y pierde el sentido del proyecto.

## 3. Qué tarjeta va por dónde

Basado en las generaciones que ya reconoce `lazaro-graficas`:

| Generación | Ejemplo | Módulo | Rama | Wayland | Salida |
|---|---|---|---|---|---|
| Turing, Ampere, Ada, Blackwell | RTX 3060 | abierto (`kernel-open`) | actual | sí (GBM) | propietario |
| Maxwell, Pascal, Volta | GTX 970, 1060 | cerrado | 580 (la última para ellas) | sí | propietario |
| Kepler | GT 740 | cerrado (`paquetes/nvidia-470`) | 470 (sin soporte, con parches de Lázaro) | no en la práctica | propietario legacy, solo Xorg; `nouveau` si la CPU tiene IBT activo |
| Fermi y anteriores | GT 540M | ninguno | 390 (sin soporte, sin Vulkan) | no | `nouveau` |
| Portátiles Optimus | | sigue en `nouveau` hasta probar PRIME offload | | | `nouveau` |

Blackwell solo funciona con el módulo abierto. Los portátiles Optimus
quedan fuera de la primera versión: necesitan PRIME render offload y la
configuración de dos GPU, y ninguno de los equipos de prueba lo cubre
salvo la GT 540M, que no lo soporta.

## 4. Piezas

### 4.1 Módulos del kernel

- Se extraen del mismo `.run` que el espacio de usuario: **el módulo y las
  bibliotecas tienen que ser exactamente de la misma versión**, o nada
  arranca.
- Paquete `paquetes/nvidia-open` (Turing y posteriores), con el mismo
  esquema que `broadcom-wl`, que ya usa `akms` en Alpine 3.24:
  - `nvidia-open-src`: el código de `kernel-open` y su `AKMBUILD`. `akms`
    lo compila para cada kernel instalado (`linux-lts` y `linux-lazaro`)
    y lo vuelve a compilar solo cuando el kernel se actualiza.
    Es el paquete que se instala: trae el firmware como dependencia.
  - `nvidia-open-firmware`: el firmware GSP (`gsp_*.bin`) y, para las Ampere y posteriores, `ucodes_*.bin`, en
    `/lib/firmware/nvidia/<versión>/`. No es el de
    `linux-firmware-nvidia`, que es el de `nouveau`.
  - Instalarlo **no activa NVIDIA**: deja los módulos en la lista negra y
    `nouveau` sigue mandando. Sin el espacio de usuario del sysroot, el
    escritorio musl se quedaría sin aceleración (sección 6).
- La activación (paso 4) pone `nouveau` en la lista negra y
  `nvidia-drm modeset=1 fbdev=1` (`/etc/modprobe.d/lazaro-nvidia.conf`), y
  rehace el initramfs para que `nouveau` no cargue ni en el arranque
  temprano. Los módulos de NVIDIA siguen en la lista negra de
  `nvidia-open.conf` (no cargan solos) y no van en el initramfs: los carga
  `lazaro-nvidia.initd` con `modprobe`, que es lo que permite volver a
  `nouveau` en el mismo arranque si algo falla. No hace falta tocar la
  línea del kernel en Limine ni en GRUB: todo va por `modprobe.d`.
- `lazaro-nvidia --rama` aplica la tabla de la sección 3 a la tarjeta del
  equipo (la generación la decide `lazaro-graficas`). Solo la combinación
  de las Turing y posteriores con la 620.73.04 está probada, y solo en la
  RTX 3060. Si el equipo tiene varias NVIDIA a las que no les toca la
  misma rama, o no es x86_64 (la ISO de 32 bits), queda `nouveau`.
- Paquete `paquetes/nvidia-470` (Kepler): `nvidia-470-src`, el módulo
  cerrado de la 470.256.02 con los parches de
  [nvidia-470xx-linux-mainline](https://github.com/joanbm/nvidia-470xx-linux-mainline)
  (Joan Bruguera; los mismos que `nvidia-470xx-dkms` de Arch), para akms.
  Solo `nvidia.ko` y `nvidia-modeset.ko`: `nvidia-drm` y `nvidia-uvm`
  (CUDA) no se compilan y Xorg no los necesita.
  - Hasta el 05-12-2026 Lázaro llevaba un parche propio
    (`kernel-6.18-gcc15.patch`, probado en la 6.18). Con Linux 7.3
    (Alpine 3.25) ya no compilaba: desde 6.19 los encabezados del kernel
    necesitan `-fms-extensions` y sin esa opción fallaban todas las
    pruebas de `conftest` (el módulo se armaba con las interfaces de los
    kernels más viejos), y 7.3 quitó `struct acpi_driver`. Los parches de
    Joan Bruguera siguen cada versión del kernel (ya llegan a la 7.4).
  - CI compila el módulo contra el `linux-lts-dev` de la versión de Alpine
    de `config.env` (trabajo `nvidia-470`, `pruebas/nvidia-470-compilar.sh`).
    Para actualizar los parches: copiar los nuevos de su carpeta `patches/`
    con el número de orden de su `extract_and_patch` delante, cambiar
    `source` y las sumas del APKBUILD y subir `pkgrel`.
  - El módulo es un binario sin marcas IBT: en una CPU con IBT activo
    (Intel 11.ª gen. o posterior) el kernel lo pararía. `lazaro-nvidia`
    deja esas Kepler en `nouveau` (`MOTIVO=470-cpu-con-ibt`) salvo que el
    kernel arranque con `ibt=off`.
- Pendiente: los módulos cerrados de la 580 (Maxwell, Pascal y Volta), con
  una versión de la 580 que compile en el 6.18.

#### Probar el paquete en el equipo

En Lázaro (como usuario normal, con `doas` configurado):

```
doas apk add alpine-sdk linux-lts-dev
abuild-keygen -a -i -n
cd lazaro-linux/paquetes/nvidia-open
abuild -r
doas apk add --allow-untrusted ~/packages/paquetes/x86_64/nvidia-open-src-*.apk ~/packages/paquetes/x86_64/nvidia-open-firmware-*.apk
akms status
```

`akms status` tiene que mostrar `nvidia-open` como `installed` para el
kernel en uso, y `/lib/modules/$(uname -r)` tiene que tener `nvidia.ko`.

### 4.2 Sysroot glibc

- Base: **Debian estable** (trixie), creada con `debootstrap`. Se elige
  Debian y no una distribución continua (Void, Arch) porque la ABI de Xorg
  tiene que quedarse quieta durante años para la rama 470.
- Contenido mínimo: `xserver-xorg-core`, `xserver-xorg-input-libinput`,
  libglvnd, `glxinfo` y `vulkaninfo` para diagnosticar, y el espacio de
  usuario de NVIDIA, instalado con el propio `.run`
  (`--no-kernel-module --no-install-libglvnd`).
- **No se arma en el equipo**: `nvidia/construir-raiz.sh` lo arma en el CI
  de GitHub (trabajo «Sysroot de NVIDIA») y lo deja en
  `lazaro-nvidia-raiz-<versión>.tar.zst`, con la misma versión que
  `lazaro-nvidia` (`VERSION_ACTUAL`). Comprueba que estén
  `nvidia_drv.so`, `nvidia-smi` y `nvidia-persistenced`, y que a las
  bibliotecas de NVIDIA no les falte nada dentro del sysroot. En la RTX
  3060, armarlo con `debootstrap` tardó 67 minutos.
- La ISO Completa (64 bits) trae ese archivo y el módulo de la rama actual
  (decisión del 27-11-2026): Turing y posteriores se instalan sin
  internet. Para las Kepler trae además el `.run` de la 470 (272 MB) en
  la misma carpeta `nvidia/`: también se instalan sin internet (decisión
  del 03-12-2026). `lazaro-nvidia --espacio-usuario 470.256.02 [ARCHIVO.run]`
  cambia el espacio de usuario del sysroot por el de la 470 (lo
  descarga de NVIDIA si no se le da el archivo) y comprueba siempre su
  SHA-512, que es la de `paquetes/nvidia-470/APKBUILD`.
- `/etc/lazaro-nvidia` dentro del sysroot guarda su versión: activarlo
  exige que el módulo del kernel sea la misma.
- **Seguridad** (decisión del 05-12-2026): el sysroot es Debian estable
  (trixie) con `trixie-updates` y `trixie-security`, nunca testing (un
  salto de glibc o de Mesa podría romper el Xorg de NVIDIA).
  `construir-raiz.sh` ya lo arma con los parches del día, y en los
  equipos "Actualizar el sistema" corre `lazaro-nvidia --parches`
  (`apt-get upgrade` dentro del sysroot; nunca quita ni agrega
  paquetes, y no toca los archivos de NVIDIA, que no son de ningún
  paquete). Lo que está en uso sigue con lo viejo hasta reiniciar.
- `nvidia-persistenced` no corre como root: arranca con
  `--user nvidia-persistenced` (un usuario del sysroot, que crean
  `construir-raiz.sh` y `lazaro-nvidia --parches`).

### 4.3 Integración con LightDM, SDDM, OpenRC y udev

Los archivos están en `live/usr/share/lazaro/nvidia/` y los instala
`lazaro-nvidia --activar`:

| Archivo | Va en | Qué hace |
|---|---|---|
| `nvidia-raiz` | `/usr/libexec/lazaro/` | monta lo que el sysroot necesita, crea `/dev/nvidia*` y ejecuta programas del sysroot |
| `lazaro-nvidia.initd` | `/etc/init.d/lazaro-nvidia` | antes de LightDM: carga los módulos, crea los dispositivos y monta |
| `nvidia-persistenced.initd` | `/etc/init.d/nvidia-persistenced` | el demonio de persistencia del sysroot (se separa solo; se para por su archivo de PID) |
| `60-lazaro-nvidia.rules` | `/etc/udev/rules.d/` | crea `/dev/nvidia*` al cargar los módulos (lo que haría `nvidia-modprobe`, que es glibc) |
| `60-lazaro-nvidia.conf` | `/etc/lightdm/lightdm.conf.d/` | `xserver-command=/usr/libexec/lazaro/nvidia-xorg` (LightDM 1.33 pone sus argumentos antes de los de xserver-command, así que no lleva argumentos propios) y `display-setup-script=... listo` |
| `60-lazaro-nvidia-sddm.conf` | `/etc/sddm.conf.d/60-lazaro-nvidia.conf` | lo mismo para SDDM (LXQt): `ServerPath=/usr/libexec/lazaro/nvidia-xorg` y `DisplayCommand=/usr/libexec/lazaro/nvidia-listo`, enlaces a `nvidia-raiz` (SDDM no pasa argumentos propios); `nvidia-listo` corre después el `DisplayCommand` de `50-pantalla-inicio.conf` o el `Xsetup` de SDDM |

- Montajes hacia el sysroot: `/dev`, `/dev/pts`, `/dev/shm`, `/proc`,
  `/sys`, `/run` (trae `/run/udev`, para que libinput encuentre teclado y
  ratón, y el archivo `-auth` de LightDM), `/tmp/.X11-unix` (para que los
  clientes musl encuentren la pantalla) y `/etc/X11/xorg.conf.d`, de solo
  lectura (el teclado que eligió el instalador). La configuración de
  NVIDIA del sysroot va en `/usr/share/X11/xorg.conf.d` para no quedar
  tapada.
- `nvidia-raiz xorg` llega a Xorg con `exec` en cada paso: Xorg conserva
  el PID que lanzó LightDM y la señal `SIGUSR1` ignorada, que es como
  LightDM se entera de que ya está listo.
- `lazaro-nvidia --activar` también deja `nouveau` en la lista negra,
  `nvidia-drm modeset=1 fbdev=1` y rehace el initramfs.
  `lazaro-nvidia --desactivar` lo deshace y vuelve a `nouveau` en el
  siguiente arranque, sin borrar el sysroot ni el módulo. Es la base de la
  vuelta atrás automática del paso 4.
- La vuelta atrás automática si Xorg no arranca ya está hecha
  (`lazaro-nvidia.initd`, ver 4.5).
- Pendiente: un espacio de nombres de montaje en lugar de montajes en el
  sistema.

#### Probar el sysroot en el equipo (RTX 3060)

Con el paquete `nvidia-open-src` ya instalado (4.1) y `akms status` en
`installed`:

1. Descargar el artefacto `nvidia-raiz` del último «Lázaro Linux ISO» de
   GitHub Actions y descomprimir el .zip.
2. En la carpeta del repositorio, como root:
   ```
   doas apk add zstd
   doas sh live/usr/sbin/lazaro-nvidia --activar ~/Downloads/lazaro-nvidia-raiz-620.73.04.tar.zst
   doas reboot
   ```
3. Tiene que aparecer LightDM y el escritorio XFCE. En una terminal:
   `doas /usr/libexec/lazaro/nvidia-raiz ejecutar nvidia-smi` muestra la
   tarjeta y el Xorg, y `grep NVIDIA /var/log/Xorg.0.log` (dentro del
   sysroot: `/opt/lazaro-nvidia/raiz/var/log/Xorg.0.log`) muestra el
   controlador.
4. Si el escritorio no arranca: Ctrl+Alt+F2, entrar como root y
   `sh lazaro-linux/live/usr/sbin/lazaro-nvidia --desactivar && reboot`.

### 4.5 Instalación desde la ISO Completa (paso 4)

- La Completa de 64 bits trae `nvidia-open-src`, `nvidia-open-firmware`,
  `nvidia-470-src` y `zstd` en su repositorio, y el sysroot y el `.run` de
  la 470 en la carpeta `nvidia/` de la ISO
  (`LAZARO_NVIDIA_RAIZ` de `build.sh`, que en el CI sale del trabajo
  «Sysroot de NVIDIA»).
- `lazaro-instalar` (`paso_nvidia`, al terminar el escritorio) lo instala
  solo si `lazaro-nvidia --rama` dice `propietario` con `nvidia-open-src`
  o `nvidia-470-src` y el escritorio es XFCE, MATE, LXQt o IceWM (los de
  Xorg: LightDM, y SDDM en LXQt; los Wayland, ver 4.6). No
  lo hace si la live arrancó en modo gráfico seguro (`nomodeset` o
  `lazaro.nvidia=seguro`), salvo con la 470: las Kepler casi siempre
  necesitan ese modo en la live (nouveau las cuelga), y el controlador
  de NVIDIA no tiene ese problema. Con la 470, después de descomprimir el
  sysroot cambia su espacio de usuario por el del `.run` de la ISO.
  Compila el módulo para cada kernel instalado (como `broadcom-wl`: akms
  no puede dentro del chroot; hasta 4 trabajos de `make`) y deja
  instalados `build-base` y las cabeceras del kernel, que akms necesita
  para recompilarlo con cada kernel nuevo,
  descomprime el sysroot, copia `lazaro-nvidia` y sus archivos a
  `/usr/local`, ejecuta `lazaro-nvidia --activar` y rehace el initramfs.
  Si algo falla, queda nouveau.
- Después de instalar, la ventana «Controlador NVIDIA» (`lazaro-nvidia
  --desde-usb` y `--reparar`) instala las cabeceras del kernel en uso
  (obligatorias: sin ellas no sigue) y, aparte, las de los otros kernels
  instalados. Si el USB o los repositorios no traen las de otro kernel
  (por ejemplo, el Kernel Lázaro sin internet), la instalación sigue con
  un aviso: ese kernel queda sin el módulo de NVIDIA (al arrancar con él,
  la vuelta atrás automática deja nouveau) hasta que haya internet y se
  pulse «Reparar».
- Vuelta atrás automática (`lazaro-nvidia.initd`): vuelve a nouveau en el
  mismo arranque si el módulo no carga, si no es de la misma versión que
  el sysroot, si falta el sysroot o si el Xorg del sysroot no avisa en 2
  minutos que arrancó (`display-setup-script` de LightDM llama a
  `nvidia-raiz listo`). En ese último caso para la pantalla de inicio
  (LightDM o SDDM) y `nvidia-persistenced`, quita los módulos y la vuelve a arrancar
  con el Xorg de Lázaro; si los módulos siguen en uso, `nouveau` entra en
  el arranque siguiente. Si `nouveau` sigue en la lista negra por otro
  lado (el modo gráfico seguro de `desktop-postinstall.sh`, el de las
  Kepler), la vuelta atrás es a ese modo seguro y no a `nouveau`. Queda
  escrito en `/var/log/lazaro-nvidia.log`.
- `60-lazaro-nvidia.conf` va con 60 para leerse después de
  `50-pantalla-inicio.conf` de `desktop-postinstall.sh`: en LightDM gana
  la última clave repetida y las dos ponen `display-setup-script`.
  `nvidia-raiz listo` corre después el de pantalla-inicio, así la
  resolución guardada se sigue aplicando.
- Prueba en el CI: `instalar uefi xfce sin-red nvidia` simula una NVIDIA
  (`lazaro.nvidia-propietario=forzar`), compila el módulo e instala el
  sysroot sin internet. Al arrancar el sistema en QEMU, sin la tarjeta, el
  módulo no carga y tiene que volver solo a nouveau con el escritorio
  funcionando.

- Licencia: la de NVIDIA permite copiar y redistribuir el controlador
  para Linux siempre que los binarios no se modifiquen (es lo que hacen
  Debian, Arch o Ubuntu). El sysroot lleva los archivos tal como los deja
  el instalador de NVIDIA, con su licencia en
  `/usr/share/doc/NVIDIA_GLX-1.0/LICENSE`, y `nvidia-open-firmware` la
  lleva en `/usr/share/licenses/`. El módulo abierto es MIT o GPL-2.0.

### 4.4 Wayland

Va después de Xorg. Mismo esquema: el compositor (Sway o labwc) se instala
en el sysroot y lo arranca LightDM. Las aplicaciones musl dibujan por
software y mandan buffers de memoria compartida, y las Flatpak usan la
GPU.

### 4.6 Escritorios Wayland (GNOME, Plasma, Sway, XFCE Wayland)

Con Wayland, el compositor es el servidor gráfico y carga GBM y EGL de
NVIDIA: tendría que ser glibc. KWin y Mutter no van solos (Qt o GTK, KDE
Frameworks, plasmashell o gnome-shell de la misma versión), y GNOME y
Plasma están dejando la sesión Xorg. Llevarlos al sysroot es llevar el
escritorio entero, que la sección 2 descarta. Decisión (Julián,
04-12-2026): con esos escritorios queda el controlador libre, y el
instalador lo explica:

- `lazaro-instalar` solo pone el oficial con XFCE, MATE, LXQt e IceWM.
- `lazaro-recomendar` (pantalla «Escritorio» de Calamares, y
  `lazaro-instalar-texto` con `OCULTOS` de `/run/lazaro/recomendacion`)
  pregunta a `lazaro-nvidia --rama` qué le tocaría a la tarjeta:
  - NVIDIA en modo seguro en la live (Kepler que nouveau cuelga,
    GeForce 7 o anterior, desconocida): **oculta** GNOME, Plasma, Sway y
    XFCE Wayland (irían a 640x480 con `llvmpipe`) y lo explica en el
    escritorio recomendado.
  - Maxwell, Pascal, Volta (rama 580): aviso fuerte en esos cuatro, porque
    nouveau no sube la frecuencia.
  - Kepler con nouveau funcionando: aviso de que va lento.
  - Turing o posterior: nota de que usarán nouveau (NVK y Zink van bien:
    OpenGL 4.6 y Vulkan 1.4 en la RTX 3060) y de que con XFCE, MATE o
    LXQt tendría el oficial (solo en la Completa).
- `pruebas/recomendacion.sh` cubre estos casos.

## 5. Criterios de la prueba (RTX 3060)

La arquitectura A se confirma si en la RTX 3060 pasan todos estos puntos:

1. El módulo abierto compila con las herramientas de Alpine y carga
   (`/proc/driver/nvidia/version`).
2. `nvidia-smi` del sysroot ve la tarjeta.
3. El Xorg del sysroot arranca en un TTY con `nvidia_drv.so`, y ve el
   teclado y el ratón.
4. `glxinfo` dentro del sysroot dice `OpenGL vendor string: NVIDIA`, y
   `vulkaninfo` muestra la tarjeta.
5. Un programa musl del sistema (un `xterm` de Alpine) se abre en ese
   Xorg.
6. (Opcional) Un Flatpak con `GL.nvidia` usa la tarjeta en ese Xorg.

Y se anota, sin que sea condición: qué hace `gcompat` con `nvidia-smi`,
qué renderizador ven las aplicaciones musl, cuánto ocupa el sysroot y
cuánto tarda en compilar el módulo.

Si falla el 1, se revisan las herramientas de compilación. Si falla el 3,
el 4 o el 5, se pasa a la opción C.

## 6. Límites que hay que asumir

- Es una configuración que NVIDIA no soporta. Funciona porque cada pieza
  corre en la libc para la que se compiló.
- Las aplicaciones musl de Alpine no tienen aceleración 3D ni decodificación
  de video por NVIDIA. Las que la necesiten tienen que venir de Flatpak.
- Las ramas 470 y 390 ya no reciben correcciones de NVIDIA: cada kernel
  LTS nuevo puede romper la compilación del módulo de la 470.
- Secure Boot exigiría firmar los módulos. Queda fuera por ahora.
- **Escritorios que componen con OpenGL** (Plasma con KWin, GNOME con
  Mutter): su gestor de ventanas es un programa musl, así que compone con
  `llvmpipe` aunque Xorg sea el de NVIDIA. En la prueba, Plasma con el
  módulo de NVIDIA cargado (sesión Wayland) abrió "excesivamente lento":
  KWin no encuentra GBM ni EGL de Mesa para la tarjeta y compone por
  software. XFCE, MATE, LXQt e
  IceWM componen con XRender o no componen, y no tienen ese problema. Para
  Plasma y GNOME hay dos salidas: llevar KWin o Mutter al sysroot (como el
  compositor Wayland de 4.4), o que el instalador recomiende otro
  escritorio cuando active el controlador propietario.
- Con el módulo de NVIDIA instalado, `nouveau` no se carga: si el Xorg del
  sysroot no arranca, el escritorio musl queda sin aceleración. La vuelta
  atrás automática a `nouveau` (paso 4 del plan) es obligatoria.

## 7. Resultados

### GT 740 (GK107, Kepler), i7 870, Alpine v3.24, kernel 6.18.66-0-lts

Con la 470.256.02 y el parche anterior, `kernel-6.18-gcc15.patch` (03-12-2026):

| Criterio | Resultado |
|---|---|
| 1. Módulo cerrado compila y carga | **Pasa** (`nvidia.ko` y `nvidia-modeset.ko`, gcc 15.2.0 y musl). Solo avisos de objtool por IBT (`!ENDBR`), sin efecto en una CPU sin IBT. |
| 3. Xorg del sysroot con `nvidia_drv.so` | **Pasa** (Debian trixie, Xorg 21.1) |
| 4. OpenGL y Vulkan en el sysroot | **Pasan**: OpenGL 4.6.0 NVIDIA 470.256.02 y Vulkan en la GT 740 |
| 5. Cliente musl en ese Xorg | **Pasa** |

Rendimiento (`glxgears` sin vsync, `nvidia/rendimiento-glxgears.sh`):
unos 18.460 FPS en ventana y 5.170 FPS a pantalla completa con la 470,
contra unos 800 FPS del modo gráfico seguro (VESA a 640x480 con
`llvmpipe`): unas 23 veces más, con la resolución nativa del monitor y
Vulkan. `nouveau` no es opción en esta tarjeta: cuelga el equipo.

Instalación limpia desde la Completa (04-12-2026), live en modo seguro,
XFCE, sin internet: el instalador compiló `nvidia-470` (unos 5 minutos;
akms falla dentro del instalador como se espera y el instalador compila
por su cuenta) y puso el espacio de usuario 470 del `.run` de la ISO en el
sysroot. Tras reiniciar, sin pasos a mano: módulo 470.256.02 cargado,
escritorio a 2560x1440 y sin vuelta atrás en `/var/log/lazaro-nvidia.log`.

Flatpak (04-12-2026): `flatpak update` instaló solo
`org.freedesktop.Platform.GL.nvidia-470-256-02` (lo eligió por el módulo
cargado). GPU-Viewer de Flathub (runtime GNOME 51) ve OpenGL 4.6.0 NVIDIA
470.256.02 con la GeForce GT 740 y Vulkan 1.2.175 de NVIDIA: el criterio 6
pasa en la GT 740.

### RTX 3060 (GA106, Ampere), Alpine v3.24, kernel 6.18.65-0-lts

| Criterio | Resultado |
|---|---|
| 1. Módulo abierto compila y carga | **Pasa** con la 620.73.04: 35 s con gcc 15.2.0 y musl. La 580.95.05 **no** compila: es anterior al 6.18, que cambió `pci_resize_resource` a 4 argumentos. |
| 2. `nvidia-smi` en el sysroot | **Pasa** |
| 3. Xorg del sysroot con `nvidia_drv.so` | **Pasa** |
| 4. OpenGL y Vulkan en el sysroot | **Pasan**, los dos con NVIDIA |
| 5. Cliente musl en ese Xorg | **Pasa** (`xdpyinfo` de Alpine) |
| 6. Flatpak con `GL.nvidia` | No probado todavía |

Anotaciones:

- Las aplicaciones musl ven `llvmpipe (LLVM 22.1.3, 256 bits)`, como se
  esperaba.
- Xorg del sysroot: `nvidia_drv.so` con aceleración 2D, monitor a
  2560x1440 en DFP-1, OpenGL 4.6.0 NVIDIA 620.73.04. Solo avisos menores
  (sin D-Bus del sistema ni `acpid` dentro del sysroot).
- **`nvidia-smi` funciona con `gcompat`**, sin glibc (aunque informa
  `CUDA UMD Version: N/A`, porque solo se copió `libnvidia-ml`). Es más de lo que se
  esperaba (sección 1). No cambia la decisión, porque Xorg y las
  bibliotecas de OpenGL son mucho más exigentes, pero vale la pena probar
  más adelante hasta dónde llega `gcompat`, por ejemplo con
  `nvidia-persistenced` o `libcuda`.
- El sysroot Debian trixie ocupa 520 MB. Tardó 67 minutos por la lentitud
  de `deb.debian.org` desde el equipo de prueba, y el primer intento de
  `debootstrap` falló por una descarga (el reintento lo resolvió). Para la versión final
  conviene un espejo cercano o un sysroot ya preparado que se descargue de
  una vez.
- La versión del controlador no puede ser fija: tiene que salir de una
  tabla por kernel y rama, o de la última de producción de NVIDIA. Mientras
  tanto, la prueba usa por defecto la 620.73.04, la que funcionó aquí.
