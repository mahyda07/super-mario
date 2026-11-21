#!/bin/sh
# Build MARIO.COM (Linux / Fedora). Use "./build.sh run" to also start DOSBox.
set -e
nasm -f bin -w+all -w+error src/main.asm -o MARIO.COM -I src/
echo "BUILD OK - MARIO.COM is $(wc -c < MARIO.COM) bytes"
if [ "$1" = "run" ]; then
    dosbox -conf dosbox-mario.conf
fi
