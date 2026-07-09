/*
 * Copyright (c) 2021, Nico Weber <thakis@chromium.org>
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

// In a specially-named text section so that the linker script can put it first in .text.
.section ".text.first"

// We expect that x0 contains a pointer to a flattened devicetree,
// which is also what the AArch64 Linux boot protocol requires.

.global start
.type start, @function
start:
    // Linux arm64 Image header. Hekate's L4T path reaches us through a
    // Linux-style bootloader stack, so keep the raw binary recognizable as an
    // arm64 Image while still branching into Serenity's existing entry code.
    b .Lserenity_start
    .long 0                         // code1
    .quad 0x80000                   // text_offset
    .quad 0x4000000                 // image_size (64 MiB reserved by the bootloader)
    .quad 0                         // flags
    .quad 0                         // res2
    .quad 0                         // res3
    .quad 0                         // res4
    .long 0x644d5241                // magic: "ARM\x64"
    .long 0                         // res5

.Lserenity_start:
    // Temporary Nintendo Switch first-entry visual probe.
    // Fill the expected Hekate simple-framebuffer at 0xc0400000 with opaque red
    // and halt. Remove this once we know the L4T path reaches Serenity code.
    mov x14, #0xc040
    lsl x14, x14, #16
    mov w15, #0x00ff
    movk w15, #0xffff, lsl #16
    mov x16, #0x003c
    lsl x16, x16, #16
    add x16, x16, x14
.Lswitch_framebuffer_probe_loop:
    str w15, [x14], #4
    cmp x14, x16
    b.lt .Lswitch_framebuffer_probe_loop
    b halt

    // Let only core 0 continue, put other cores to sleep.
    mrs x13, MPIDR_EL1
    and x13, x13, 0xff
    cbnz x13, halt

    // Set the stack pointer register to the location defined in the linker script.
    adrp x14, end_of_initial_stack
    add x14, x14, :lo12:end_of_initial_stack
    mov sp, x14

    // Clear BSS.
    adrp x14, start_of_bss
    add x14, x14, :lo12:start_of_bss
    adrp x15, end_of_bss
    add x15, x15, :lo12:end_of_bss
    cmp x14, x15
    b.ge .Lbss_clear_done
.Lbss_clear_loop:
    str xzr, [x14], #8
    cmp x14, x15
    b.lt .Lbss_clear_loop
.Lbss_clear_done:

    b pre_init

halt:
    msr daifset, #2
    wfi
    b halt
