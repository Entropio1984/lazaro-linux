#!/bin/sh
# Pila de señales de objtool con musl (desde el kernel 7.x).
#
# objtool instala un manejador de señales con una pila alternativa del
# tamaño SIGSTKSZ. En musl SIGSTKSZ es una constante pequeña; en glibc,
# desde la 2.34, se calcula según el procesador. En procesadores con AMX
# (los Xeon de algunos equipos de GitHub Actions) el kernel pide una pila
# más grande y sigaltstack falla con ENOMEM: "init_signal_handler:
# sigaltstack failed: Out of memory" y la compilación se corta.
#
# Se cambia SIGSTKSZ por un valor de al menos 128 KiB. Lo corre el
# prepare() del APKBUILD (kernel/compilar.sh); sin el archivo (kernels
# anteriores) no hace nada.
#
#   sh kernel/objtool-pila.sh SRCDIR

set -eu
for f in "$1"/linux-*/tools/objtool/signal.c; do
	[ -f "$f" ] || continue
	grep -q 'LAZARO_PILA_SENAL' "$f" && continue
	echo "objtool-pila: antes del cambio"
	grep -n -i 'stack\|SIGSTKSZ\|sysconf\|alloc\|auxv' "$f" || true
	if grep -q 'amx' /proc/cpuinfo 2>/dev/null; then
		echo "objtool-pila: el procesador tiene AMX"
	fi
	sed -i -e 's/sysconf(_SC_SIGSTKSZ)/LAZARO_PILA_SENAL/g' \
		-e 's/\([^A-Z_]\)SIGSTKSZ\([^A-Z_]\)/\1LAZARO_PILA_SENAL\2/g' "$f"
	sed -i '1i #include <signal.h>\n#define LAZARO_PILA_SENAL ((size_t)SIGSTKSZ > 131072 ? (size_t)SIGSTKSZ : 131072)' "$f"
	echo "objtool-pila: $f"
	grep -n 'LAZARO_PILA_SENAL\|sigaltstack' "$f" || true
done
