CC ?= cc
CFLAGS ?= -O2 -Wall -Wextra -Wpedantic -std=c17
PREFIX ?= $(HOME)/.local

.PHONY: all install clean
all: theme

theme: theme.c
	$(CC) $(CFLAGS) $< -o $@

install: theme
	install -Dm755 theme $(DESTDIR)$(PREFIX)/bin/theme

clean:
	rm -f theme
