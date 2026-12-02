# Debugging with XODK's tools

An nxdk program can be debugged on a console (or xemu) running [OXOS](https://github.com/kooscode/oxos) v0.6.0 or later, whose
kernel debugger answers gdb over the network or a serial port. `debug.mk` (included by nxdk's Makefile) gives an nxdk
program the targets [XODK](https://github.com/kooscode/xodk)'s tools use, so XODK's VS Code extension debugs it as it
does an XODK title: Launch (F5) and Attach with the program's source, breakpoints, stepping and variables.

## VS Code

1. Install XODK's VS Code extension and open the program's folder (the one with its Makefile).
2. No `bin/activate` needed: nxdk's Makefile puts its own tools on `PATH` (clang and lld must be on VS Code's `PATH`).
3. Pick the console in **XODK Consoles** (Run and Debug), then **Attach**, or F5 with an `"type": "xodk"` launch
   configuration (`"request": "launch"` builds, sends and starts the program, stopped for gdb).

The program goes to `E:\XODK-DEV\<folder name>` on the console. Sending it needs the console's network (its FTP server),
also when gdb talks to it over serial.

## The terminal

```sh
make debug XODK_CONSOLE=192.168.1.79      # debug build, sent and started, then gdb-multiarch attached
make deploy XODK_DEBUG=yes XODK_CONSOLE=...  # only send and start it, waiting for gdb
make XODK_DEBUG=yes                       # only build: DEBUG=y and main.elf, the symbols gdb reads
```

The settings are listed at the top of `debug.mk`. Over serial, run XODK's `xodk serial-bridge DEVICE --port 2159` and use
`XODK_CONSOLE=localhost:2159`.

## What it needs

- XODK's `xodk` tool to send the program: the VS Code extension's copy is found by itself, else an XODK SDK's `bin/` on
  `PATH`, or `XODK_TOOL`.
- GNU binutils' `nm` and `objcopy` with `pe-i386` (Linux distributions' binutils have it) for `main.elf`.
- `gdb-multiarch`.

## Notes

- `XODK_DEBUG=yes` is `DEBUG=y` (no optimisation) plus `main.elf`. Switching between debug and release builds rebuilds
  the program's objects (`.nxdk_build` records which they are); nxdk's libraries keep the kind they were built with.
- C++ names are MSVC-mangled (nxdk builds for the MSVC ABI), which gdb does not demangle: source breakpoints, stepping
  and variables work; breakpoints on a C++ function by its name may not.
