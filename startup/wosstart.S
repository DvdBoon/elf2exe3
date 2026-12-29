| elf2exe3 68k startup for WarpOS programs (docs/spec.md section 8)
|
| Assemble: m68k-amigaos-gcc -m68000 -c -o wosstart.o wosstart.S
|
| The constants are preprocessor macros and the labels start with .L, so
| the object exports __ppc_stacksize and nothing else.
|
| Runs the PPC program with the Elf2Exe2 register contract:
|   r3 (d0) = DOS argument line, newline at the end, no program name
|   r4 (d1) = PowerPCBase
|   r5 (a0) = WBStartup message, or 0 from the CLI
|   r6 (a1) = length of the argument line
|   r2 (a4) = _LinkerDB (page table + 0x8000, set by elf2exe3)
| and returns the PPC r3 (PP_Regs[0]) as the exit code.
| On a Workbench start the program gets NIL: as input and output, so
| stdio works, and an empty argument line ("\n").
| Everything lives on the stack, so the program can be made resident.

        .extern  _LinkerDB
        .extern  __ppc_startup
        .globl   __ppc_stacksize

#define _LVOForbid       -132
#define _LVOFindTask     -294
#define _LVOGetMsg       -372
#define _LVOReplyMsg     -378
#define _LVOWaitPort     -384
#define _LVOCloseLibrary -414
#define _LVOOpenLibrary  -552
#define _LVOOpen         -30
#define _LVOClose        -36
#define _LVOWrite        -48
#define _LVOOutput       -60
#define _LVOSelectInput  -294
#define _LVOSelectOutput -300
#define _LVORunPPC       -30

#define MODE_NEWFILE     1006
#define pr_MsgPort       92
#define pr_CLI           172

#define PP_CODE          0
#define PP_STACKSIZE     16
#define PP_REGS          20
#define PP_SIZE          144

        .text

.Lstart:
        movem.l %d2-%d7/%a2-%a6,-(%sp)
        move.l  %a0,%a2                 | argument line
        move.l  %d0,%d2                 | its length
        moveq   #20,%d7                 | exit code if anything fails
        moveq   #0,%d3                  | WBStartup message
        moveq   #0,%d4                  | DOSBase (Workbench start only)
        moveq   #0,%d5                  | NIL: handle
        move.l  4.w,%a6

        sub.l   %a1,%a1
        jsr     _LVOFindTask(%a6)
        move.l  %d0,%a3
        tst.l   pr_CLI(%a3)
        jbne    .Lcli
        lea     pr_MsgPort(%a3),%a0
        jsr     _LVOWaitPort(%a6)
        lea     pr_MsgPort(%a3),%a0
        jsr     _LVOGetMsg(%a6)
        move.l  %d0,%d3

        lea     .Ldosname(%pc),%a1      | NIL: as input and output
        moveq   #36,%d0
        jsr     _LVOOpenLibrary(%a6)
        move.l  %d0,%d4
        jbeq    .Lwbargs
        move.l  %d0,%a6
        lea     .Lnilname(%pc),%a0
        move.l  %a0,%d1
        move.l  #MODE_NEWFILE,%d2
        jsr     _LVOOpen(%a6)
        move.l  %d0,%d5
        jbeq    .Lwbargs
        move.l  %d5,%d1
        jsr     _LVOSelectInput(%a6)
        move.l  %d0,%d6                 | old input
        move.l  %d5,%d1
        jsr     _LVOSelectOutput(%a6)
        move.l  %d0,%a4                 | old output
.Lwbargs:
        move.l  4.w,%a6
        lea     .Lemptyline(%pc),%a2    | no arguments from Workbench
        moveq   #1,%d2
.Lcli:
        lea     .Lppcname(%pc),%a1
        moveq   #14,%d0
        jsr     _LVOOpenLibrary(%a6)
        move.l  %d0,%a5
        tst.l   %d0
        jbne    .Lrun

        tst.l   %d3                     | no powerpc.library
        jbne    .Ldone                  | nowhere to print from Workbench
        lea     .Ldosname(%pc),%a1
        moveq   #0,%d0
        jsr     _LVOOpenLibrary(%a6)
        tst.l   %d0
        jbeq    .Ldone
        move.l  %d0,%a6
        jsr     _LVOOutput(%a6)
        move.l  %d0,%d1
        jbeq    .Lclosedos
        lea     .Lerrmsg(%pc),%a0
        move.l  %a0,%d2
        moveq   #.Lerrend-.Lerrmsg,%d3
        jsr     _LVOWrite(%a6)
        moveq   #0,%d3
.Lclosedos:
        move.l  %a6,%a1
        move.l  4.w,%a6
        jsr     _LVOCloseLibrary(%a6)
        jbra    .Ldone

.Lrun:
        lea     -PP_SIZE(%sp),%sp
        move.l  %sp,%a0
        moveq   #PP_SIZE/4-1,%d0
.Lclear: clr.l   (%a0)+
        dbf     %d0,.Lclear
        move.l  #__ppc_startup,PP_CODE(%sp)
        move.l  __ppc_stacksize(%pc),PP_STACKSIZE(%sp)
        move.l  %a2,PP_REGS+0*4(%sp)    | d0 -> r3
        move.l  %a5,PP_REGS+1*4(%sp)    | d1 -> r4
        move.l  %d3,PP_REGS+8*4(%sp)    | a0 -> r5
        move.l  %d2,PP_REGS+9*4(%sp)    | a1 -> r6
        move.l  #_LinkerDB,PP_REGS+12*4(%sp) | a4 -> r2
        move.l  %sp,%a0
        move.l  %a5,%a6
        jsr     _LVORunPPC(%a6)
        tst.l   %d0                     | PPERR_SUCCESS?
        jbne    .Lfailed
        move.l  PP_REGS(%sp),%d7
.Lfailed:
        lea     PP_SIZE(%sp),%sp
        move.l  %a5,%a1
        move.l  4.w,%a6
        jsr     _LVOCloseLibrary(%a6)

.Ldone:
        tst.l   %d5                     | restore and close NIL:
        jbeq    .Lnonil
        move.l  %d4,%a6
        move.l  %d6,%d1
        jsr     _LVOSelectInput(%a6)
        move.l  %a4,%d1
        jsr     _LVOSelectOutput(%a6)
        move.l  %d5,%d1
        jsr     _LVOClose(%a6)
.Lnonil:
        tst.l   %d4
        jbeq    .Lnodos
        move.l  %d4,%a1
        move.l  4.w,%a6
        jsr     _LVOCloseLibrary(%a6)
.Lnodos:
        tst.l   %d3
        jbeq    .Lexit
        move.l  4.w,%a6
        jsr     _LVOForbid(%a6)         | reply after we can no longer run
        move.l  %d3,%a1
        jsr     _LVOReplyMsg(%a6)
.Lexit:
        move.l  %d7,%d0
        movem.l (%sp)+,%d2-%d7/%a2-%a6
        rts

        .balignw 4,0x4e71               | pad with nop
__ppc_stacksize:
        .long   0                       | PP_StackSize, set by elf2exe3 --stack

.Lppcname:   .ascii  "powerpc.library\0"
.Ldosname:   .ascii  "dos.library\0"
.Lnilname:   .ascii  "NIL:\0"
.Lemptyline: .ascii  "\n\0"
.Lerrmsg:    .ascii  "This program needs powerpc.library (WarpOS)\n"
.Lerrend:
        .even
