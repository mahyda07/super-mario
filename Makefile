all:
	nasm -f bin src/mario.asm -o MARIO.COM -i src/
clean:
	rm -f MARIO.COM
