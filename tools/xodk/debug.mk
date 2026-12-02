# SPDX-License-Identifier: MIT

# SPDX-FileCopyrightText: 2026 kooscode

# Remote debugging of nxdk programs on a console running OXOS, whose kernel debugger (oxos_gdb) speaks gdb's remote
# protocol over the network or a serial port. These are the targets XODK's VS Code extension runs for a title, so it
# debugs an nxdk program as it does an XODK title (F5, Attach). Included by nxdk's Makefile; tools/xodk/README.md.
#
#   make XODK_DEBUG=yes            a debug build (DEBUG=y) and main.elf, the symbols gdb reads
#   make deploy                    sends $(OUTPUT_DIR) to the console and starts it, waiting for gdb
#   make debug                     a debug build, deployed, then gdb in this terminal attached to the console
#   make symbols                   main.elf alone
#   make print-sdk print-symbols   nxdk's folder and the symbol file's path, one line each (for the extension)
#
# Settings: XODK_CONSOLE (the debugger, HOST[:PORT], port 2159 by default), XODK_FTP (the console's FTP server,
# HOST[:PORT]; empty: found by broadcast), XODK_FTP_ACTIVE (active-mode FTP back to this address), XODK_DEPLOY_NAME (the
# title's folder on the console: this folder's name), XODK_DEPLOY_FOLDER (empty: the console's, else E:\XODK-DEV),
# XODK_GDB (gdb-multiarch), XODK_TOOL (XODK's xodk tool; found in an XODK SDK named by XODK, on PATH, or in the
# VS Code extension), XODK_NM and XODK_GNU_OBJCOPY (GNU binutils with pe-i386, for main.elf).

XODK_ELF = $(CURDIR)/main.elf
XODK_GNU_OBJCOPY ?= objcopy
XODK_NM ?= nm
XODK_CONSOLE := $(or $(strip $(XODK_CONSOLE)),oxos-gdb.local)
XODK_FTP ?=
XODK_FTP_ACTIVE ?=
XODK_CONSOLE_GDB = $(if $(findstring :,$(XODK_CONSOLE)),$(XODK_CONSOLE),$(XODK_CONSOLE):2159)
XODK_DEPLOY_NAME ?= $(notdir $(CURDIR))
XODK_DEPLOY_FOLDER ?=
XODK_DEPLOY_OPTIONS = --name '$(XODK_DEPLOY_NAME)' $(if $(strip $(XODK_DEPLOY_FOLDER)),--folder '$(strip $(XODK_DEPLOY_FOLDER))') \
    --console $(XODK_CONSOLE) $(if $(strip $(XODK_FTP)),--ftp $(strip $(XODK_FTP))) \
    $(if $(strip $(XODK_FTP_ACTIVE)),--active-address $(strip $(XODK_FTP_ACTIVE)))
XODK_GDB := $(or $(strip $(XODK_GDB)),gdb-multiarch)
# The xodk tool (a Python script): an XODK SDK's, the one on PATH, else the newest VS Code extension's own copy.
XODK_EXTENSION_TOOLS = $(foreach folder,.vscode .vscode-server .vscode-oss,$(wildcard $(HOME)/$(folder)/extensions/xodk.xodk-*/tool/xodk.py))
XODK_TOOL ?= $(firstword $(if $(XODK),$(wildcard $(XODK)/bin/xodk)) $(shell command -v xodk 2>/dev/null) \
    $(lastword $(sort $(XODK_EXTENSION_TOOLS))))

# A debug build makes main.elf too: main.exe's DWARF and symbols in an ELF file at the same addresses (the XBE is
# loaded where main.exe was linked, without relocations), which gdb reads without taking the program for a Windows
# one. The objcopy takes the '_' that 32-bit Windows puts before C names off again, so gdb finds main, not _main.
ifeq ($(XODK_DEBUG),yes)
all: $(XODK_ELF)
endif

$(XODK_ELF): main.exe
	@echo "[ ELF      ] $@"
	$(VE)$(XODK_NM) $< 2>/dev/null | awk '$$3 ~ /^_/ { print $$3, substr($$3, 2) }' | sort -u > $@.names
	$(VE)$(XODK_GNU_OBJCOPY) --redefine-syms=$@.names -O elf32-i386 $< $@ \
	    || { echo "main.elf needs GNU objcopy with pe-i386 and elf32-i386 (binutils); set XODK_GNU_OBJCOPY" >&2; rm -f $@; exit 1; }

# Objects built for the other kind of build (DEBUG=y or not) are rebuilt: a debug session on objects without DWARF has
# no source lines. .nxdk_build holds the kind the objects were last built for, from the first XODK_DEBUG=yes build on
# (a program never built that way has none); goals that build nothing leave it.
XODK_BUILD_KIND = $(if $(filter y,$(DEBUG)),debug,release)
XODK_BUILD_STAMP = $(CURDIR)/.nxdk_build
XODK_NON_BUILD_GOALS = clean distclean print-sdk print-symbols
ifneq ($(filter-out $(XODK_NON_BUILD_GOALS),$(or $(MAKECMDGOALS),all)),)
ifneq ($(filter yes,$(XODK_DEBUG))$(wildcard $(XODK_BUILD_STAMP)),)
ifneq ($(shell cat '$(XODK_BUILD_STAMP)' 2>/dev/null),$(XODK_BUILD_KIND))
$(shell echo $(XODK_BUILD_KIND) > '$(XODK_BUILD_STAMP)')
endif
$(OBJS): $(XODK_BUILD_STAMP)
endif
endif

.PHONY: symbols deploy debug print-sdk print-symbols xodk_tool xodk_clean
symbols: $(XODK_ELF)

# For scripts: nxdk's folder, and the symbol file's absolute path, one line each.
print-sdk:
	@echo $(NXDK_DIR)
print-symbols:
	@echo $(XODK_ELF)

xodk_tool:
	@test -n "$(strip $(XODK_TOOL))" \
	    || { echo "deploy needs XODK's xodk tool: install XODK's VS Code extension, put an XODK SDK's bin/ on PATH, or set XODK_TOOL" >&2; exit 1; }

deploy: all xodk_tool
	python3 -I $(XODK_TOOL) deploy '$(OUTPUT_DIR)' $(XODK_DEPLOY_OPTIONS)

# The terminal's debugger: always a debug build.
ifeq ($(XODK_DEBUG),yes)
debug: deploy
	$(XODK_GDB) -q -ex 'set confirm off' -ex 'target extended-remote $(XODK_CONSOLE_GDB)' $(XODK_ELF)
else
debug:
	$(VE)$(MAKE) --no-print-directory XODK_DEBUG=yes $@
endif

clean: xodk_clean
xodk_clean:
	$(VE)rm -f $(XODK_ELF) $(XODK_ELF).names $(XODK_BUILD_STAMP)
