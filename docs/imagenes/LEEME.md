# Imágenes del README

- `pulso.gif`: la animación de arranque (tema Plymouth de `live/usr/share/plymouth/themes/lazaro/`).
- `bienvenida-claro.png` y `bienvenida-oscuro.png`: la Bienvenida con un tema claro y uno oscuro.
- `flathub.png`: la ventana "Aplicaciones de Flathub" (`lazaro-flatpak --ventana`), donde se instala Google Chrome. Es una copia de la captura `flathub` del manual (flujo "Capturas del manual").
- `nubes.png`: la ventana del botón "Lázaro Nubes" (`lazaro-nubes --ventana`) antes de instalar. Es una copia de la captura `nubes` del manual (flujo "Capturas del manual").
- `nubes-iconos.png`: Thunar en una carpeta de Google Drive, con los iconos de estado de Lázaro Nubes sobre los archivos. Es la misma imagen que `nubes-iconos` del manual (`manual/imagenes/capturas/`). NO la renueva el flujo "Capturas del manual", porque hace falta una nube conectada: se sacó una vez en una pantalla virtual (Xvfb) de un contenedor Alpine, con una nube de prueba en el mismo equipo (`rclone serve webdav`). Para renovarla, reemplaza las dos a mano.
- `impresoras.png` y `impresoras-agregar.png`: Lázaro Impresoras ("Mis impresoras" y "Agregar impresora"). Se sacaron con datos de mentira (dos impresoras configuradas y una Epson por USB simulada) en una pantalla virtual (Xvfb) con el tema Adwaita: el flujo "Capturas del manual" fotografía la ventana de verdad (`impresoras` e `impresoras-agregar`), pero allí no hay impresoras.
- `nvidia.png` y `nvidia-vuelta.png`: la ventana Controlador NVIDIA (`lazaro-nvidia-ventana`) con una RTX 3060 de mentira (`LAZARO_NVIDIA_ESTADO`, los mismos datos que usa el flujo "Capturas del manual" para `nvidia` y `nvidia-vuelta`): lista para instalar desde el USB de la Completa, y después de que Lázaro volvió solo al libre. Se sacaron en una pantalla virtual (Xvfb) con `GDK_SCALE=2`.
- `espacio.png`, `usuarios.png`, `usb.png`, `respaldos.png`, `respaldos-restaurar.png`, `red.png` y `red-compartir.png`: las ventanas Liberar espacio, Cuentas de usuario, Memorias USB, Copias de seguridad (Hacer copia y Restaurar) y Carpetas en red (equipos de la red y Compartir mis carpetas). Son copias de las capturas del manual con el mismo nombre (flujo "Capturas del manual", que las saca con datos de mentira): el README no las renueva solo; para ponerlas al día, copia las nuevas de `manual/imagenes/capturas/`.
- `sway-claudito.png`: Sway con la barra Claudito Shell Fusion, una terminal y Mousepad. Es una copia de la captura `sway-claudito` del manual. Esta y `sway-claudito-menu`/`sway-claudito-atajos` NO las renueva el flujo "Capturas del manual" (ese recorre XFCE): se sacaron una vez con Sway sin pantalla (`WLR_BACKENDS=headless`, `grim`) en un contenedor Alpine con los paquetes `quickshell` y `lazaro-claudito`. Para renovarlas, reemplázalas a mano.

La captura grande de la Bienvenida que sale arriba en el README no está
aquí: es `manual/imagenes/capturas/bienvenida.png`, la misma del manual,
y se renueva sola cada vez que corre el flujo "Capturas del manual".
Para cambiar una de estas, reemplaza el archivo con el mismo nombre.
