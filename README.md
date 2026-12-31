<p align="center">
  <img src="docs/imagenes/pulso.gif" width="560" alt="Logo de Lázaro Linux con la línea de pulso que aparece al encender el equipo">
</p>

# Lázaro Linux

**Tu hardware aún tiene pulso.**

Lázaro Linux es un sistema operativo gratuito para darle una segunda vida
a computadores y portátiles viejos. Se instala desde una memoria USB, en
español, con unas pocas preguntas sencillas, y deja el equipo listo para
navegar por internet, escribir documentos, abrir PDF, ver YouTube e
imprimir.

> **Todavía está en desarrollo.** Ya se instala bien en varios equipos
> reales, pero pruébalo primero en un equipo de sobra o en una máquina
> virtual, y guarda una copia de tus archivos antes de instalar.

<p align="center">
  <img src="manual/imagenes/capturas/bienvenida.png" width="720" alt="La ventana de Bienvenida de Lázaro Linux sobre el escritorio XFCE">
  <br>
  <em>Lo primero que ves al encender: la Bienvenida, con todo a mano.</em>
</p>

## ¿Qué tiene de distinto?

- **Hecho para equipos viejos.** Está basado en
  [Alpine Linux](https://alpinelinux.org), uno de los sistemas más
  livianos que existen. Al arrancar mira tu equipo y te recomienda el
  escritorio que mejor le va según la memoria (con menos de 2 GB, LXQt;
  de 2 a 4 GB, XFCE) y la tarjeta gráfica. Si el disco es pequeño,
  desmarca la tienda Flathub para no llenarlo.
- **Sin pasos técnicos.** No hay que escribir comandos ni configurar nada
  a mano: idioma, teclado, sonido, wifi, impresoras y controladores de
  video quedan listos solos. Firefox viene siempre (salvo si eliges
  "Sin escritorio"). Todos los escritorios traen editor de texto
  (Mousepad en XFCE, LXQt, Sway e IceWM).
- **Funciona sin internet.** La edición Completa trae todo dentro del USB
  y se instala en un equipo que no tiene red. Aunque haya internet, la
  Completa instala todo desde el USB y no descarga nada (el teclado
  tampoco; Flathub queda puesto desde el USB y solo intenta bajar su
  descripción, con un minuto como máximo; la lista de programas de la
  tienda se espera 3 minutos como máximo y, si no llega, se baja sola
  después del primer arranque): tarda lo mismo con buena o mala
  conexión. En 64 bits, Firefox queda en tu idioma sin internet: la
  ISO trae sus paquetes de idioma (español y portugués), de la misma
  versión de Firefox. Las versiones nuevas llegan después, con el
  aviso de actualizaciones. Si instalas sin internet
  con la edición Ligera, lo que falta se completa la primera vez que el
  equipo se conecte (ver el [paso 7](#paso-7-el-primer-arranque)).
- **YouTube ligero.** Un reproductor de YouTube que no usa el navegador y
  gasta mucho menos procesador, para que los videos no se traben en
  equipos viejos.
- **Tarjetas NVIDIA.** Con la Completa de 64 bits, las RTX y GTX 16
  modernas y las de chip Kepler (como la GT 740) reciben el controlador
  oficial de NVIDIA, sin internet, aunque Lázaro use musl (ver
  [Tarjetas NVIDIA](#tarjetas-nvidia)). Con las demás revisa qué tarjeta
  tienes y decide solo si es seguro activar el controlador libre; si no,
  usa una imagen básica en lugar de dejarte la pantalla negra.
- **Siempre hay un plan B.** Si el escritorio no llega a abrir, aparece
  un instalador en modo texto que hace lo mismo con el teclado. Y si
  algo falla, el comando `lazaro-diagnostico` arma un informe para pedir
  ayuda.
- **Afinado para tu equipo.** Al instalar, el
  [Afinador](#afinador-que-el-equipo-responda-mejor) ajusta el sistema
  según tu procesador, tu memoria y tus discos para que no se congele con
  muchas pestañas abiertas ni al copiar a un pendrive. Todo se puede
  quitar con un clic.
- **Avisa de las actualizaciones.** Un icono en la barra te avisa cuando
  hay actualizaciones, y se instalan con un clic.
- **La tienda de aplicaciones lista.** Si la marcas, queda la tienda
  Flathub con miles de programas, y puedes elegir de entrada OnlyOffice
  o Brave. Google Chrome se instala después, con un clic, desde la
  Bienvenida.
- **Impresoras sin complicaciones.** Con
  [Lázaro Impresoras](#impresoras-agregar-la-impresora-sin-terminal)
  conectas la impresora, pulsas un botón y queda lista: busca sola las
  de USB y wifi, instala el controlador, imprime una hoja de prueba y,
  si no sale bien, prueba otro. También destraba la impresora en pausa
  o con trabajos atascados.
- **Tus nubes como carpetas.** Con
  [Lázaro Nubes](#lázaro-nubes-google-drive-onedrive-y-dropbox), tus
  archivos de Google Drive, OneDrive o Dropbox aparecen como una carpeta
  más, con un icono que dice si cada uno está sincronizado, en la nube o
  solo en tu equipo. Se instala con un botón de la Bienvenida.
- **Sway con una barra moderna.** Quien elige Sway recibe
  [Claudito Shell Fusion](#sway-con-claudito-shell-fusion): barra, menú
  de programas, wifi, volumen, avisos y fondos en un solo lugar.

## ¿Funciona en mi equipo?

- **Procesador de 64 bits** (x86_64). Casi todos los equipos desde 2008
  lo son. Para los más antiguos, de solo 32 bits (por ejemplo, muchos
  netbooks con Intel Atom N270 o N280, o portátiles con Pentium M o
  Core Duo), está la [ISO de 32 bits](#lázaro-de-32-bits).
- **Memoria (RAM):** 2 GB o más es lo cómodo. Con menos puede funcionar
  con LXQt, pero la sesión de prueba podría no llegar al escritorio; en
  ese caso usa el instalador en modo texto (ver
  [Problemas comunes](#problemas-comunes)). La sesión de prueba usa
  memoria comprimida (zram), como el sistema instalado, para que con
  2 GB alcance para el escritorio y el instalador a la vez.
- **Arranque BIOS o UEFI:** sirven los dos, también los equipos muy viejos.
- **Una memoria USB** de 4 GB para la edición Ligera o de 8 GB para la
  Completa.

Ya se probó en equipos reales como un Lenovo ideapad 110 (Celeron, 4 GB),
un HP Compaq CQ50 (Sempron de un núcleo) y PCs con tarjetas NVIDIA de
varias épocas, también con el controlador oficial de NVIDIA en una RTX
3060 y una GT 740.

## ¿Qué edición descargo?

| | **Ligera** | **Completa** |
|---|---|---|
| Tamaño | menos de 2 GB | unos 4,6 GB |
| ¿Necesita internet al instalar? | Para GNOME, KDE Plasma y las aplicaciones de Flathub, sí | No, nunca (aunque haya, instala todo desde el USB) |
| Escritorios sin internet | XFCE, MATE, LXQt, Sway, XFCE Wayland | Los 7, en todos los idiomas |
| Firmware (controladores de wifi y otros) | El de red, completo | Todo |
| Módems USB 3G/4G, ADSL (PPPoE), internet del celular por cable o Bluetooth (los módems 3G/4G y el Bluetooth, en el sistema instalado) | Sí | Sí |
| Descargar | [GitHub](https://github.com/Entropio1984/lazaro-linux/releases/tag/en-desarrollo) o [SourceForge](https://sourceforge.net/projects/lazaro-linux/files/Ligera/) | [Google Drive](https://drive.google.com/drive/folders/1T-KnU3UL_eWXOe4IfULU6H8iJpawKRq4) (carpeta Completa) o [SourceForge](https://sourceforge.net/projects/lazaro-linux/files/Completa/) |

**Si dudas, elige la Ligera**: descarga más rápido y alcanza para la
mayoría. Elige la Completa si el equipo no va a tener internet o si la
conexión es lenta. No hace falta crear ninguna cuenta para descargar.
Desde Google Drive la Completa suele bajar más rápido; como es un
archivo grande, Drive avisa que no puede revisarlo en busca de virus:
toca **Descargar de todos modos**. Si muchas personas la bajan el mismo
día, Drive puede bloquearla unas horas: en ese caso usa SourceForge.

### Lázaro de 32 bits

Una tercera ISO, aparte, para equipos **anteriores a 2008** cuyo
procesador no puede con la de 64 bits. Si tu equipo es de 64 bits, usa
la Ligera o la Completa: tienen más opciones.

- **Descargar:** el archivo que termina en `x86.iso`, en
  [GitHub](https://github.com/Entropio1984/lazaro-linux/releases/tag/en-desarrollo)
  o en [SourceForge](https://sourceforge.net/projects/lazaro-linux/files/32-bits/).
  Pesa menos de 2 GB y cabe en un USB de 4 GB.
- **Escritorio:** solo **IceWM**, liviano y moderno (XFCE y LXQt iban
  lentos en estos equipos): barra y menús oscuros con los colores de
  Lázaro, parecidos a Windows 10, con menú, ventanas, red, volumen y
  reloj; íconos en el escritorio; sin efectos visuales. En el sistema
  instalado, la tecla Imprimir Pantalla abre **Capturas** para sacar
  pantallazos (toda la pantalla, una ventana o una zona); la sesión de
  prueba no lo trae, para dejarle la memoria al instalador. También se puede
  instalar sin escritorio. Se instala sin internet. El menú de cada
  ventana (cerrar, maximizar...) sale en inglés: IceWM de Alpine viene
  sin traducciones.
- **Sesión de prueba con IceWM:** la sesión de prueba también es IceWM,
  así que con **1 GB de memoria** se instala con el instalador gráfico,
  igual que en 64 bits.
- **Fondo de IceWM:** el logo de Lázaro. Para poner una foto tuya
  (por ejemplo, una descargada): clic derecho sobre la foto, **Usar como
  fondo del escritorio**. O clic derecho en el escritorio,
  **Preferencias del escritorio**: si el modo dice "Rellenar con el
  color del fondo", el campo "Fondo" sale apagado hasta que eliges otro
  modo, como "Estirar y recortar para llenar toda el área del monitor". La papelera aparece en el escritorio.
- **Sin internet de principio a fin:** todo lo que se instala viene en
  la ISO, también la configuración final (sonido, memoria comprimida,
  indicador de red, impresoras) y los programas de "Software adicional".
  Nada queda pendiente para cuando haya conexión.
- **Navegador:** se instala
  **NetSurf**, muy liviano (usa unos 30 MB de memoria), para páginas
  sencillas. **Firefox** es una casilla
  de "Software adicional" (viene marcada): hace falta para el banco, el
  correo y los sitios modernos, pero es el programa más pesado; con 1 GB
  de memoria úsalo con pocas pestañas (Lázaro lo deja con menos
  procesos para que gaste menos). Trae ya puestas tres extensiones:
  **uBlock Origin** (bloquea publicidad), **h264ify** (pide a YouTube un
  formato de video que los equipos viejos reproducen sin trabarse) y
  **ff2mpv** (botón derecho sobre un video, "Play in MPV": lo abre en
  mpv, mucho más liviano que el navegador). mpv viene ajustado para
  procesadores viejos. Para YouTube también está
  [YouTube ligero](#youtube-ligero).
- **Equipos con menos de 1 GB de memoria** (por ejemplo 768 MB): la
  sesión de prueba no abre el escritorio, porque no cabría en la
  memoria. En su lugar aparece un aviso para instalar desde esa misma
  pantalla, con el teclado (`doas lazaro-instalar-texto`): hace las
  mismas preguntas y el sistema instalado queda igual, con su
  escritorio. En el menú de arranque también está la opción "instalar
  en modo texto, poca memoria" para elegirlo a mano.
- **Lo que no tiene:** Flatpak ni la tienda Flathub (OnlyOffice, Chrome
  y Brave no existen para 32 bits), VLC (mpv, el reproductor de YouTube
  ligero, ya abre videos y música), el kernel Lázaro, el controlador
  privativo de wifi Broadcom y la tienda de aplicaciones (pesa
  demasiado para estos equipos).
- **Mejoras de Lázaro:** igual que en 64 bits, **Actualizar el sistema**
  trae las herramientas nuevas de Lázaro y aplica solas las
  [mejoras para equipos ya instalados](#mejoras-para-equipos-ya-instalados).
  Un equipo de 32 bits instalado antes del 15 de noviembre de 2026 hay
  que conectarlo una vez (ver
  [Actualizaciones de las herramientas](#actualizaciones-de-las-herramientas)).
- **Requisitos:** procesador con SSE2 (Pentium 4, Pentium M, Atom o
  más nuevo) y arranque BIOS, que es el que traen estos equipos. Aprovecha
  hasta unos 3 GB de memoria.

## Manual de Lázaro

Además de esta guía hay un **manual completo en PDF**, con todo lo que
hace falta para instalar y usar Lázaro en el día a día. Viene dentro de
la ISO (icono **Manual de Lázaro** en el escritorio de la sesión de prueba
y en el menú del sistema instalado) y se descarga suelto junto a cada
ISO. Su código (LaTeX) está en la carpeta [`manual/`](manual/LEEME.md).

## Guía de instalación paso a paso

### Paso 1: descargar

Descarga el archivo `.iso` de la edición que elegiste y, en la misma
carpeta, el archivo `.sha256` que está a su lado. La ISO es el "disco"
de Lázaro: un solo archivo con todo el sistema adentro.

### Paso 2: comprobar que la descarga llegó entera (recomendado)

Una descarga cortada o dañada es la causa más común de que un USB no
arranque. Hazlo **antes** de grabar el USB. Abre una terminal en la
carpeta de la descarga y escribe:

- **En Linux:** `sha256sum -c lazaro-linux-*.sha256`
  (debe decir `La suma coincide` o `OK`).
- **En Windows** (PowerShell): `Get-FileHash .\lazaro-linux-*.iso`
  y compara el número largo con el que aparece dentro del archivo
  `.sha256` (puedes abrirlo con el Bloc de notas).

### Paso 3: preparar la memoria USB

Esto **borra todo lo que tenga la memoria USB**. Usa uno de estos
programas gratuitos:

- **[balenaEtcher](https://etcher.balena.io)** (Windows, Mac y Linux), el
  más sencillo: eliges la ISO, eliges el USB y pulsas "Flash".
- **[Rufus](https://rufus.ie)** (Windows): elige la ISO y, si pregunta, la
  opción **"Escribir en modo imagen DD"**.
- **[Ventoy](https://www.ventoy.net)**: deja copiar varias ISO en el mismo
  USB. Después de copiar la ISO, usa siempre **"Quitar el dispositivo de
  forma segura"** antes de sacar el USB: si lo sacas de golpe, la copia
  puede quedar dañada y el equipo no arranca. Copia también el archivo
  `.sha256` al USB: así puedes repetir el paso 2 sobre la copia que quedó
  en él.

### Paso 4: arrancar el equipo desde el USB

Con el USB conectado, enciende el equipo y pulsa repetidas veces la tecla
del **menú de arranque** apenas aparece el logo de la marca. Luego elige
el USB en la lista.

| Marca | Tecla habitual |
|---|---|
| Asus | Esc o F8 |
| Acer | F12 |
| Dell | F12 |
| HP / Compaq | Esc y luego F9 |
| Lenovo | F12, o el botón pequeño "Novo" al lado del de encendido |
| Toshiba | F12 |
| Sony Vaio | F11 o el botón "Assist" |
| PC de escritorio | F8, F11 o F12 |

Si no aparece el USB, entra a la configuración del equipo (suele ser F2
o Supr) y, en la sección "Boot", pon el USB primero. En algunos equipos
con UEFI también hay que desactivar "Secure Boot".

Aparece un menú con dos opciones. Espera unos segundos o pulsa Enter en
la primera, **Lázaro Linux**. Usa **modo gráfico seguro** solo si la
primera se queda en negro.

### Paso 5: la sesión de prueba

Primero aparece el logo de Lázaro con un pulso y, al rato, un escritorio
con la ventana de **Bienvenida** abierta. Esta es la **sesión de prueba
(live)**: todo corre desde la memoria del equipo y no se toca el disco.
Puedes cerrar la Bienvenida y probar el wifi, el sonido y el navegador.
Cuando quieras instalar, pulsa **Instalar Lázaro** en la Bienvenida (o
**Instalar Lázaro Linux** en el menú de aplicaciones o en el escritorio).

La sesión de prueba arranca en español. Para usar otro idioma u otro
teclado, pulsa **Idioma y teclado** en la Bienvenida: el teclado cambia
al instante (hay un recuadro para probar la ñ, los acentos y la @) y el
idioma cambia cerrando y volviendo a abrir solo el escritorio, sin
reiniciar el equipo. Después el instalador también se abre en ese
idioma. La Ligera trae en el USB solo el español; otro idioma se
descarga si hay internet (la Completa los trae todos). Las herramientas
de Lázaro (la Bienvenida, el Afinador, los Controladores y las demás)
también cambian de idioma: están en español, inglés y portugués de
Brasil, y con cualquier otro idioma salen en inglés. En un equipo viejo
el escritorio puede tardar uno o dos minutos en volver: espera, la
pantalla no pasa al modo texto por eso.

Lo que guardes aquí se pierde al apagar.

### Paso 6: instalar

El instalador pregunta, en este orden:

1. **Idioma, zona horaria y teclado.** Elige "Español" y tu país.
2. **Escritorio**: es el aspecto y el menú del sistema. Ya viene marcado
   el que Lázaro recomienda para tu equipo; si no sabes cuál elegir,
   déjalo así.

   | Escritorio | Para quién |
   |---|---|
   | **XFCE** (recomendado) | Rápido y parecido a Windows. Bueno para casi todos |
   | **LXQt** | El más liviano, para equipos con muy poca memoria |
   | **MATE** | Clásico y estable, similar a XFCE |
   | **KDE Plasma** | El más completo y vistoso; pide un equipo más nuevo |
   | **GNOME** | Moderno y diferente a Windows; pide un equipo más nuevo |
   | **XFCE Wayland** | XFCE con tecnología nueva, en prueba |
   | **Sway** | Para usuarios avanzados que usan mucho el teclado, con la barra [Claudito Shell Fusion](https://gitlab.com/linux-en-casa/claudito-shell-fusion) (en la Completa viene en el USB; en la Ligera llega en el primer arranque con internet; los equipos con Sway instalados antes siguen con waybar) |
   | **Sin escritorio** | Solo pantalla de texto, para servidores |

3. **Software adicional**: casillas para agregar programas. Si no sabes,
   deja lo que viene marcado.
   - **Fastfetch** y **Btop**: muestran datos y consumo del equipo.
   - **VLC**: reproduce casi cualquier video o música.
   - **LibreOffice**: procesador de textos, hojas de cálculo y
     presentaciones (como Word, Excel y PowerPoint).
   - **YouTube ligero**: ver abajo.
   - **Flatpak + tienda Flathub**: una tienda con miles de programas.
   - **OnlyOffice** (otra alternativa a Office, muy parecida en su
     aspecto) y **Brave Origin** (navegador que bloquea anuncios, sin
     criptomonedas, IA ni noticias; ver abajo). En la edición
     Ligera se instalan solos unos minutos después del primer arranque
     con internet. Son descargas grandes: si Flathub no responde o se
     corta la conexión, se reintenta solo, cada vez más espaciado (hasta
     cada 30 minutos), y sigue en el próximo encendido hasta terminar.
     En la Completa vienen en el USB.
   - **Google Chrome** ya no está aquí: se instala después, con un clic,
     desde la Bienvenida (ver
     [Aplicaciones de Flathub](#aplicaciones-de-flathub)).
4. **Disco**: **se borra el disco que elijas**, con todo lo que tenga.
   Si el equipo tiene Windows u otro sistema y quieres conservarlo, el
   instalador puede ofrecer la opción de instalar a su lado, pero
   guarda antes una copia de tus archivos.
5. **Usuario**: tu nombre, el nombre del equipo y una contraseña. La
   casilla **Iniciar sesión automáticamente** hace que el equipo entre
   directo al escritorio sin pedir la contraseña (para quitarlo
   después: `doas rm /etc/lazaro/autologin` y reiniciar).

Revisa el resumen y pulsa **Instalar**. Puede tardar desde unos minutos
hasta más de una hora en equipos lentos o si descarga cosas de internet.
Al terminar, reinicia y saca el USB.

### Paso 7: el primer arranque

- Si marcaste aplicaciones de Flathub, se instalan solas en segundo plano
  cuando haya internet. Dales unos minutos.
- Para Google Chrome, abre la Bienvenida y pulsa **Aplicaciones de
  Flathub** (necesita internet).
- Si instalaste **sin internet con la Ligera**, falta la configuración
  final, y el equipo arranca en una **pantalla de texto** con un aviso
  (no es un error). Conecta el cable de red, o entra con tu usuario y
  contraseña y conecta el wifi escribiendo
  `nmcli device wifi connect "NOMBRE DE LA RED" --ask` (te pide la
  clave). En unos minutos termina sola y aparece la pantalla de inicio;
  entra desde ahí. No hace falta reiniciar.
- Para instalar más programas, abre la **tienda de aplicaciones** desde
  el menú (Discover en Plasma y LXQt, GNOME Software en los demás).
  La lista de programas para instalar se descarga sola de internet al
  instalar, se renueva una vez al día y también **cada vez que abres la
  tienda** (por detrás, sin hacerla esperar; sin internet no pasa nada).
  Si instalaste sin internet y la tienda todavía no tiene lista, al
  abrirla con internet un aviso espera a que llegue, como mucho 3
  minutos (**Abrir ya** no espera); mientras tanto la tienda solo
  muestra lo que ya está instalado.
- Para sacar una **captura de pantalla**, pulsa la tecla Imprimir
  Pantalla: cada escritorio abre su programa de capturas (en LXQt,
  ScreenGrab).
- Cuando haya actualizaciones, un icono en la barra te avisa; al hacer
  clic se abre **Actualizar el sistema**, que solo pide tu contraseña.
  (En KDE Plasma se actualiza desde Discover.)

## YouTube ligero

En el menú, sección Multimedia (Sonido y video), aparece **YouTube**.
Busca con una ventana sencilla (Pipe Viewer) y reproduce con mpv en
**480p**, el formato que menos procesador gasta. No necesita navegador.
Detalles: sección "YouTube ligero" del
[README de alpine-desktop-setup](https://github.com/Entropio1984/alpine-desktop-setup#youtube-ligero).

- **Si el video se traba** (procesador de un solo núcleo): en Pipe
  Viewer, menú de preferencias, resolución 360. Se guarda al cerrar la
  ventana.
- **Si deja de funcionar** (YouTube cambia seguido): abre una terminal y
  escribe `doas apk upgrade yt-dlp yt-dlp-ejs pipe-viewer`. Si aún no
  hay arreglo en la versión de Alpine, se puede tomar el de la versión en
  desarrollo:
  `doas apk upgrade --repository https://dl-cdn.alpinelinux.org/alpine/edge/community yt-dlp yt-dlp-ejs yt-dlp-ejs-rt-quickjs`.

## Sway con Claudito Shell Fusion

Si eliges **Sway** al instalar, su barra es
[**Claudito Shell Fusion**](https://gitlab.com/linux-en-casa/claudito-shell-fusion),
un proyecto libre (licencia GPLv3) de la comunidad
[Linux en Casa](https://www.youtube.com/@LinuxenCasa), hecho con
[Quickshell](https://quickshell.org). Reúne en un solo lugar la barra, el
menú de programas, el wifi, el volumen, el bluetooth, la batería, los
avisos, el menú de apagado y el cambio de fondo y de modo claro u oscuro.
Lázaro le agrega el botón que avisa de las actualizaciones, como en los
demás escritorios.

<p align="center">
  <img src="docs/imagenes/sway-claudito.png" width="720" alt="Sway con la barra Claudito Shell Fusion arriba, una terminal y el editor de texto">
</p>

| Tecla | Qué hace |
|---|---|
| Windows + D | Abre el menú de programas |
| Windows + Enter | Abre una terminal |
| Windows + E | Abre el explorador de archivos (Thunar) |
| Windows + Mayús + Q | Cierra la ventana |
| Windows + Alt + K | Muestra todos los atajos |
| Windows + Alt + W | Cambia el fondo de pantalla |
| Windows + Alt + T | Pasa del modo claro al oscuro |
| Windows + Mayús + X | Menú para apagar, reiniciar o cerrar sesión |
| Teclas de volumen | Suben, bajan o silencian el sonido (y el micrófono) |

Cómo llega a tu equipo:

- **Completa:** viene en el USB y queda puesta al instalar, aunque no
  haya internet.
- **Ligera:** no cabe en el USB (pasaría de 2 GB). Hasta el primer
  arranque con internet la barra es la sencilla (*waybar*); después
  Claudito se instala solo y aparece al volver a entrar.
- **Equipos con Sway instalados antes:** siguen con waybar.
- **Si Claudito no arranca** (por ejemplo, justo después de una
  actualización grande de Alpine), vuelve waybar sola, para que nunca
  falte la barra.

Lázaro usa una versión de Claudito ya probada y no la última del día,
porque el proyecto cambia muy seguido. Quickshell no está en Alpine:
Lázaro lo compila y lo publica en su propio repositorio, firmado (ver
[Repositorio de Lázaro](#repositorio-de-lázaro-compilar-y-publicar)). El
script [alpine-desktop-setup](https://github.com/Entropio1984/alpine-desktop-setup)
también pone Claudito en cualquier Alpine de 64 bits con Sway. Gasta unos
70 MB más de memoria que waybar y se ve mejor con aceleración 3D.

## Problemas comunes

**El equipo no arranca desde el USB, o se detiene con un error.**
Revisa que la descarga esté bien con el
[paso 2](#paso-2-comprobar-que-la-descarga-llegó-entera-recomendado) y
graba el USB otra vez (o usa otro USB). Con Ventoy, repite el paso 2
sobre la copia del USB: si no coincide o da "error de entrada/salida",
esa copia está dañada.

**La pantalla se queda en negro.** Reinicia y elige **modo gráfico
seguro** en el menú del paso 4. Pasa sobre todo con tarjetas NVIDIA
viejas; ver [Tarjetas NVIDIA](#tarjetas-nvidia).

**El escritorio no abre.** Si a los 5 minutos no apareció (o si se
cerró y no volvió en un minuto), la pantalla pasa sola a modo texto con
un aviso. Si el escritorio vuelve después, la pantalla regresa sola a
él (salvo que ya hayas empezado el instalador en modo texto). La consola
entra sola con el usuario `lazaro` (no pide usuario ni contraseña):
escribe `doas lazaro-instalar-texto`. Es el mismo
instalador, con menús que se manejan con las flechas, la barra
espaciadora y Enter, y no borra nada hasta que confirmas el resumen.
Revisa lo que escribes igual que el gráfico: la zona horaria tiene que ser
una ciudad (por ejemplo `America/Bogota`, no solo `America`), el nombre
del equipo no empieza ni termina con guion y no puede ser `localhost`. Para
conectar el wifi antes, escribe (con las comillas)
`nmcli --ask device wifi connect "NOMBRE DE LA RED"`; después te pide la
clave (así no queda escrita en la pantalla ni en el historial).

**No hay wifi.** Algunos portátiles tienen un botón o una combinación de
teclas (por ejemplo Fn + F2) para encender el wifi; revisa que esté
encendido. Si sigue sin aparecer ninguna red, pide ayuda con el
[informe de diagnóstico](#diagnóstico-pedir-ayuda).

**Wifi Broadcom en la sesión de prueba.** Muchos portátiles de 2008 a
2015 traen una tarjeta Broadcom que solo funciona con el controlador de
Broadcom, que es cerrado. En la sesión de prueba (antes de instalar) ese
wifi no aparece: conéctate por cable o comparte el internet del celular
por USB. Al instalar, Lázaro detecta la tarjeta y deja puesto ese
controlador (tarda unos minutos más); en el sistema instalado el wifi
ya funciona. Con la edición Ligera, para esto hace falta internet
durante la instalación (por cable o el celular por USB); la Completa
trae todo lo necesario.

**Falta un controlador (impresora, huellas, wifi viejo...).** Lázaro
revisa el equipo al instalar y deja puesto lo que necesita: impresoras
HP, Epson, Brother y Samsung, escáneres, lectores de huellas y de
tarjetas (DNI electrónico), el sonido de los portátiles Intel nuevos,
el ahorro de batería y el firmware que le falte a cualquier pieza. Si
después conectas algo que necesita un controlador, aparece un aviso; el
programa **Controladores** del menú hace la misma revisión cuando
quieras. Algunos wifi muy viejos (Broadcom b43, Intel PRO/Wireless
2100/2200, Prism54) necesitan un firmware que no se puede incluir sin
más: el aviso te pide permiso para descargarlo o, en el caso de Intel
(que viene en el USB), que aceptes su licencia. En la sesión de prueba
el aviso solo ofrece eso, para que el wifi funcione antes de instalar;
lo demás (impresoras, huellas...) se instala solo al instalar.

**La hora está mal en el primer arranque.** Se corrige sola en unos
minutos al conectarse a internet.

### Tarjetas NVIDIA

Lázaro maneja una NVIDIA de una de dos maneras:

- Con el **controlador oficial de NVIDIA** (propietario): resolución del
  monitor, aceleración 3D para juegos y la tarjeta a su ritmo. Lo instala
  la **Completa de 64 bits**, sin internet, con XFCE, MATE o LXQt.
- Con el **controlador libre** (nouveau), en el resto de los casos.

#### Qué controlador recibe cada tarjeta

| Tarjeta | Controlador |
|---|---|
| GTX 16, RTX 20 y más nuevas (Turing en adelante) | Oficial 620.73.04 (módulo abierto) |
| Kepler: GT 740, GTX 650 a 690, GTX 760 a 780, GT 710, Titan y muchas GT 630/640/730 | Oficial 470.256.02, con arreglos de Lázaro para los kernels nuevos. Si el procesador tiene IBT activo (Intel de 11.ª generación o más nuevo, salvo con `ibt=off` al arrancar) queda nouveau: IBT no deja cargar la 470 |
| Maxwell, Pascal, Volta: GTX 745/750, GTX 900 y 1000, Titan X, Titan V | Por ahora nouveau: su controlador oficial (580) todavía no está preparado |
| Fermi y más viejas: GT 540M, GTX 400 y 500, y algunas GT 630/640/730 | nouveau: NVIDIA ya no tiene un controlador que sirva |
| Portátiles con dos tarjetas (Intel o AMD + NVIDIA) | nouveau, que permite apagar la NVIDIA |

Lo que cuenta es el chip, no el nombre comercial: la GT 630, la GT 640 o
la GT 730 salieron con chip Kepler o Fermi según el modelo, y el
instalador decide por el chip. El oficial necesita un escritorio con
Xorg (XFCE, MATE o LXQt); con Plasma, GNOME, Sway o XFCE Wayland queda
nouveau (ver [Y los escritorios Wayland](#y-los-escritorios-wayland)).

#### Qué es el sysroot y por qué hace falta

Lázaro está hecho sobre Alpine, que usa la biblioteca básica **musl**.
NVIDIA entrega sus bibliotecas solo para **glibc**, la de casi todas las
demás distribuciones, y un programa musl no puede cargar una biblioteca
glibc. El problema es el servidor gráfico (Xorg): el controlador de
NVIDIA se carga *dentro* de él, así que ese programa tiene que ser glibc.

La solución es un **sysroot**: un sistema Debian pequeño (unos 500 MB) en
`/opt/lazaro-nvidia/raiz`, con solo Xorg y las bibliotecas de NVIDIA. El
escritorio, Firefox, LibreOffice y el resto siguen siendo los programas
de Lázaro, y se conectan a ese Xorg como al de Alpine: la conversación
entre un programa y el servidor gráfico no depende de la biblioteca
básica. El módulo del kernel no usa ninguna de las dos y se compila en el
equipo con las herramientas de Alpine.

#### Cómo funciona

- **Al instalar:** el instalador reconoce la tarjeta, compila el módulo
  (unos 5 minutos), copia el sysroot desde el USB y lo activa. No
  descarga nada.
- **Al arrancar:** el servicio `lazaro-nvidia` carga el módulo y prepara
  el sysroot, y la pantalla de inicio (LightDM, o SDDM en LXQt) arranca
  el Xorg del sysroot en lugar del de Alpine.
- **Si algo falla:** si el módulo no carga o Xorg no arranca en 2
  minutos, vuelve solo a nouveau (o al modo seguro, en las Kepler) y el
  escritorio aparece igual. Queda escrito en `/var/log/lazaro-nvidia.log`.
- **Con cada kernel nuevo:** akms vuelve a compilar el módulo solo.

#### Después de instalar: la ventana Controlador NVIDIA

En los equipos de 64 bits con tarjeta NVIDIA, la Bienvenida (*Tu equipo*)
y el menú de aplicaciones traen **Controlador NVIDIA**. Muestra la
tarjeta, qué controlador usa y, si no puede usar el oficial, por qué (un
portátil con dos tarjetas, una Maxwell o Pascal, un escritorio Wayland...).

<img src="docs/imagenes/nvidia.png" alt="Ventana Controlador NVIDIA: GeForce RTX 3060 con el controlador libre, lista para instalar el oficial desde el USB de la Completa" width="480">

- **Instalar:** si instalaste sin el controlador oficial (desde la Ligera,
  o con Plasma y después cambiaste a XFCE), conecta el **USB de la
  Completa de 64 bits** (o elige su archivo `.iso` con **Elegir archivo
  ISO…**) y pulsa **Instalar controlador NVIDIA**. Tarda unos minutos
  (compila el módulo para tu kernel) y no necesita internet: el sysroot
  de 520 MB solo viene en la Completa. Antes revisa que el USB use la misma
  versión de Alpine que el equipo (una Completa de la misma versión de
  Lázaro siempre sirve), que el controlador venga firmado con la llave de
  Lázaro (Completa 0.3 o más nueva) y no esté dañado, y que haya 1,5 GB
  libres. Si hay internet, instala además
  la pieza de NVIDIA para los juegos de Flatpak; si no, la ventana ofrece
  después **Instalar la pieza para Flatpak**.
- **Si volvió solo al libre:** dice cuándo y por qué (por ejemplo, "el
  módulo de NVIDIA no cargó") y ofrece **Reparar**, que vuelve a compilar
  el módulo y lo activa.

<img src="docs/imagenes/nvidia-vuelta.png" alt="La misma ventana cuando Lázaro volvió solo al controlador libre: el motivo, el botón Reparar y Borrar el controlador oficial" width="480">

- **Volver al controlador libre:** desactiva el oficial sin borrarlo (se
  puede volver a activar sin el USB). Marcando **Borrar también los
  archivos**, o con el botón **Borrar el controlador oficial** cuando ya
  no está en uso, quita todo y libera unos 520 MB.
- En el modo seguro, ofrece **Resolución de pantalla**.

Todo pide la contraseña y queda escrito en `/var/log/lazaro-nvidia.log`.
Con la terminal: `lazaro-nvidia --estado` muestra lo mismo que la
ventana; `doas lazaro-nvidia --desde-usb /media/<usuario>/<USB>`,
`--reparar` y `--quitar-todo` hacen lo de los botones (no corren a la vez
que la ventana).

#### Qué programas aprovechan la tarjeta

- **Todo el escritorio:** imagen, resolución, varios monitores y el
  movimiento de las ventanas, en todos los programas.
- **Aceleración 3D (OpenGL y Vulkan): los programas de Flathub.** Juegos,
  Steam y cualquier programa con 3D instalado desde Flathub. Flatpak trae
  sus propias bibliotecas glibc y puede usar las de NVIDIA. Probado en
  la GT 740: OpenGL 4.6 y Vulkan de NVIDIA dentro de un Flatpak.
- **Sin aceleración 3D: los programas de Alpine.** Firefox, VLC, mpv,
  LibreOffice y los juegos de Alpine dibujan el 3D con el procesador
  (llvmpipe), y el video también lo decodifica el procesador. En el uso
  diario no se nota; un juego 3D, mejor desde Flathub.

#### Y los escritorios Wayland

Plasma, GNOME, Sway y XFCE Wayland usan Wayland: ahí el programa que
dibuja la pantalla es el propio gestor de ventanas (KWin, Mutter), un
programa de Alpine que no puede cargar el controlador de NVIDIA. Con
ellos el instalador deja el controlador libre:

- **GTX 16, RTX 20 y más nuevas:** nouveau con NVK y Zink da aceleración
  3D (OpenGL 4.6 y Vulkan 1.4 en la RTX 3060). Menos rápido que el
  oficial en juegos, pero el escritorio va bien.
- **Maxwell y Pascal (GTX 750 a 1080):** nouveau no sube la frecuencia de
  la tarjeta; Plasma y GNOME van lentos.
- **Kepler (GT 740):** nouveau suele colgar la tarjeta y queda el modo
  seguro, sin aceleración.

El instalador avisa al elegir uno de esos escritorios con una NVIDIA, y
si la sesión de prueba arrancó en modo seguro no los ofrece. Llevar el
oficial a Plasma o GNOME exigiría meter el escritorio entero en el
sysroot.

#### Firefox con aceleración

Con el controlador oficial, el instalador pone el **Firefox de Flathub**
en lugar del de Alpine: los programas de Alpine no pueden usar el OpenGL
de NVIDIA y dibujarían sin la tarjeta (videos y páginas pesadas irían
con el procesador). La Completa lo trae en el USB; la pieza `GL.nvidia`
se descarga sola en segundo plano la primera vez que el equipo arranca
con internet, y desde ahí Firefox usa la tarjeta. Sin NVIDIA, o con
nouveau, queda el Firefox de Alpine.

Dos diferencias con el de Alpine: la descarga es mayor, y las
extensiones que hablan con un programa del equipo (gestores de
contraseñas como KeePassXC) necesitan un ajuste aparte para funcionar
dentro de Flatpak.

#### Abrir un programa con aceleración 3D

1. Instálalo desde Flathub (por ejemplo, desde la tienda de aplicaciones).
2. Con internet, actualiza una vez con **Actualizar el sistema**: Flatpak
   descarga solo la pieza `GL.nvidia` de la misma versión que tu
   controlador (compruébalo con `flatpak list --runtime | grep GL.nvidia`).
3. Ábrelo desde el menú, como cualquier programa.

Para ver si el controlador oficial está en uso, o quitarlo:

```
cat /proc/driver/nvidia/version                           # versión cargada
doas /usr/libexec/lazaro/nvidia-raiz ejecutar nvidia-smi   # la tarjeta
doas lazaro-nvidia --desactivar                           # quitarlo (y reiniciar)
```

Al quitarlo vuelve nouveau o, si el equipo estaba en modo seguro (como
las Kepler), el modo seguro. El sysroot y el módulo quedan guardados.

#### Dónde se probó

| Equipo | Controlador | Resultado |
|---|---|---|
| RTX 3060 (Ampere), Ryzen 9 5900X | Oficial 620.73.04, módulo abierto | Instalación desde la Completa con XFCE, sin pasos a mano: 2560x1440, OpenGL 4.6, Vulkan, `nvidia-smi` |
| GT 740 (Kepler), Core i7 870 | Oficial 470.256.02, con arreglos de Lázaro | Instalación desde la Completa con XFCE, sin internet: 2560x1440, OpenGL 4.6, Vulkan; en 3D, unas 23 veces más rápida que el modo seguro. Flatpak con `GL.nvidia-470-256-02`: OpenGL 4.6 y Vulkan 1.2 de NVIDIA |
| GT 540M (Fermi), Asus K53SV con dos tarjetas | nouveau | Se queda con nouveau |

Con Alpine 3.24 y su kernel LTS 6.18. Los detalles técnicos están en
[docs/nvidia/ARQUITECTURA.md](docs/nvidia/ARQUITECTURA.md).

#### Modo seguro y nouveau

Con las tarjetas que se quedan con nouveau, Lázaro revisa antes qué
tarjeta es. Si es **más antigua** (GeForce FX, 6 y 7) o una
**desconocida** que maneja la pantalla sola, o si la sesión de prueba
arrancó en modo seguro (como pasa con muchas Kepler, a las que nouveau
deja colgadas), usa una imagen básica y muestra un aviso, para evitar
pantalla negra o bloqueos. Su resolución se elige en **Resolución de
pantalla (modo seguro)**, en el menú.

Si aun así falla, puedes forzar la decisión al arrancar desde el USB:

- **Menú gris con dos opciones (UEFI)**: con las flechas, ponte en la
  primera opción y pulsa **e**. Baja hasta la línea que empieza con
  `linux`, ve al final con la tecla Fin, escribe un espacio y
  `lazaro.nvidia=seguro`, y arranca con **Ctrl+X** o **F10**.
- **Pantalla negra que dice `boot:` (BIOS)**: escribe
  `lazaro lazaro.nvidia=seguro` y pulsa Enter.

Usa `lazaro.nvidia=activa` en lugar de `seguro` para forzar nouveau. El
sistema instalado recuerda esta elección. Con una Kepler, arrancar en
modo seguro no impide que el instalador ponga el controlador oficial.

## Herramientas de Lázaro

Lázaro trae sus propias herramientas para cuidar el equipo (las de esta
sección, más Impresoras, Controladores, Controlador NVIDIA y
Diagnóstico). Todas se
abren desde el menú de aplicaciones o desde una **terminal** (búscala como
"Terminal" en el menú), y **se actualizan solas** con las actualizaciones
normales del sistema (ver
[Actualizaciones de las herramientas](#actualizaciones-de-las-herramientas)). Cuando una orden empieza con `doas`, te pide **tu
contraseña** (la que elegiste al instalar); mientras la escribes no se ve
nada en la pantalla, es normal: escríbela y pulsa Enter.

Las herramientas hablan el idioma del sistema: español, inglés o
portugués de Brasil (con otro idioma, inglés). El informe del
Diagnóstico queda siempre en español, para que quien ayuda lo lea igual.

### Bienvenida: todo en una ventana

Al iniciar sesión (también en la sesión de prueba) se abre la **Bienvenida**, una ventana con botones para
todo lo que trae Lázaro: instalar (en la sesión de prueba), actualizar,
controladores, tienda de aplicaciones, aplicaciones de Flathub, nubes
(Google Drive, OneDrive y Dropbox), revisión del hardware, Liberar
espacio, Cuentas de usuario, Memorias USB, Copias de seguridad, Carpetas en red, Controlador NVIDIA (solo con tarjeta NVIDIA), Afinador, Kernel Lázaro, Diagnóstico y cómo pedir ayuda. Toma los colores,
letras e iconos del escritorio que hayas elegido. Si no quieres verla en
cada inicio, desmarca la casilla "Mostrar esta ventana al iniciar sesión";
siempre queda en el menú como **Bienvenida**. La página de **Inicio** deja a mano
solo lo más usado: el **Manual de Lázaro** y **Actualizar el sistema**
(en la sesión de prueba, **Instalar Lázaro** e **Idioma y teclado**); el
resto está en sus secciones.

| Con un escritorio claro | Con un escritorio oscuro |
|---|---|
| <img src="docs/imagenes/bienvenida-claro.png" alt="Bienvenida, sección Tu equipo, con colores claros"> | <img src="docs/imagenes/bienvenida-oscuro.png" alt="Bienvenida, sección Ayuda, con colores oscuros"> |

Cada botón solo aparece si sirve en tu equipo: por ejemplo, la tienda se
muestra cuando hay una tienda instalada. Si Discover quedó corriendo
escondido después de cerrarlo (pasa cuando espera algo de internet) y
ya no se abre desde el menú, el botón de la tienda lo cierra y abre uno
nuevo (salvo que se esté instalando algo).

**Agregar un botón** es crear un archivo de texto, sin tocar el programa.
Los de Lázaro están en `/usr/share/lazaro/bienvenida/funciones/` y los
tuyos van en `/etc/lazaro/bienvenida/funciones/`. Por ejemplo
`50-calculadora.conf`:

```ini
[Funcion]
Nombre=Calculadora
Descripcion=Abre la calculadora.
Seccion=Programas
Ejecutar=galculator
Icono=accessories-calculator
```

El archivo `LEEME` de esa carpeta explica todas las opciones, y
`lazaro-bienvenida --comprobar` avisa si algún archivo quedó mal escrito.

### Aplicaciones de Flathub

**Flathub** es una tienda gratuita con miles de programas que no vienen
en Alpine (OnlyOffice, Google Chrome, Brave, Spotify, Zoom...).
**Flatpak** es el sistema que los instala. Al instalar se pueden marcar
Flatpak, OnlyOffice y Brave; **Google Chrome** solo se instala desde la
Bienvenida, con el botón **Aplicaciones de Flathub** (sección
**Programas**). El mismo botón sirve
para activar Flathub o sumar OnlyOffice y Brave si no los marcaste.

**Brave Origin** es Brave sin Rewards, Wallet, VPN, Leo (la IA), News ni
telemetría, y conserva el bloqueo de anuncios. En Linux es gratis, pero
Brave no lo publica en un formato que sirva en Alpine (solo .deb, .rpm y
.zip para glibc, y no está en Flathub). Por eso Lázaro instala el Brave
de Flathub y le deja encendida su opción **Brave Origin** la primera vez
(un perfil de Brave que ya se usó no se toca). Para volver al Brave
normal: `brave://flags/#brave-origin` → **Disabled** y reiniciar Brave.

La ventana muestra el espacio libre del disco y deja marcar las que aún
no están instaladas. Al pulsar **Activar** (o **Instalar**, si Flathub
ya está activo) pide tu contraseña, instala Flatpak si falta, agrega
Flathub y descarga lo que marcaste, con una barra que dice qué está
bajando. Cada aplicación pesa varios cientos de MB. Si una descarga se
corta, se reintenta sola; si aun así falla, el aviso lo dice y basta
con pulsar el botón otra vez (lo ya descargado no se baja de nuevo).
Al terminar, cierra la sesión y vuelve a entrar para verlas en el menú.

<img src="docs/imagenes/flathub.png" alt="Ventana Aplicaciones de Flathub con las casillas de OnlyOffice, Google Chrome y Brave" width="480">

Con la terminal: `doas lazaro-flatpak --activar chrome` (también
`onlyoffice` y `brave`, o solo `--activar` para activar Flathub). En la
de **32 bits** no hay Flathub (no publica programas para 32 bits).

### Lázaro Nubes: Google Drive, OneDrive y Dropbox

**Lázaro Nubes** es una aplicación hecha por Julián para Lázaro que conecta tus
cuentas de **Google Drive**, **Microsoft OneDrive** y **Dropbox** y las
muestra como carpetas normales (en `~/Nubes`, y en la barra lateral del
explorador de archivos). También puede guardar una **copia que funciona
sin internet** (en `~/NubesSincronizadas`) y deja un **icono junto al
reloj** que avisa si todo está al día, si está sincronizando o si hay un
problema. La contraseña de tu cuenta se escribe en la página oficial de
cada servicio: la aplicación nunca la ve. Por dentro usa
[rclone](https://rclone.org), un programa muy conocido para copiar
archivos a la nube. Toma los colores (claros u
oscuros) y la letra del escritorio que uses, como la Bienvenida.

Se instala desde la Bienvenida con el botón **Lázaro Nubes: Google Drive,
OneDrive y Dropbox** (sección **Programas**). La primera vez pide tu contraseña de administrador y descarga
rclone y lo que necesita (unos 25 MB, **necesita internet**); después el
mismo botón, o **Lázaro Nubes** en el menú, la abre directamente. Si
una versión nueva de Lázaro trae una versión nueva de la aplicación, el
botón la pone al día sola. Funciona en la de 64 y en la de **32 bits**.

**Cada archivo dice cómo está.** Dentro de tus nubes, el explorador de
archivos pone un icono pequeño sobre cada archivo y cada carpeta:

| Icono | Qué quiere decir |
|---|---|
| Visto bueno verde | **Sincronizado:** está en este equipo y en la nube, iguales |
| Nube azul | **En la nube:** se descarga cuando lo abres, así que hace falta internet |
| Computador naranja | **En local:** solo está en este equipo, todavía no se ha subido |

<img src="docs/imagenes/nubes-iconos.png" alt="El explorador de archivos en una carpeta de Google Drive: cada archivo y cada carpeta lleva un visto bueno verde, una nube azul o un computador naranja" width="720">

El icono cambia solo a medida que los archivos suben o bajan. Si uno dice
**en local**, espera a que cambie antes de apagar el equipo o de desmontar
la nube. Funciona con el explorador de archivos de todos los escritorios
de Lázaro. En Plasma, Dolphin necesita un complemento pequeño: con la
Completa queda puesto al instalar, y a los demás equipos llega con
**Actualizar el sistema** a partir de la versión 0.3. Si no quieres los
iconos, haz clic derecho en el icono junto al reloj y desmarca **Íconos
en los archivos**.

La aplicación tiene su propio repositorio,
[lazaro-nubes](https://github.com/Entropio1984/lazaro-nubes): Lázaro no
guarda una copia aparte, sino que toma la última versión de allí cada vez
que se arma la ISO. Por eso viene dentro del USB en las dos ediciones (la
Completa también), y las mejoras que se hagan en ese repositorio llegan
solas con la siguiente ISO y con la siguiente actualización de las
herramientas de Lázaro.

<img src="docs/imagenes/nubes.png" alt="Ventana de Lázaro Nubes antes de instalar, con los botones Cerrar e Instalar" width="480">

Cada persona del equipo la instala con su usuario (queda en su carpeta
personal, con sus propias cuentas). Para quitarla:
`sh /usr/share/lazaro/nubes-rclone/instalar.sh --desinstalar` (no borra
tus archivos ni tus conexiones). Su manual completo está en
`/usr/share/lazaro/nubes-rclone/README.md`.

### Afinador: que el equipo responda mejor

El afinador revisa tu equipo (procesador, memoria, discos) y ajusta el
sistema para que vaya más suelto, sobre todo con poca memoria. **Al
instalar Lázaro ya queda aplicado lo recomendado para tu equipo**: no
tienes que hacer nada. Esta sección es para ver qué hizo, quitarlo o
cambiar la opción avanzada.

**Qué ajusta** (solo lo que le sirve a tu equipo):

| Ajuste | Para qué sirve |
|---|---|
| **Respuesta del escritorio** | El sistema atiende antes a las ventanas y al ratón aunque esté ocupado (por ejemplo, actualizando) |
| **Memoria** | Evita que el equipo se congele cuando se acaba la memoria por tener muchas pestañas abiertas |
| **Discos y pendrives** | Copiar un archivo grande a un pendrive no congela el escritorio |
| **Páginas gigantes** | Con 4 GB de memoria o menos, ahorra memoria |
| **Procesador** | En procesadores viejos, sube la velocidad en cuanto hay trabajo |

Además revisa que estén activas la memoria comprimida (zram) y las
mejoras de disco que deja puestas la configuración final.

**Paso a paso, con el menú:**

1. Abre el menú de aplicaciones y busca **Afinador** (está en
   Sistema o Configuración).
2. Arriba ves la lista de ajustes: ✔ quiere decir que ya está puesto,
   ○ que se puede poner y · que tu equipo no lo necesita.
3. Elige una opción y pulsa **Aceptar**:
   - **Aplicar lo recomendado**: pone los ajustes que le sirven a tu
     equipo.
   - **Quitar los ajustes**: deja todo como venía en Alpine.
   - **Protecciones del procesador (avanzado)**: ver más abajo.
   - **Kernel Lázaro (experimental)**: ver
     [Kernel Lázaro](#kernel-lázaro-experimental).
   - **Ver el informe del hardware**: muestra lo que encontró en tu
     equipo.
4. Te pide tu contraseña. Algunos ajustes se notan **después de
   reiniciar**.

**Paso a paso, con la terminal:**

```sh
lazaro-afinador --revisar          # qué ajustes hay y cuáles están puestos
lazaro-afinador --perfil           # informe del hardware del equipo
doas lazaro-afinador --aplicar     # poner lo recomendado
doas lazaro-afinador --deshacer    # quitarlo todo
```

**Protecciones del procesador (opción avanzada, apagada de fábrica).**
Los procesadores tienen fallos de diseño conocidos (con nombres como
Spectre y Meltdown) y el sistema los tapa con unas protecciones que lo
frenan un poco: en procesadores Intel Core de 2ª a 7ª generación (de
2011 a 2017, aproximadamente), entre un 5 % y un 15 %. Se pueden apagar
para ganar esa velocidad, **pero entonces una página web maliciosa podría
leer datos de otros programas, como contraseñas**. Hazlo solo en un
equipo que no se use para navegar, el banco o el correo. Se apaga desde
el Afinador o con `doas lazaro-afinador --mitigaciones si`, y se vuelve a
encender con `doas lazaro-afinador --mitigaciones no`. En ambos casos
hay que reiniciar. Si el cambio no se puede guardar en el arranque (GRUB),
el Afinador lo dice y las protecciones quedan como estaban.

**Si algo va peor después de un ajuste**, quítalos con **Quitar los
ajustes** (o `doas lazaro-afinador --deshacer`) y reinicia: el equipo
queda exactamente como venía. Ningún ajuste del afinador puede impedir
que el equipo arranque.

### Kernel Lázaro (experimental)

El **kernel** es la parte central del sistema, la que habla con el
hardware. Lázaro usa de fábrica el de Alpine. Si quieres, puedes cambiarlo
por el **kernel Lázaro**: es el mismo kernel de Alpine, con el mismo
código y las mismas actualizaciones de seguridad, pero:

- sin las piezas que solo usan los servidores y los centros de datos
  (redes especiales, discos de servidor) ni la información de
  depuración, así que pesa menos;
- con el escritorio más atento al ratón y al teclado aunque el equipo
  esté ocupado.

La mejora es pequeña y se nota más en equipos lentos. **El kernel de
Alpine se queda siempre instalado como respaldo.**

**Paso a paso:**

1. Conéctate a internet.
2. Abre el **Afinador** desde el menú y elige **Kernel Lázaro
   (experimental)**.
3. Pulsa **Instalar y probar** y escribe tu contraseña. Tarda unos
   minutos.
4. Pulsa **Reiniciar ahora**. Ese arranque es **de prueba**:
   - Si el equipo enciende bien, el kernel Lázaro queda como el de
     siempre. No tienes que hacer nada más.
   - Si se queda colgado o en negro, apágalo (mantén pulsado el botón de
     encendido) y vuelve a encenderlo: **arranca solo con el kernel de
     Alpine**, como antes.
5. Para ver en qué quedó, abre otra vez **Kernel Lázaro
   (experimental)**: dice si está en uso, esperando la prueba o si la
   prueba falló.

Las actualizaciones del kernel Lázaro llegan con las normales del
sistema (el aviso de actualizaciones), y después de cada una el primer
arranque vuelve a ser de prueba.

**Para volver al kernel de Alpine:** en el mismo lugar, pulsa **Volver al
kernel de Alpine** y reinicia. Si el equipo no llega al escritorio, en el
menú negro que aparece al encender, usa las flechas para elegir la línea
que termina en **lts** (es el kernel de Alpine; puede estar dentro de
**Advanced options**) y pulsa Enter.

**Con la terminal:**

```sh
lazaro-kernel --estado            # si está instalado y en qué quedó la prueba
doas lazaro-kernel --instalar     # instalar y preparar el arranque de prueba
doas lazaro-kernel --quitar       # volver al kernel de Alpine
```

### Actualizar el sistema

**Actualizar el sistema** (en el menú, en la Bienvenida o desde el aviso
de actualizaciones) abre una ventana con el mismo aspecto de la
Bienvenida. Pide tu contraseña, muestra en una línea lo que va haciendo y
al final dice si hay que reiniciar. En **Ver los detalles** está todo el
avance, por si hay que pedir ayuda. Si existe una versión nueva de Alpine,
antes de empezar pregunta si quieres pasar a ella o solo actualizar. Si el
cambio de versión falla a la mitad, la ventana no te pide reiniciar: te
dice que revises internet y vuelvas a intentar, porque reiniciar un
sistema a medio cambiar podría dejarlo sin arrancar.

Puedes cerrar la ventana mientras trabaja: la actualización sigue y la
ventana vuelve a aparecer cuando termina. No apagues el equipo mientras
tanto.

En Lázaro el botón hace tres cosas seguidas: busca en ese momento lo
último publicado en el repositorio de Lázaro, actualiza el sistema (Alpine
y Flatpak) y aplica las **mejoras de Lázaro** que le falten a tu equipo
(ver [Mejoras para equipos ya instalados](#mejoras-para-equipos-ya-instalados)).
Si aplicó alguna, al terminar la ventana las lista, por ejemplo: *Se
activó la tienda de programas*.

La ventana es solo la cara: el trabajo lo hace el mismo actualizador de
siempre (el de `desktop-postinstall.sh`). En un equipo instalado antes de
que existiera esta ventana, el botón de la Bienvenida ya la usa; el del
menú la usará cuando ese equipo se reinstale o se le vuelva a pasar el
script.

### Espejo más rápido

Los programas y las actualizaciones se descargan de un **espejo**: una
copia de Alpine en algún lugar del mundo. El de fábrica
(`dl-cdn.alpinelinux.org`) suele ir bien, pero con un wifi malo o desde
algunos países otro puede descargar bastante más rápido. **Espejo más
rápido** (en la Bienvenida, *Primeros pasos*) los prueba y usa el mejor:

1. Pulsa **Buscar el más rápido**. Tarda uno o dos minutos.
2. Sale la lista con el más rápido primero, ya elegido. Pulsa **Usar el
   elegido** y escribe tu contraseña.

Cómo elige: prueba cada espejo de la lista oficial dos veces con la
versión de Alpine que usa tu equipo (descarta los que no la tienen o
están atrasados) y, a los cinco que mejor responden, les mide la
velocidad bajando medio mega de cada uno, de a uno. Al cambiar solo
toca las líneas de Alpine de `/etc/apk/repositories`: la versión, el
repositorio de Lázaro y lo demás quedan igual. Si `apk update` falla
con el espejo nuevo, vuelve solo al anterior; la lista de antes queda en
`/etc/apk/repositories.lazaro-espejo-antes`.

Con la terminal:

```sh
lazaro-espejo --medir             # mide y muestra la lista, sin cambiar nada
doas lazaro-espejo --mejor        # mide y usa el más rápido
doas lazaro-espejo --aplicar https://dl-cdn.alpinelinux.org/alpine   # volver al de fábrica
```

### Liberar espacio

Lázaro suele vivir en discos chicos, y un disco lleno es un problema
serio: fallan las actualizaciones y a veces ni abre la pantalla de
inicio. **Liberar espacio** (en la Bienvenida, *Tu equipo*, y en el menú
de aplicaciones) muestra cuánto disco queda, con un semáforo (amarillo
pasado el 85 % y rojo pasado el 95 %), y limpia lo que sobra **sin tocar
tus documentos**:

<img src="docs/imagenes/espacio.png" alt="Ventana Liberar espacio: el disco del sistema en verde y cuatro casillas marcadas (papelera, miniaturas, caché de los navegadores y registros viejos) con lo que libera cada una" width="480">

- **Limpiar:** antes de borrar dice cuánto libera cada cosa. La papelera,
  las miniaturas de fotos y videos y la caché de los navegadores (solo
  con el navegador cerrado; marcadores, contraseñas e historial no se
  tocan) se limpian sin contraseña. Los componentes de Flatpak que ya no
  usa ningún programa, la caché de paquetes de Alpine (si está activada)
  y los registros viejos del sistema piden la contraseña. Los registros
  en uso y los que lee el Diagnóstico no se tocan. Lo que no tiene nada
  que limpiar no aparece.
- **Archivos grandes:** busca los 20 archivos más grandes de tu carpeta
  personal (sin las carpetas ocultas), con un botón para abrir la carpeta
  de cada uno. Esos no los borra Lázaro: los revisas tú.
- **Aviso de disco lleno:** al iniciar sesión, si el disco pasa del 90 %,
  un aviso ofrece abrir Liberar espacio. Sale una vez al día como mucho, y
  tiene un botón **No volver a avisar**.

Con la terminal:

```sh
lazaro-espacio --uso                  # cuánto disco queda
lazaro-espacio --revisar              # qué se puede limpiar y cuánto libera (en bytes)
lazaro-espacio --limpiar papelera miniaturas navegadores
lazaro-espacio --grandes              # los archivos más grandes de tu carpeta
```

Lo que limpia como administrador queda en `/var/log/lazaro-espacio.log`
(lo junta el Diagnóstico).

### Cuentas de usuario

Para que cada persona de la casa tenga su cuenta, sin terminal y en
cualquier escritorio (XFCE, MATE, LXQt, IceWM y Sway no traen una ventana
para esto). **Cuentas de usuario** está en la Bienvenida (*Tu equipo*) y
en el menú de aplicaciones:

<img src="docs/imagenes/usuarios.png" alt="Ventana Cuentas de usuario: dos cuentas, Ana (administradora, entra sola al encender) y Pedro (usuario estándar), cada una con los botones Contraseña, tipo de cuenta y Eliminar" width="480">

- **Crear cuenta:** nombre, nombre de usuario (lo sugiere solo, sin
  tildes), contraseña y si es **administrador** (puede instalar programas
  y cambiar el sistema) o **usuario estándar**. Queda igual que la cuenta
  que crea el instalador, con sus carpetas personales.
- **Contraseña:** la tuya la cambias escribiendo la actual, sin ser
  administrador. La de otra persona pide la contraseña de un
  administrador. Si la cuenta es de administrador, se puede usar también
  como contraseña de administración del sistema (*root*); entonces se
  pide la contraseña de administrador en lugar de la actual.
- **Tipo de cuenta:** hacer o dejar de ser administrador (quitarlo pide
  confirmación). El cambio se nota la próxima vez que esa persona entra a
  su sesión. Lázaro no deja que el equipo se quede sin ningún
  administrador.
- **Entrar sin contraseña al encender:** una sola cuenta (o ninguna)
  entra sola al encender, con cualquier pantalla de inicio. Es lo mismo
  que la casilla del instalador.
- **Eliminar:** guarda sus archivos en `/home/archivos-de-<usuario>` (para
  quien la elimina) o los borra. No se puede eliminar la cuenta propia, la
  que tiene la sesión abierta ni la del último administrador. También se
  borra su contraseña de **Carpetas en red** y sus carpetas compartidas
  dejan de compartirse: una cuenta nueva con el mismo nombre no hereda
  nada.

Las contraseñas nunca quedan escritas en ningún registro. Lo que se
cambia queda en `/var/log/lazaro-usuarios.log` (lo junta el Diagnóstico).
Si el único administrador olvidó su contraseña, esta herramienta no
puede ayudar (pide esa contraseña).

Con la terminal: `lazaro-usuarios --lista` muestra las cuentas.

### Memorias USB

Para dar formato a una memoria USB o tarjeta SD, o grabar una imagen ISO
(por ejemplo, la de Lázaro para instalarlo en otro equipo), sin terminal y
sin el riesgo de elegir por error el disco del equipo, como puede pasar en
GParted. **Memorias USB** está en la Bienvenida (*Tu equipo*) y en el menú
de aplicaciones:

<img src="docs/imagenes/usb.png" alt="Ventana Memorias USB: una memoria Kingston DataTraveler de 30,9 GB elegida, las pestañas Formatear y Grabar imagen, el nombre de la memoria y los tres formatos" width="480">

- **Solo memorias:** la lista muestra memorias USB y tarjetas SD con su
  marca, modelo y tamaño. Nunca los discos internos (SATA, NVMe, eMMC), ni
  lo que use el sistema (montado en `/`, `/home`, swap, LVM o cifrado), ni
  la memoria desde la que arrancó la sesión de prueba. Se pone al día sola
  al conectar o quitar una memoria.
- **Formatear:** un nombre y dónde la vas a usar: *Compatible con todo*
  (FAT32, archivos de hasta 4 GB), *Archivos grandes* (exFAT; la primera
  vez instala `exfatprogs`, hace falta internet) o *Solo para Linux*
  (ext4, queda tuya para guardar sin ser administrador).
- **Grabar imagen:** elige el `.iso` o `.img`. Avisa si no cabe, si está
  comprimida, si es de Windows (grabada así no arranca: hace falta otro
  programa, como Ventoy) o si no está hecha para arrancar desde USB. Si
  junto a la imagen está su `.sha256` (como en las descargas de Lázaro) o
  una lista `SHA256SUMS`, comprueba la descarga antes de grabar. Muestra
  el avance y la velocidad, se puede cancelar y al final **comprueba la
  memoria** leyéndola de nuevo: así descubre memorias dañadas o falsas
  (las que dicen tener más capacidad de la real).
- Antes de borrar pide confirmar con la marca y el tamaño de la memoria.
  Si está abierta, la cierra; si algo la está usando, no sigue.

Por seguridad, la parte de administrador vuelve a revisar todo y compara
la **huella** de la memoria (modelo, tamaño y número de serie): si
alguien la cambió por otra mientras se escribía la contraseña, no toca
nada. Lo que hace queda en `/var/log/lazaro-usb.log` (lo junta el
Diagnóstico).

Con la terminal: `lazaro-usb --discos` muestra las memorias que se pueden
usar.

### Copias de seguridad

Para guardar tus documentos y fotos en un disco externo, memoria USB o
tarjeta SD, y recuperarlos si el equipo se daña o borras algo sin querer.
Sin internet, sin cuentas en la nube y sin contraseña: trabaja con tus
propios permisos. **Copias de seguridad** está en la Bienvenida (*Tu
equipo*) y en el menú de aplicaciones:

<img src="docs/imagenes/respaldos.png" alt="Ventana Copias de seguridad: la última copia, el disco DISCO elegido, las pestañas Hacer copia y Restaurar, y las carpetas Documentos, Imágenes y Música marcadas" width="480">

- **El disco:** muestra los discos externos conectados donde puedes
  escribir, con su espacio libre. Nunca el disco del equipo ni uno de solo
  lectura. Arriba dice cuándo fue la última copia (y avisa si pasó más de
  un mes).
- **Hacer copia:** marca las carpetas (Escritorio, Documentos, Imágenes,
  Música, Vídeos; Descargas va sin marcar porque casi todo se puede volver
  a bajar) o agrega otra de tu carpeta personal. Se guardan en la carpeta
  `Respaldo-Lazaro-<equipo>-<usuario>` del disco, así varios equipos o
  personas pueden usar el mismo disco. La segunda vez solo copia lo nuevo
  o cambiado, y **nunca borra del disco** lo que borraste en el equipo
  (por si fue sin querer). No guarda la papelera, la caché ni archivos
  temporales.
- **Formatos de disco:** en FAT32, exFAT y NTFS se copia sin permisos ni
  enlaces (esos formatos no los tienen). Antes de empezar avisa qué no se
  va a poder guardar: en FAT32 los archivos de 4 GB o más, y en los
  formatos de Windows los nombres con letras como `:` o `?`. Si no cabe,
  dice cuánto espacio falta antes de copiar nada.
- **Restaurar:** encuentra las copias del disco (o elige la carpeta a
  mano), deja elegir qué carpetas traer y cómo: **Conservar mis archivos
  actuales** (recomendado: solo trae lo que falta) o **Reemplazar** con
  los de la copia (pide confirmar). Si en la carpeta personal no hay
  espacio para lo que se trae, lo dice antes de empezar.
- Barra de avance con el tiempo que falta y **Cancelar**: lo que alcanzó a
  copiarse queda, y la próxima vez sigue desde ahí. Al terminar escribe
  todo en el disco antes de decir que se puede desconectar.

<img src="docs/imagenes/respaldos-restaurar.png" alt="Pestaña Restaurar: la copia elegida, las carpetas Documentos e Imágenes y las opciones Conservar mis archivos actuales o Reemplazar" width="480">

Usa `rsync` (va en la ISO y en el paquete de las herramientas). Lo que
hace queda en `~/.cache/lazaro/respaldos.log` (lo junta el Diagnóstico).
Con la terminal: `lazaro-respaldos --destinos` muestra los discos,
`lazaro-respaldos --respaldar DISCO Documentos Imágenes` hace la copia y
`lazaro-respaldos --restaurar COPIA conservar` la trae de vuelta.

### Carpetas en red

Para compartir tus carpetas con los otros equipos de la casa u oficina, y
para abrir las que comparten ellos: un Windows, un Mac, otro Linux, un
celular Android o un disco de red (NAS). **Carpetas en red** está en la
Bienvenida (*Tu equipo*) y en el menú de aplicaciones. Tiene dos
pestañas.

**Compartir mis carpetas:**

<img src="docs/imagenes/red-compartir.png" alt="Pestaña Compartir mis carpetas: el interruptor encendido, la dirección para Windows y para Mac, Linux o Android con botones Copiar, y las carpetas Fotos (solo ver) y Música (sin contraseña) con su botón Quitar" width="480">

- **El interruptor** enciende Samba (el programa que comparte carpetas como
  lo hace Windows). La primera vez lo instala, desde el USB de la Completa si
  está conectado o desde internet, y pide una **contraseña de red**: la
  que escribirán los otros equipos junto con tu usuario (al menos 8
  caracteres). Sirve el USB de la Completa de la misma versión de Alpine,
  esté donde esté montado.
- **Varias cuentas en el mismo equipo:** si otra persona ya encendió
  Compartir, la ventana te pide tu propia contraseña de red al añadir tu
  primera carpeta (o con **Poner contraseña de red**).
- **La dirección** para escribir en el otro equipo: `\\192.168.1.30` en
  Windows, `smb://192.168.1.30/` en Mac, Linux o Android, con botones
  para copiarla. Windows además ve el equipo solo en *Red* (wsdd), y los
  Mac en el *Finder* (avahi).
- **Añadir carpeta:** cualquier carpeta dentro de tu carpeta personal (no
  la carpeta personal entera), con un nombre, **Solo ver** o **Ver y
  cambiar**. Con **Permitir entrar sin contraseña** la carpeta es siempre
  de solo ver (Windows 11 puede no aceptarlo: ahí, con la contraseña de
  red). **Quitar** la deja de compartir sin tocar sus archivos. Si una
  carpeta compartida se borra o se cambia por un enlace, la lista la
  marca con un aviso (y nadie puede entrar a ella).
- **Seguro por defecto:** solo atiende a la red de la casa (nunca a quien
  venga de internet), sin el protocolo viejo SMB1, cada persona solo
  entra a sus carpetas, y nunca comparte la carpeta personal entera. En
  redes públicas (café, aeropuerto), apaga el interruptor. Apagar no
  borra la lista: al encender, vuelven las mismas carpetas.
- Si alguien ya había cambiado a mano `/etc/samba/smb.conf`, Lázaro no
  lo toca y lo dice.

**Conectar a otro equipo:**

<img src="docs/imagenes/red.png" alt="Ventana Carpetas en red: la lista de equipos encontrados (PC-SALA con Windows, MacBook de Ana y Disco de la casa), cada uno con su botón Abrir, y abajo el cuadro para escribir la dirección de la carpeta" width="480">

- **Equipos que comparten carpetas:** busca en la red los equipos que se
  anuncian: los Windows (por WS-Discovery, como el explorador de Windows)
  y los Mac, Linux y discos de red (por mDNS). **Abrir** abre sus carpetas
  en el explorador de archivos del escritorio; si hace falta, el
  explorador pide el usuario y la contraseña de ese equipo.
- **Dirección de la carpeta:** si el equipo no aparece, escribe la
  dirección como la muestra Windows (`\\192.168.1.20\Fotos`), como
  `smb://192.168.1.20/Fotos` o solo la IP. Mejor por IP: Alpine no trae
  lo necesario para nombres como `pc-sala.local`, así que esos no se
  aceptan (la ventana lo explica y pide la IP).
- **La búsqueda** empieza al abrir esta pestaña, no antes.
- **Guardar en la barra lateral:** deja la carpeta a mano en el
  explorador de archivos (Thunar, Caja, Nautilus, PCManFM). En Plasma no
  aparece: en Dolphin se agrega desde su propio panel *Lugares*.
- **La primera vez** instala lo necesario para abrir carpetas de la red
  (`gvfs-smb`, o `kio-extras` en Plasma), desde el USB de la Completa si
  está conectado o desde internet, con tu contraseña. Si el explorador ya
  estaba abierto y no la abre, cierra la sesión y vuelve a entrar una vez.

Lo que hace queda en `/var/log/lazaro-red.log` (lo junta el Diagnóstico,
sin contraseñas). Con la terminal: `lazaro-red --estado` dice qué se
comparte, `lazaro-red --equipos` lista los equipos encontrados y
`lazaro-red --abrir 192.168.1.20` abre sus carpetas (si ya se instaló lo
necesario desde la ventana; si no, dice qué falta).

### Actualizaciones de las herramientas

Las herramientas de Lázaro (Afinador, Controladores, Diagnóstico y el
kernel Lázaro) llegan por el **repositorio de Lázaro**: un lugar en
internet, en GitHub, de donde el sistema baja paquetes, igual que lo hace
con los de Alpine. Así, cuando Lázaro mejora una herramienta o agrega una
nueva, tu equipo la recibe con el **aviso de actualizaciones** de
siempre. Todo lo que viene de ahí está **firmado** con la clave de
Lázaro: el sistema rechaza cualquier paquete que no tenga esa firma.

**Las mejoras de Lázaro llegan con cada versión, no con cada cambio.**
Las herramientas nuevas y las [mejoras para equipos ya
instalados](#mejoras-para-equipos-ya-instalados) se juntan y llegan a tu
equipo todas juntas cuando se publica una **versión numerada** de Lázaro
(0.2, 0.3...), después de probarlas. Mientras tanto tu equipo no cambia,
salvo por las actualizaciones normales de Alpine (programas, seguridad),
que siguen llegando como siempre. La única excepción es el **kernel
Lázaro** (si lo instalaste): cuando Alpine arregla un problema de
seguridad en su kernel, el kernel Lázaro se rehace con esos arreglos,
sin otros cambios.

Si instalaste con una ISO **en desarrollo** (la que se actualiza con cada
cambio), tu equipo ya trae herramientas más nuevas que la última versión
publicada: el repositorio no las cambia por las viejas y espera a la
próxima versión.

Vale para las dos versiones: la de 64 bits y la de
[32 bits](#lázaro-de-32-bits) (que recibe las mismas herramientas, sin el
kernel Lázaro).

**Equipos instalados con una ISO nueva:** no tienes que hacer nada. En el
primer arranque con internet el equipo se conecta solo al repositorio.

**Equipos que ya tenían Lázaro antes de esta novedad** (en 32 bits:
instalados antes del 15 de noviembre de 2026):
hay que conectarlo **una sola vez**:

1. Conéctate a internet.
2. Abre una **Terminal** (búscala como "Terminal" en el menú).
3. Copia esta línea entera, pégala en la terminal (clic derecho y
   **Pegar**, o Ctrl+Mayús+V) y pulsa Enter:

   ```sh
   wget -qO ~/lr https://github.com/Entropio1984/lazaro-linux/releases/download/repo-v3.24/lazaro-repositorio && doas sh ~/lr --activar
   ```

4. Escribe tu contraseña y pulsa Enter. Al terminar dice **Listo: las
   herramientas de Lázaro se actualizarán con las actualizaciones del
   sistema**. Desde ese momento el equipo tiene el **Afinador** (con sus
   ajustes recomendados ya aplicados) y las versiones nuevas de las otras
   herramientas.

Si dice que no pudo descargar, revisa la conexión y vuelve a pegar la
línea: se puede repetir sin problema.

### Mejoras para equipos ya instalados

Algunas mejoras no son un programa nuevo sino un cambio en el sistema:
activar un servicio, poner una tarea, corregir un archivo. Esas cosas se
hacen una sola vez, al instalar, así que antes solo las recibía quien
instalaba con una ISO nueva. Ahora llegan también a los equipos ya
instalados, como **arreglos**: pasos cortos y numerados que vienen dentro
del paquete firmado de las herramientas. Como el resto de las
herramientas, llegan cuando se publica una **versión numerada** de
Lázaro, todos los de esa versión juntos.

- **No hay que elegir nada.** Al pulsar **Actualizar el sistema** se
  aplican solos, en orden, los que a tu equipo le falten. Cada uno corre
  una sola vez. (Si actualizas de otra forma, se aplican al encender o en
  la revisión diaria.)
- **Al terminar, la ventana dice qué se arregló**, en una frase por
  mejora.
- **Solo reparaciones.** No cambian fondos, temas ni nada que hayas
  ajustado a tu gusto. Lo grande (el kernel Lázaro, los ajustes del
  Afinador) sigue siendo decisión tuya, desde su botón.
- Si un arreglo no puede aplicarse (por ejemplo, sin internet), se
  intenta de nuevo en la próxima actualización.
- Un equipo recién instalado ya trae todas las mejoras de su ISO: en él
  no corre ninguno.

Los que hay:

- **Tienda de programas** (001): en los equipos instalados antes del 11
  de noviembre de 2026 solo mostraba lo ya instalado.
- **Capturas en IceWM** (002): en los equipos con IceWM instalados antes
  del 16 de noviembre de 2026, instala el programa de capturas y hace que
  Imprimir Pantalla abra su ventana (Mayús+Imprimir una zona, Alt+Imprimir
  la ventana). Se nota al cerrar sesión y volver a entrar, o al reiniciar.
- **Botón "mostrar escritorio" en IceWM** (003): en los equipos con IceWM
  instalados antes del 16 de noviembre de 2026, le pone un icono que se
  ve en la barra oscura. También se nota al volver a entrar.
- **Orden de polkit** (004): en los equipos instalados antes del 18 de
  noviembre de 2026, polkit (el servicio que da permisos de administrador
  desde el escritorio, por ejemplo para montar un USB) arranca antes que
  la red. Antes, la red lo despertaba primero y su servicio quedaba como
  "fallido" aunque funcionaba. Se nota al reiniciar.
- **Reintentos de Flathub** (005): en los equipos donde OnlyOffice,
  Chrome o Brave todavía no terminaron de bajar, el reintento espera
  internet sin gastar intentos y, si Flathub no responde, vuelve a probar
  cada vez más espaciado en lugar de rendirse a los 20 minutos.
- **Editor de texto y "Abrir la carpeta"** (006): LXQt y Sway reciben
  un editor de texto, y los botones "Abrir la carpeta" (por ejemplo, el
  del Diagnóstico) funcionan en todos los escritorios.
- **Tienda sin cuelgues** (007): la lista de programas de la tienda ya
  no se queda esperando para siempre con una conexión lenta.
- **Capturas y salvapantallas en LXQt** (009): instala ScreenGrab para
  que la tecla Imprimir Pantalla saque capturas, y lo que pedía la
  ventana de ajustes de XScreenSaver. A quien nunca eligió un
  salvapantallas le deja la pantalla en negro (no gasta procesador).
- **Lista de la tienda al abrirla** (010): la lista de programas de la
  tienda se renueva cada vez que se abre la tienda, sin hacerla esperar.
- **Sway sin manchas** (011): en equipos sin aceleración 3D (por ejemplo,
  una máquina virtual), Sway usa su modo de dibujo simple y el menú ya
  no deja manchas. Con tarjeta de video Intel, AMD o NVIDIA (nouveau)
  sigue el modo normal.
- **Volumen de Sway** (012): cuando la barra de Sway es la sencilla
  (waybar: en los equipos instalados antes de Claudito Shell, o si
  Claudito no arranca), el clic en el icono de volumen abre una
  barrita con deslizador, como en los otros escritorios (clic derecho:
  el mezclador completo). Una barra que la persona cambió a su
  gusto no se toca.
- **Explorador de archivos en Sway** (013): instala Thunar, que se abre
  con Windows+E.
- **Polkit con GNOME y otras pantallas de inicio** (014) y **polkit
  cuando otro programa lo despierta** (017): el servicio de permisos ya
  no aparece como "fallido" al encender (con Alpine 3.25).
- **NVIDIA sin administrador** (015): el servicio de NVIDIA que mantiene
  lista la tarjeta deja de correr como administrador.
- **Cerrar sesión en Plasma** (016): vuelve la pantalla de inicio en
  lugar de quedar en negro (con Alpine 3.25).
- **NVIDIA con XFCE y MATE** (018): con el controlador oficial de NVIDIA
  y la pantalla de inicio LightDM el escritorio vuelve a arrancar con
  Alpine 3.25.
- **btop y NVIDIA** (019): btop muestra la tarjeta NVIDIA junto al
  procesador y la memoria.
- **Por qué volvió al controlador libre** (020): la ventana
  **Controlador NVIDIA** explica el motivo cuando el oficial no arrancó.

Para ver cuáles se aplicaron: `lazaro-arreglos --listar` en una terminal
(también sale en el informe del **Diagnóstico**). El detalle queda en
`/var/log/lazaro-arreglos.log`. Quien colabora con Lázaro tiene la guía
para escribir un arreglo en
[`live/usr/share/lazaro/arreglos/LEEME.md`](live/usr/share/lazaro/arreglos/LEEME.md).

**Con la terminal:**

```sh
doas lazaro-repositorio --sincronizar   # buscar ahora lo nuevo (lo hace solo cada día)
doas apk upgrade                        # instalarlo (lo mismo que el aviso de actualizaciones)
doas lazaro-repositorio --desactivar    # dejar de recibirlas (lo instalado se queda)
```

### Impresoras: agregar la impresora sin terminal

**Lázaro Impresoras** agrega la impresora en pocos clics, sin la página
de CUPS (`localhost:631`) ni la terminal. Está en la Bienvenida (botón
**Impresoras**, también en la página de Inicio) y en el menú de
aplicaciones como **Impresoras**.

<img src="docs/imagenes/impresoras-agregar.png" alt="Ventana Agregar impresora: una Epson L3250 encontrada por USB, botones de marcas y un buscador de modelos" width="480">

**Paso a paso:**

1. Conecta la impresora (cable USB, o a la misma red wifi que el equipo)
   y enciéndela.
2. Abre **Impresoras** y pulsa **Agregar impresora**. Lázaro busca solo
   las impresoras por USB y en la red; pulsa **Configurar esta
   impresora** junto a la tuya.
3. ¿No aparece? Pulsa su **marca** (HP, Epson, Brother, Canon...) y
   escribe el **modelo** como está en el frente de la impresora: no
   importan los espacios ni las mayúsculas (`L 3250`, `EcoTank L3250` y
   `l3250` encuentran lo mismo). Si tu marca no tiene botón, **Otra
   marca** muestra las demás. Después elige si está por cable USB o
   por wifi (con su dirección IP, si el router no deja encontrarla).
4. Antes de instalar, un **semáforo** dice qué esperar:
   - 🟢 **Totalmente compatible**: tiene controlador propio, o imprime
     sin controlador (las de red de 2015 en adelante, con IPP Everywhere,
     AirPrint o Mopria).
   - 🟡 **Compatible básica**: imprime con un controlador general
     (Gutenprint); puede que falten funciones avanzadas.
   - 🔴 **Requiere atención especial**: el fabricante solo tiene un
     controlador cerrado que no funciona en Lázaro (algunas HP que piden
     el "plugin" de HP). Si la impresora tiene wifi, conectarla a la red
     suele solucionarlo.
5. Pulsa **Instalar** y escribe tu contraseña (**una sola vez**). Lázaro
   instala CUPS y el controlador, enciende el servicio de impresión, le
   da a tu usuario permiso para manejar impresoras, crea la impresora
   con un nombre claro (por ejemplo "Epson L3250"), con papel **Carta**
   en América (A4 en Brasil, Argentina, España y el resto) y la deja
   como **predeterminada** si no había otra.
6. Pulsa **Imprimir página de prueba**. Si la hoja salió en blanco, con
   símbolos raros o no salió, pulsa **No salió bien**: Lázaro prueba
   solo con otro controlador, sin empezar de cero (en una impresora de
   red que imprime sin controlador, prueba con el de su marca).

**Mis impresoras** es la pantalla principal: muestra cada impresora y
qué está haciendo en palabras simples (*Lista*, *Sin papel*, *Apagada o
desconectada*, *En pausa*, *Imprimiendo*) y tiene un botón para cada
problema de todos los días: **Reanudar** (la impresora que "quedó en
pausa y ya no imprime nada"), **Cancelar trabajos** (trabajos
atascados), **Usar como predeterminada**, **Página de prueba** y
**Quitar**. **Opciones avanzadas** abre la configuración de impresión
completa (`system-config-printer`, que Lázaro instala junto con el
soporte de impresión) para quien la necesite; si no está, el botón no
aparece.

<img src="docs/imagenes/impresoras.png" alt="Mis impresoras: una Epson lista y predeterminada, y una HP en pausa con dos trabajos y el botón Reanudar" width="480">

**Sin internet:** si ya está todo instalado, no descarga nada. Si falta
algo, avisa cuántos MB va a bajar. En la sesión de prueba de **Lázaro
Completa** instala desde el USB (trae los controladores de todas las
marcas). En un equipo ya instalado también, con el USB de la Completa
0.3 o más nuevo conectado: va firmado con la llave oficial de Lázaro, la
misma del repositorio de Lázaro que ya tiene cada equipo. Un USB más
viejo no sirve (estaba firmado con una llave solo para la ISO, que el
instalador quita) y la herramienta pide internet.
Funciona igual en Lázaro de 32 y de 64 bits.

**La lista de modelos** (unas miles de impresoras) se arma al compilar
Lázaro con los modelos que traen los controladores de Alpine: hplip
(HP), epson-inkjet-printer-escpr (Epson), brlaser (Brother), splix
(Samsung, Xerox) y Gutenprint (Canon, Epson y muchas más). Llega a los
equipos ya instalados con el botón **Actualizar**, junto con la
herramienta.

Si algo falla, el informe del
[Diagnóstico](#diagnóstico-pedir-ayuda) incluye las impresoras
(`lpstat -t`), su controlador, lo que hizo esta herramienta
(`/var/log/lazaro-impresoras.log`) y los errores de CUPS.

**Con la terminal:**

```sh
lazaro-impresoras --detectar          # impresoras por USB y en la red
lazaro-impresoras --buscar "l3250"    # busca un modelo en la lista
lazaro-impresoras --lista             # impresoras configuradas y su estado
```

### Controladores: lo que le falta al hardware

Un **controlador** es lo que el sistema necesita para usar una pieza
(el wifi, la impresora, un lector de huellas). Lázaro revisa el equipo al
instalar y deja puesto lo que hace falta, así que normalmente no tienes
que hacer nada. Si después conectas algo que necesita un controlador,
aparece un **aviso** en la esquina de la pantalla.

**Paso a paso:**

1. Si aparece el aviso **"Falta algo para tu hardware"**, pulsa
   **Instalar**. Si no ves el aviso, abre el menú de aplicaciones y busca
   **Controladores**.
2. Se abre una lista con lo que le falta al equipo. Viene todo marcado;
   desmarca lo que no quieras.
3. Pulsa **Aceptar** y escribe tu contraseña. Lo que se descarga necesita
   internet.
4. Si alguno es el firmware de un wifi Intel viejo, primero aparece su
   **licencia**: léela y acéptala para poder instalarlo.
5. Cuando diga **Listo**, reinicia si la pieza todavía no funciona.

El aviso y las entradas **Controladores** y **Afinador** del menú usan
la ruta completa del programa (`/usr/local/sbin/...`), igual que la
Bienvenida: hay escritorios que no buscan programas en esa carpeta y,
sin la ruta, el aviso no salía y el menú no abría nada. Los equipos ya
instalados reciben el arreglo con la próxima versión de Lázaro.

Si dice **"No falta nada"**, el equipo ya tiene todo lo que Lázaro sabe
revisar. Si una pieza sigue sin funcionar, pide ayuda con el informe de
diagnóstico (abajo).

**Con la terminal:**

```sh
lazaro-controladores --revisar               # lista lo que falta
doas lazaro-controladores --instalar-alpine  # instala lo que falta de Alpine
```

### Diagnóstico: pedir ayuda

Si algo no funciona, el diagnóstico arma un informe con los datos del
equipo para que otra persona pueda ayudarte.

**Con un botón:** abre la **Bienvenida** (está en el menú), entra en
**Ayuda** y pulsa **Crear informe** junto a Diagnóstico. Una ventana
explica qué hace; pulsa **Crear el informe**, escribe tu contraseña si la
pide y al final otra ventana dice dónde quedó el archivo. Si en tu equipo
esas ventanas no pueden abrirse, el Diagnóstico se abre en una terminal y
hace lo mismo. Lo que haya fallado queda anotado en
`~/.cache/lazaro-diagnostico-ventana.log` (adjúntalo también al pedir
ayuda).

**Paso a paso, desde una terminal:**

1. Abre una terminal.
2. Escribe `lazaro-diagnostico` y pulsa Enter.
3. En el sistema instalado te pide tu contraseña; en la sesión de prueba
   no.
4. Espera: normalmente tarda menos de un minuto. Al final dice
   **Listo:** y el nombre del archivo.
5. El archivo queda en tu **carpeta personal** y se llama
   `lazaro-diagnostico-` con la fecha y la hora, por ejemplo
   `lazaro-diagnostico-20261103-142530.txt`. Ábrelo con doble clic si
   quieres ver qué tiene.
6. En la sesión de prueba esa carpeta se borra al apagar: copia el
   archivo a otro USB o envíalo antes.

**Qué trae:** primero, qué Lázaro tienes (versión, edición y el
**sello de compilación**: la fecha y el código exacto con que se armó tu
ISO, para saber si un arreglo ya te llegó); después, los datos del equipo y del procesador, la memoria y los
discos, el hardware (incluido lo que dice el afinador y lo que le falta
según Controladores), la red, el sonido, la pantalla y los errores del
arranque y de la instalación. No guarda contraseñas y solo tú puedes
leerlo. Antes de guardarlo tapa lo privado: claves de carpetas de red
(`password=`), la mitad de cada dirección MAC (la otra mitad dice la
marca de la tarjeta, que sí sirve), las direcciones IPv6 públicas y los
nombres de las redes wifi guardadas. Aun así, ábrelo antes de subirlo a un
sitio público.

**Para avisar de un problema**, abre un reporte en
[Issues](https://github.com/Entropio1984/lazaro-linux/issues) (necesitas
una cuenta de GitHub, que es gratis), cuenta qué pasa y adjunta el
informe. **Los reportes son públicos**: el informe ya tapa lo más
privado, pero trae registros del sistema y las direcciones de tu red de
casa (como 192.168.1.20). Ábrelo antes con un editor de texto y borra lo
que no quieras mostrar.

## Palabras que aparecen en esta guía

| Palabra | Qué es |
|---|---|
| **ISO** | El archivo que contiene todo el sistema, listo para grabar en un USB |
| **Sesión de prueba (live)** | Lázaro funcionando desde el USB, sin instalar nada |
| **BIOS / UEFI** | El programa que trae el equipo para encender. BIOS es el antiguo, UEFI el moderno; Lázaro funciona con los dos |
| **Escritorio** | El aspecto del sistema: la barra, el menú y las ventanas |
| **Terminal** | Una ventana donde se escriben órdenes con el teclado |
| **doas** | Se escribe delante de una orden para ejecutarla como administrador; pide tu contraseña |
| **Flatpak / Flathub** | Una forma de instalar programas, y la tienda gratuita donde están |
| **Firmware** | Pequeños programas que necesitan algunas piezas, como el wifi, para funcionar |
| **Alpine Linux** | El sistema liviano sobre el que está hecho Lázaro |
| **Kernel (núcleo)** | La parte central del sistema, la que habla con el hardware |
| **Controlador** | Lo que el sistema necesita para usar una pieza del equipo, como el wifi o la impresora |
| **Memoria (RAM)** | Donde el equipo guarda lo que está usando en ese momento; se borra al apagar |
| **zram** | Memoria comprimida: hace que la RAM rinda más, a cambio de un poco de procesador |
| **GRUB** | El menú que aparece al encender y arranca el sistema |

---

# Para quienes quieren colaborar

Esta parte es técnica: explica cómo está hecha la ISO, cómo compilarla y
cómo se prueba.

Lázaro es una ISO de Alpine Linux con sesión live (XFCE) e instalador
gráfico Calamares. Al instalar, se elige uno de los escritorios que
Alpine soporta oficialmente con `setup-desktop` y, al final, se ejecuta
`desktop-postinstall.sh` sin hacer preguntas. Ese script vive en su
propio repositorio,
[alpine-desktop-setup](https://github.com/Entropio1984/alpine-desktop-setup),
y se descarga al compilar la ISO. Lo mismo pasa con la aplicación
[Lázaro Nubes](https://github.com/Entropio1984/lazaro-nubes). Las dos ediciones se compilan,
prueban y publican solas en cada cambio de la rama principal.

## Cómo está armada

| Pieza | Dónde | Qué hace |
|---|---|---|
| Versión de Alpine y de Calamares | `config.env` | Un solo lugar para cambiar de versión |
| Origen de `desktop-postinstall.sh` | `config.env` (`POSTINSTALL_URL`) | Se descarga en cada compilación |
| Origen de Lázaro Nubes | `config.env` (`NUBES_REPO`, `NUBES_RAMA`) + `perfil/traer-nubes.sh` | Se descarga en cada compilación (ISO y paquete de herramientas) y queda en `/usr/share/lazaro/nubes-rclone` |
| Complemento de Dolphin para Lázaro Nubes | `paquetes/lazaro-nubes-dolphin/APKBUILD` | Dolphin no lee los iconos de estado que Lázaro Nubes pone sobre los archivos: necesita un complemento compilado. Va en el USB de la Completa (se instala con Plasma) y en el repositorio de Lázaro (arreglo `021-dolphin-nubes.sh`). A diferencia de la aplicación, sale de un commit fijo de lazaro-nubes con su suma, porque se compila junto a la llave que firma los paquetes: para ponerlo al día se cambia `_commit` |
| Calamares | `paquetes/calamares/APKBUILD` | Alpine no lo empaqueta, así que se compila |
| Perfil de la ISO | `perfil/mkimg.lazaro.sh` | Lo usa `mkimage.sh` de aports |
| Sesión live | `perfil/genapkovl-lazaro.sh` + `live/` | Usuario `lazaro`, inicio automático, Calamares |
| Revisión de tarjetas gráficas | `live/usr/sbin/lazaro-graficas` | Decide si cargar nouveau antes del escritorio |
| Afinador | `live/usr/sbin/lazaro-afinador` | Perfil del hardware (fijo y extraíble, nivel x86-64, discos, memoria) y ajustes reversibles: `preempt=full`, Multi-Gen LRU con `min_ttl_ms`, tope de escritura en `sysctl.d`, páginas gigantes y `schedutil`; servicio de arranque y menú "Afinador" |
| Kernel Lázaro | `kernel/` + `live/usr/sbin/lazaro-kernel` | `linux-lazaro`: el linux-lts de Alpine con `kernel/lazaro.fragment` (sin hardware de servidor ni depuración, expropiación completa). Se compila, prueba en QEMU y publica en el repositorio de Lázaro cada vez que Alpine saca un linux-lts nuevo. `lazaro-kernel` lo instala junto al de Alpine y hace un arranque de prueba (`grub-reboot`) que se confirma al terminar de encender |
| Repositorio de Lázaro | `repo/`, `paquetes/lazaro-herramientas/` + `live/usr/sbin/lazaro-repositorio` | `.github/workflows/lazaro-repositorio.yml` arma el paquete `lazaro-herramientas` en cada cambio de main (y el kernel cuando toca), los firma y los publica en la Release `repo-vX.Y` (índice `APKINDEX.tar.gz` para 64 bits; `APKINDEX-x86.tar.gz`, solo con `lazaro-herramientas`, que es `noarch`, para 32). Como una Release no tiene carpetas, `lazaro-repositorio` la copia cada día a `/var/lib/lazaro-repositorio` y apk la usa como repositorio local `@lazaro` (el kernel solo se baja si está instalado) |
| Controladores que faltan | `live/usr/sbin/lazaro-controladores` | Revisa el hardware e instala lo que le falta (al instalar, al arrancar, con aviso en la sesión y desde el menú) |
| Recomendación según el equipo | `live/usr/sbin/lazaro-recomendar` | Escritorio y programas preseleccionados en Calamares según memoria, gráfica y disco |
| Pasos de instalación | `live/usr/sbin/lazaro-instalar` | Usa `setup-disk` y `setup-desktop` de Alpine |
| Pantallas del instalador | `live/etc/calamares/modules/` | Escritorio, oficina, aplicaciones, disco, usuario |
| Pantalla de arranque | `live/usr/share/plymouth/themes/lazaro/` | El logo con el pulso (Plymouth) |
| Pruebas | `pruebas/qemu.sh` | Arranque live e instalación en QEMU, BIOS y UEFI |
| Comprobaciones dentro del sistema de prueba | `live/usr/share/lazaro/pruebas/` | Solo las usa la instalación desatendida |
| Compilación automática | `.github/workflows/lazaro-iso.yml` | Estable en cada cambio; edge solo los lunes y a mano |
| Versiones numeradas | `.github/workflows/lazaro-version.yml` + `ISO_VERSION` en `config.env` | Ver [Sacar una versión](#sacar-una-versión) |
| Claudito Shell al día | `.github/workflows/claudito-revisar.yml` | Cada martes mira si Claudito Shell Fusion cambió en GitLab. Si cambió, prepara el cambio (PR, rama `claudito-actualizar`) con la versión nueva y sus sumas, avisa si el botón de actualizaciones de Lázaro (`lazaro.patch`) ya no encaja y lanza las pruebas. Al fusionarlo, la barra nueva llega con la siguiente versión |
| Sello de compilación | `build.sh` → `/usr/share/lazaro/version.env` | Versión, edición, canal (`en-desarrollo`, `versión`, `prueba` o `local`), fecha, commit de la ISO, del script y de Lázaro Nubes; lo muestra `lazaro-diagnostico` |

### Qué pasa al instalar

1. Calamares pregunta idioma, zona horaria, teclado, escritorio,
   oficina, aplicaciones, disco y usuario.
2. Calamares particiona y monta el disco (ext4; partición EFI en UEFI).
3. `lazaro-instalar base`: `setup-disk` instala el sistema base, el kernel,
   el firmware del hardware detectado y GRUB (BIOS o UEFI, con la ruta de
   respaldo `EFI/boot/bootx64.efi` para firmwares viejos). En la Completa
   y la de 32 bits todo sale del repositorio de la ISO, aunque haya
   internet (traen todo el firmware); la Ligera usa también internet si
   hay, para el firmware que no trae.
4. Calamares crea el usuario (grupo `wheel`, con `doas`).
5. `lazaro-instalar escritorio`: `setup-desktop <escritorio>` (con
   "Sin escritorio" no se instala ninguno). Los escritorios que vienen en
   el USB (todos en la Completa) se instalan solo desde la ISO, aunque
   haya internet; si eso falla y hay conexión, se reintenta con internet.
   Si una descarga pasa 3 minutos sin avanzar (apk puede quedarse
   esperando para siempre a un servidor que dejó de responder), se corta
   y se reintenta, hasta 3 veces. Calamares le da 3 horas a este paso.
6. `lazaro-instalar ajustes`: idioma, teclado, zona horaria y
   `desktop-postinstall.sh` con las opciones elegidas (oficina,
   aplicaciones) y las premarcadas de su menú. Si no hay internet, el
   script queda programado para el primer arranque con red (servicio
   `lazaro-primer-arranque`). Ese día Controladores y el repositorio de
   Lázaro también despiertan al llegar internet: los tres esperan su turno
   en el mismo candado (`/run/lazaro-apk.lock`), porque apk no deja
   instalar a dos programas a la vez y el segundo fallaría. En la Completa el script, los controladores
   (`lazaro-controladores --instalar-alpine`) y el driver Broadcom usan
   solo el repositorio de la ISO, aunque haya internet (`completa_usb`);
   si algo falla desde el USB y hay conexión, ese paso se reintenta con
   internet. También el teclado de consola (`setup-keymap`, que instala
   `kbd-bkeymaps`) usa solo el USB, y Flathub queda puesto desde el
   `flathub.flatpakrepo` del USB (`flatpak_desde_usb`, con 60 segundos
   para bajar su descripción). Cada parte deja en
   `/var/log/lazaro-instalar.log` la hora en que empieza y termina
   (`[lazaro] Hora ...`), para saber cuál tarda. Al terminar, el sistema instalado queda con los repositorios
   de internet para las actualizaciones y, si hay conexión, baja la lista
   de programas de la tienda (el catálogo AppStream de Alpine, unos pocos
   MB, que no viene en ningún paquete) con `TIENDA_LIMITE` (180 s) como
   máximo: con una red lenta la tarea podía demorar la instalación hasta
   20 minutos (`timeout 600` para instalar `alpine-appstream-downloader`
   y otros 600 para bajar la lista). Si se corta, no queda la marca
   `/var/lib/swcatalog/.ultima-descarga` y la tarea de cada hora la baja
   en el equipo instalado; el registro dice `LAZARO-TIENDA-AL-INSTALAR
   lista|tiempo|fallo`. La tarea corre `alpine-appstream-downloader`
   (que usa `requests` sin tiempo límite y se quedaba esperando para
   siempre si el servidor dejaba de mandar datos) con 60 s por conexión y
   hasta 3 intentos; el arreglo `007-tienda-sin-cuelgues` lo lleva a los
   equipos ya instalados. Lo que nunca viene en el USB:
   esa lista, Google Chrome (botón de la Bienvenida) y el firmware que no
   se puede repartir (b43, Prism54, Intel 2100/2200), que se descarga con
   permiso. En 64 bits, `paso_firefox_idiomas` deja los paquetes de idioma
   de Firefox que `build.sh` baja de Mozilla (misma versión que el Firefox
   de la ISO; `/usr/share/lazaro/firefox-idiomas`) en
   `/etc/firefox/policies/policies.json`, con `intl.locale.requested`
   vacío para que Firefox use el idioma del sistema.
7. `lazaro-afinador --aplicar --raiz`: los ajustes recomendados para el
   hardware (bloque con marcas en `/etc/default/grub`,
   `/etc/sysctl.d/60-lazaro-afinador.conf` y el servicio
   `lazaro-afinador`, que aplica lo de `/sys` en cada arranque).

## Compilar

En cualquier Linux con Docker:

```sh
./build.sh
```

La ISO queda en `salida/`. La primera vez tarda bastante
porque compila Calamares; después lo toma de `cache/`.

Para probar la siguiente versión de Alpine sin tocar archivos:

```sh
ALPINE_BRANCH=edge ./build.sh
```

Para cambiarla de forma permanente, edita `ALPINE_BRANCH` en
`config.env`.

Para la ISO de 32 bits (se compila en un contenedor de Alpine i386; en un
equipo de 64 bits corre directamente, sin emulación):

```sh
ALPINE_ARCH=x86 ./build.sh
```

Para probar cambios de `desktop-postinstall.sh` antes de subirlos a su
repositorio, usa una copia local:

```sh
LAZARO_SCRIPT=../alpine-desktop-setup/desktop-postinstall.sh ./build.sh
```

Lo mismo con Lázaro Nubes (carpeta con una copia de su repositorio):

```sh
LAZARO_NUBES=../lazaro-nubes ./build.sh
```

## Probar

Solo en máquinas virtuales o en un equipo de sobra: el instalador borra
el disco que se elija.

```sh
./pruebas/qemu.sh live salida/lazaro-linux-0.3-3.25-x86_64.iso bios
./pruebas/qemu.sh instalar salida/lazaro-linux-0.3-3.25-x86_64.iso uefi xfce con-red
```

La ISO de 32 bits (`*-x86.iso`) se prueba sola en una máquina con
procesador de 32 bits y 2 GB de memoria, en modo BIOS. `poca` comprueba
que con 1 GB se abren IceWM y el instalador gráfico, `muypoca` que con
768 MB aparece el aviso del instalador en modo texto, y `MEM_32=1024`
instala con 1 GB:

```sh
./pruebas/qemu.sh live salida/lazaro-linux-0.3-3.25-x86.iso bios
./pruebas/qemu.sh poca salida/lazaro-linux-0.3-3.25-x86.iso bios
MEM_32=1024 ./pruebas/qemu.sh instalar salida/lazaro-linux-0.3-3.25-x86.iso bios icewm sin-red
```

Las capturas de pantalla y los registros quedan en
`pruebas/resultados/`.

### Pruebas automáticas

En cada cambio, GitHub compila la ISO y la prueba en máquinas virtuales
(QEMU) con la versión estable de Alpine. Los lunes, y al lanzarla a
mano, también con la siguiente (edge):

| Prueba | Arranque | Escritorio | Internet | Qué comprueba |
|---|---|---|---|---|
| Sesión live | BIOS | XFCE | Sí | El escritorio arranca en español, la Bienvenida y el instalador se abren, el instalador ve el disco, la revisión de gráficas corrió y el portapapeles compartido funciona. Después cambia a portugués como lo haría el botón Idioma y teclado: el escritorio y el instalador vuelven en portugués y con teclado brasileño. Luego cambia al inglés simulando un equipo lento (el escritorio tarda 90 segundos en volver): vuelve en inglés y no aparece el aviso del modo texto |
| Sesión live | UEFI | XFCE | Sí | Lo mismo, en un equipo UEFI |
| Sin escritorio | BIOS | (Xorg no arranca) | No | En la consola aparece el aviso del instalador en modo texto, la consola entra sola como `lazaro` y la live trae `dialog` |
| Instalación | BIOS | XFCE | No | Se instala solo desde la ISO y el sistema arranca con su pantalla de inicio y el pulso |
| Instalación | UEFI | XFCE | Sí | Además: Flathub queda listo, el botón Aplicaciones de Flathub de la Bienvenida funciona, y la pantalla de inicio recuerda la resolución que eligió el usuario |
| Instalación | UEFI | KDE Plasma | Sí | Lo mismo con Plasma |
| Instalación | BIOS | GNOME | Sí | Lo mismo con GNOME (reinicia una vez y mide la pantalla de inicio) |
| Instalación | BIOS | Sway | Sí | Su pantalla de inicio (gtkgreet) en el idioma elegido, se puede entrar, y arrancan la barra, el wifi, el agente de contraseñas y la lista de atajos. La Ligera no trae Claudito Shell en el USB: la barra es waybar hasta que Claudito llega por internet |
| Completa: instalación | BIOS | Sway | No | Claudito Shell sale del USB y su barra (qs) arranca en lugar de waybar |
| Instalación | UEFI | LXQt | Sí | La sesión queda en el idioma elegido |
| Instalación | BIOS | MATE | Sí | La pantalla de inicio recuerda la resolución y la sesión queda en el idioma elegido |
| Instalación | UEFI / BIOS | MATE, LXQt, XFCE Wayland | No | Se instalan solos desde la ISO y el sistema arranca con su pantalla de inicio |
| Instalación | BIOS | Sin escritorio | No | Arranca en modo texto, sin pantalla de inicio gráfica |
| 32 bits: sesión live | BIOS | IceWM | Sí | Lo mismo que la de 64 bits, en una máquina con procesador de 32 bits y 2 GB de memoria |
| 32 bits: 1 GB | BIOS | IceWM | No | Con 1 GB la sesión de prueba (IceWM) abre el instalador gráfico y ve el disco; muestra la memoria libre con el instalador abierto |
| 32 bits: poca memoria | BIOS | (no se carga) | No | Con 768 MB la live no carga el escritorio, muestra el aviso del instalador en modo texto y la consola entra sola como `lazaro` |
| 32 bits: instalación | BIOS | IceWM, sin escritorio | Sí / No | Se instalan y arrancan; NetSurf y Firefox salen del USB. Sin red, la configuración final también termina durante la instalación |
| 32 bits: IceWM | BIOS | IceWM | No | Se instala sin red con 1 GB de memoria y arranca con su barra, el escritorio de PCManFM, el indicador de red y el agente de permisos; Firefox queda con sus tres extensiones y ff2mpv conectado a mpv. Imprime la memoria usada en la sesión |

Las máquinas virtuales no tienen NVIDIA, así que las decisiones de la
revisión de gráficas se prueban aparte con `pruebas/graficas.sh`, que
simula 22 casos (el K53SV, PCs con tarjetas de cada generación, dos
NVIDIA, la elección forzada y el modo gráfico seguro). Lo mismo pasa con
la recomendación del instalador: `pruebas/recomendacion.sh` simula
equipos con distinta memoria, gráfica y disco. Y las reglas de
`lazaro-controladores` (impresoras, huellas, wifi viejo, firmware que
falta) las recorre `pruebas/controladores.sh` con equipos simulados; en
las instalaciones de QEMU, además, se simulan un lector de huellas y uno
de tarjetas para comprobar que se instalan desde el USB. El afinador
tiene su propia prueba, `pruebas/afinador.sh`, con un portátil viejo, un
equipo nuevo y uno sin escritorio simulados (qué ajustes elige y que
aplicar y deshacer dejen GRUB como estaba); en las instalaciones de QEMU
se comprueba además que el sistema arranca con `preempt=full` y con la
protección de memoria puesta. `pruebas/espejo.sh` prueba el Espejo más rápido con espejos de mentira
(que solo cambie las líneas de Alpine y que vuelva atrás si falla).
`pruebas/impresoras.sh` prueba Lázaro Impresoras sin impresoras de verdad (el
buscador de modelos, la detección por USB y por la red, la elección del
controlador y la parte de administrador con `lpadmin` y `apk` de
mentira); dentro de Alpine arma además la lista de modelos con los
controladores de verdad, en 64 y 32 bits.
`pruebas/firma-usb.sh` prueba la firma del USB: el instalador quita las
llaves que solo servían para la ISO y deja la oficial; `firmar-usb.py`
cambia solo la firma, deja el arranque y se niega sin la llave oficial
cuando hace falta; y (dentro de Alpine, con el `apk` de verdad) un
índice firmado así con una llave conocida deja instalar paquetes
firmados con otra.
`pruebas/traducciones.sh` revisa que las
traducciones de las herramientas estén completas y que los programas
las encuentren según el idioma.

### Traducir las herramientas

Los textos se escriben en español dentro de cada programa; las
traducciones están en `live/usr/share/lazaro/idiomas/` (`en.po`,
`pt_BR.po`), en el formato de siempre para traducir programas libres
(se pueden editar con Poedit o con cualquier editor de texto). Cómo
corregir una traducción o agregar un idioma: ver
[traducciones/LEEME.md](traducciones/LEEME.md).

### Repositorio de Lázaro: compilar y publicar

```sh
./kernel/compilar.sh       # kernel; en cualquier Linux con Docker; resultado en salida/kernel/
./repo/herramientas.sh     # paquete lazaro-herramientas; resultado en salida/herramientas/
./repo/indexar.sh CARPETA  # junta paquetes viejos y nuevos y firma el índice
```

Sin la variable `LAZARO_APK_KEY` se firma con una clave de prueba (sirve
para probar, no para publicar). En GitHub, la clave es el secreto
`LAZARO_APK_KEY`, y su mitad pública es `repo/lazaro.rsa.pub` (también va
escrita dentro de `lazaro-repositorio`, y `pruebas/kernel.sh` revisa que
sean iguales); la compilación se niega a firmar si no coinciden. Solo se
publica lo firmado con la clave oficial. Un paquete ya publicado nunca se
reemplaza por otro con el mismo nombre: cada cambio lleva un número de
versión nuevo (`git rev-list --count HEAD`, el "nivel").

La misma clave firma el índice del repositorio de la ISO (lo que queda
en el USB), en un paso aparte después de compilar:
`repo/firmar-usb.py salida/*.iso` cambia solo la firma del índice y deja
el arranque como estaba (con `xorriso`). Así la clave privada nunca entra
a `build.sh` ni a lo que este baja o instala. En GitHub lo hace con el
secreto, solo en `main` y al sacar versiones (`LAZARO_FIRMA_USB=oficial`;
sin el secreto, ahí falla). Con eso un equipo ya instalado, que tiene
`lazaro.rsa.pub`, acepta el USB para instalar programas sin internet.
Fuera de eso (PRs, compilaciones en casa), `build.sh` deja junto a la ISO
una llave de prueba de un solo uso (`llave-usb-prueba.rsa`), en la que
solo confía esa ISO, y `firmar-usb.py` firma con ella y la borra. Los
paquetes que compila `build.sh` (Calamares y otros) siguen firmados con
la llave de la caché: apk los acepta porque el índice firmado guarda su
suma. `pruebas/usb-iso.sh` revisa, con el apk de Alpine, que el USB se
acepte confiando solo en la llave que lo firmó.

**Cuándo se publica** (`.github/workflows/lazaro-repositorio.yml`):

| Cuándo | Qué hace |
| --- | --- |
| PR o cambio en main | Arma y prueba las herramientas (y en un PR el kernel, si cambió su receta). **No publica.** |
| Al sacar una versión | Al final de "Publicar la versión", `lazaro-iso.yml` lanza este flujo sobre la etiqueta `vX.Y`: publica las herramientas de esa versión (y el kernel si cambió `KERNEL_REV`). |
| Revisión diaria | Si Alpine sacó un `linux-lts` nuevo, rehace el kernel Lázaro con la receta (`kernel/`) de la **última versión publicada** y lo publica. Las herramientas no se tocan. |
| A mano sobre una etiqueta | Actions → **Repositorio Lázaro** → Run workflow, eligiendo `vX.Y` en lugar de main: vuelve a publicar esa versión (por si falló). |

Así las mejoras llegan a los equipos instalados solo con las versiones
(decisión de Julián, 16 de noviembre de 2026). Una ISO guarda su nivel en
`version.env` (`LAZARO_NIVEL`, lo calcula `build.sh`; hace falta la
historia completa de git); `lazaro-repositorio` no instala
`lazaro-herramientas` si el publicado tiene un nivel menor, para no
cambiar las herramientas de una ISO en desarrollo por otras más viejas
(ni siquiera lo descarga: el informe del Diagnóstico dice entonces que
llegan con la próxima versión).

Si cambias las herramientas, no hace falta tocar nada más: el workflow
arma el paquete solo y llega a los equipos con la próxima versión. Si un programa nuevo debe llegar a los equipos,
agrégalo en `repo/herramientas.sh` (y en `lazaro-instalar` para las
instalaciones nuevas). Para cambiar la configuración, edita `kernel/lazaro.fragment` y
sube `KERNEL_REV` en `kernel/version`. La prueba `pruebas/kernel.sh`
recorre el repositorio (al instalar, en un equipo viejo, sin internet y
al desactivarlo) y, del kernel, la instalación, el arranque de prueba (bien y mal), una
actualización y la vuelta al kernel de Alpine; `pruebas/kernel-arranque.sh`
arranca el kernel compilado en QEMU y lo compara con el de Alpine.

## Sacar una versión

Cada cambio en main se publica solo como **en-desarrollo** (se reemplaza
cada vez). Una **versión numerada** (0.2, 0.3... y 1.0 cuando esté lista
para cualquiera) es una foto fija de una compilación que ya funcionó en
equipos reales: tiene su propia Release en GitHub, que no se borra, y su
carpeta `Versiones/X.Y` en SourceForge con las dos ediciones.

La Completa de cada compilación de main también se copia en Google
Drive (carpeta **Lázaro Linux/Completa**), que a muchos les baja más
rápido. La copia la hace `.github/subir-drive.sh` con rclone, después de
SourceForge; si Drive falla, SourceForge y lo demás siguen igual. Solo
queda la última ISO (la anterior se borra antes de subir la nueva, así
alcanza con espacio para una) y la carpeta tiene siempre el mismo
enlace. La carpeta la crea rclone: no hay que crearla a mano desde la
web. Necesita el secreto `GDRIVE_TOKEN`: el permiso que da
`rclone authorize "drive" "eyJzY29wZSI6ImRyaXZlLmZpbGUifQ"` en un equipo
con navegador (ese texto raro pide el permiso más chico, `drive.file`:
rclone solo ve lo que él mismo subió, nunca el resto del Drive). Si
algún día deja de subir con `invalid_grant`, el permiso venció o se
quitó: repite ese comando y pega el resultado nuevo en el secreto.

1. Revisa que `ISO_VERSION` en `config.env` sea el número que quieres
   sacar y que la última compilación de main esté en verde.
2. En GitHub: pestaña **Actions** → **Sacar una versión** → **Run
   workflow** (rama main).
3. El flujo revisa que esa versión no exista y que ese main haya pasado
   las pruebas, crea la etiqueta `vX.Y` y lanza la compilación. En unas
   2 horas la versión aparece en
   [Releases](https://github.com/Entropio1984/lazaro-linux/releases), con
   la lista de cambios (los títulos de los PR) desde la versión anterior.
   Al final, la misma compilación publica las herramientas de esa versión
   en el repositorio de Lázaro: recién entonces las mejoras llegan a los
   equipos ya instalados (con **Actualizar el sistema**).
4. Después, en un PR, sube `ISO_VERSION` a la siguiente versión.

Los números: se sube el último (0.2 → 0.3) con cada versión, y se pasa a
1.0 cuando Lázaro esté listo para cualquiera. Al cambiar de versión de
Alpine conviene sacar una versión nueva.

## Versiones probadas

| Alpine | Calamares | Estado |
|---|---|---|
| v3.25 | 3.4.3 | Se prueba en QEMU con las pruebas de la tabla de arriba (desde la versión 0.2; la 0.1 era v3.24) |
| edge | 3.4.3 | Las mismas pruebas, los lunes y a mano, como aviso temprano (no bloquean) |

## Pendiente

- Cifrado de disco (desactivado por ahora).

## Agradecimientos

Lázaro se apoya en el trabajo de muchos proyectos libres. Los
principales:

- [Alpine Linux](https://alpinelinux.org): la base de todo el sistema.
- [Calamares](https://calamares.io): el instalador gráfico.
- [alpine-desktop-setup](https://github.com/Entropio1984/alpine-desktop-setup):
  el script que deja el escritorio listo (del mismo autor que Lázaro).
- [Claudito Shell Fusion](https://gitlab.com/linux-en-casa/claudito-shell-fusion),
  de Linux en Casa, y [Quickshell](https://quickshell.org): la barra de
  Sway.
- [rclone](https://rclone.org): lo que usa Lázaro Nubes para hablar con
  Google Drive, OneDrive y Dropbox.
- [Flathub](https://flathub.org), [mpv](https://mpv.io),
  [Pipe Viewer](https://github.com/trizen/pipe-viewer) y
  [yt-dlp](https://github.com/yt-dlp/yt-dlp): la tienda de aplicaciones y
  YouTube ligero.

## Licencia

Lázaro Linux es software libre: puedes usarlo, estudiarlo, compartirlo y
modificarlo según los términos de la
[Licencia Pública General de GNU, versión 3 o posterior](LICENSE)
(GPL-3.0-or-later), la misma que usa Calamares. Si redistribuyes una
versión modificada, debes compartir también su código con la misma
licencia.

Los programas que la ISO incluye o descarga (Alpine Linux, Calamares, el
firmware, los escritorios y las aplicaciones) conservan cada uno su
propia licencia.
