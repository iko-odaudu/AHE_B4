#!/bin/sh
set -eu
gcc -Wall -Wextra -Werror -std=c11 -DHOST -Itests -Isrc -fsyntax-only src/*.c
gcc -Wall -Wextra -Werror -std=c11 -DHOST -DCHECK -Isrc -fsanitize=undefined -O2 tests/sim.c src/game.c src/display.c -o check
./check
gcc -Wall -Wextra -Werror -std=c11 -DHOST -Isrc tests/devices.c src/io.c src/display.c -o devices
./devices
gcc -Wall -Wextra -Werror -std=c11 -DHOST -Itests -Isrc tests/integration.c src/game.c src/io.c src/display.c -o integration
./integration
