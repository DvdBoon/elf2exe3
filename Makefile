# elf2exe3
#   make            host build (any C99 compiler), used by the tests
#   make amiga      68k AmigaOS build with m68k-amigaos-gcc
CC      ?= cc
CFLAGS  ?= -std=c99 -pedantic -Wall -Wextra -O2
AMIGA_PREFIX ?= m68k-amigaos-
# -noixemul links libnix; the default startup passes a broken argv.
AMIGA_CFLAGS ?= -std=c99 -pedantic -Wall -Wextra -O2 -m68000 -noixemul

SRC = src/main.c src/convert.c src/elf.c src/hobj.c src/hunk.c src/util.c \
      src/repack.c src/wosstart.c

elf2exe3: $(SRC) src/*.h
	$(CC) $(CFLAGS) -o $@ $(SRC)

amiga: $(SRC) src/*.h
	$(AMIGA_PREFIX)gcc $(AMIGA_CFLAGS) -s -o elf2exe3.68k $(SRC)

# Rebuilds the built-in startup after editing startup/wosstart.S (needs
# m68k-amigaos-gcc). The generated src/wosstart.c is committed.
startup:
	$(AMIGA_PREFIX)gcc -m68000 -c -o startup/wosstart.o startup/wosstart.S
	python3 tools/bin2c.py startup/wosstart.o src/wosstart.c

check: elf2exe3
	./elf2exe3 --map check.map $(ELF) check.exe
	python3 tests/verify.py $(ELF) check.exe check.map

clean:
	rm -f elf2exe3 elf2exe3.68k check.exe check.map

.PHONY: amiga check clean startup
