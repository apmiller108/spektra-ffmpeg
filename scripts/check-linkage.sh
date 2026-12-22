#!/usr/bin/env bash
# Checks what a built binary links against, on the build host:
#   scripts/check-linkage.sh linux-x64|win32-x64|darwin-arm64|darwin-x64 <binary>
# Linux: libc and libm only. Windows: system DLLs only. macOS: libSystem only,
# with a minimum macOS of 13.0.
set -euo pipefail
PLATFORM=${1:?platform}; BIN=${2:?binary}
case $PLATFORM in
    linux-x64)
        libs=$(ldd "$BIN" | awk '{print $1}' | grep -vE '^(linux-vdso\.so\.1|/lib64/ld-linux-x86-64\.so\.2)$' | sort | tr '\n' ' ')
        echo "links: $libs"
        [ "$libs" = "libc.so.6 libm.so.6 " ] ;;
    win32-x64)
        dlls=$(x86_64-w64-mingw32-objdump -p "$BIN" | awk '/DLL Name:/ {print tolower($3)}' | sort -u | tr '\n' ' ')
        echo "imports: $dlls"
        for dll in $dlls; do
            case $dll in
                kernel32.dll|msvcrt.dll|user32.dll|advapi32.dll|bcrypt.dll|shell32.dll|ole32.dll|ws2_32.dll|api-ms-win-*) ;;
                *) echo "unexpected DLL: $dll" >&2; exit 1 ;;
            esac
        done ;;
    darwin-*)
        libs=$(otool -L "$BIN" | tail -n +2 | awk '{print $1}' | tr '\n' ' ')
        echo "links: $libs"
        minos=$(otool -l "$BIN" | awk '/LC_BUILD_VERSION/ {f=1} f && $1=="minos" {print $2; exit}')
        echo "minos: $minos"
        [ "$minos" = "13.0" ]
        for lib in $libs; do
            case $lib in /usr/lib/libSystem.B.dylib) ;; *) echo "unexpected library: $lib" >&2; exit 1 ;; esac
        done ;;
    *) echo "unknown platform $PLATFORM" >&2; exit 1 ;;
esac
