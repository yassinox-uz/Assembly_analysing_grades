# test_grades.asm - tests of analyse_grades, written entirely in assembly
#
# Build: gcc -x assembler grades.asm test_grades.asm -o test_grades.exe
# Run:   .\test_grades.exe      (exit code 0 = all tests passed)
#
# A test case is a 64-byte record:
#   +0  name (address of text)     +32 expected average
#   +8  address of the grades      +40 expected highest
#   +16 number of grades           +48 expected lowest
#   +24 expected status            +56 position of the bad grade (or -1)
# Error cases expect -1.0 three times: "out" must stay untouched.

        .intel_syntax noprefix

        .macro CASE name, grades, count, status, avg, high, low
        .quad   \name, \grades, \count, \status
        .double \avg, \high, \low
        .quad   -1
        .endm

# ---------------------------------------------------------------- constants
        .section .rdata, "dr"
        .balign 16
abs_mask:       .quad 0x7FFFFFFFFFFFFFFF, 0x7FFFFFFFFFFFFFFF
tolerance:      .double 1e-9
sentinel:       .double -1.0

fmt_pass:       .asciz "PASS  %s\n"
fmt_fail:       .asciz "FAIL  %s (status=%d)\n"
fmt_pass_pos:   .asciz "PASS  %s at position %d\n"
fmt_fail_pos:   .asciz "FAIL  %s at position %d (status=%d)\n"
fmt_total:      .asciz "\n%d tests, %d failed\n"

n_typical:      .asciz "typical list"
n_single:       .asciz "single grade"
n_decimal:      .asciz "decimal grades"
n_rising:       .asciz "rising order"
n_falling:      .asciz "falling order"
n_mixed:        .asciz "mixed order"
n_limits:       .asciz "limits 0 and 20 accepted"
n_empty:        .asciz "empty list rejected"
n_minus1:       .asciz "-1 rejected"
n_below:        .asciz "-0.001 rejected"
n_above:        .asciz "20.001 rejected"
n_21:           .asciz "21 rejected"
n_pinf:         .asciz "+infinity rejected"
n_ninf:         .asciz "-infinity rejected"
n_nan:          .asciz "NaN rejected"

g_typical:      .double 12, 8, 17, 15
g_single:       .double 14
g_decimal:      .double 10.5, 11.25, 19.75
g_rising:       .double 3, 9, 18
g_falling:      .double 18, 9, 3
g_mixed:        .double 9, 18, 3
g_limits:       .double 0, 20

# ---------------------------------------------------------------- test data
        .data
        .balign 8
cases:
        CASE n_typical, g_typical, 4, 0, 13.0, 17, 8
        CASE n_single,  g_single,  1, 0, 14, 14, 14
        CASE n_decimal, g_decimal, 3, 0, 13.833333333333334, 19.75, 10.5
        CASE n_rising,  g_rising,  3, 0, 10, 18, 3
        CASE n_falling, g_falling, 3, 0, 10, 18, 3
        CASE n_mixed,   g_mixed,   3, 0, 10, 18, 3
        CASE n_limits,  g_limits,  2, 0, 10, 20, 0
        CASE n_empty,   g_single,  0, 1, -1, -1, -1
cases_end:

# Each invalid value: name, then the raw 8 bytes of the double
bad_values:
        .quad   n_minus1
        .double -1.0
        .quad   n_below
        .double -0.001
        .quad   n_above
        .double 20.001
        .quad   n_21
        .double 21.0
        .quad   n_pinf, 0x7FF0000000000000
        .quad   n_ninf, 0xFFF0000000000000
        .quad   n_nan,  0x7FF8000000000000
bad_values_end:

bad_case:       CASE 0, bad_grades, 3, 2, -1, -1, -1
bad_grades:     .double 10, 10, 10

out:            .double 0, 0, 0
total:          .long 0
failed:         .long 0

# ---------------------------------------------------------------- code
        .text
        .globl  main

# run_case(rcx = address of a test record)
run_case:
        push    rbx                     # rbx must be preserved
        sub     rsp, 32                 # shadow space for calls
        mov     rbx, rcx
        inc     dword ptr [rip + total]

        # Arrange: fill "out" with -1.0
        movsd   xmm0, [rip + sentinel]
        movsd   [rip + out], xmm0
        movsd   [rip + out + 8], xmm0
        movsd   [rip + out + 16], xmm0

        # Act
        mov     rcx, [rbx + 8]
        mov     rdx, [rbx + 16]
        lea     r8, [rip + out]
        call    analyse_grades

        # Assert 1: status
        cmp     eax, [rbx + 24]
        jne     case_failed

        # Assert 2: |out[i] - expected[i]| <= tolerance, for i = 0, 1, 2
        xor     ecx, ecx
        lea     rdx, [rip + out]
compare_next:
        movsd   xmm0, [rdx + rcx*8]
        subsd   xmm0, [rbx + 32 + rcx*8]
        andpd   xmm0, [rip + abs_mask]  # absolute value
        ucomisd xmm0, [rip + tolerance]
        jp      case_failed             # NaN result
        ja      case_failed             # too far from expected
        inc     ecx
        cmp     ecx, 3
        jb      compare_next

        # Report success
        mov     rdx, [rbx]
        mov     r8, [rbx + 56]
        lea     rcx, [rip + fmt_pass]
        cmp     r8, 0
        jl      print_result
        lea     rcx, [rip + fmt_pass_pos]
        jmp     print_result

case_failed:
        inc     dword ptr [rip + failed]
        mov     rdx, [rbx]
        mov     r8d, eax                # printf(fmt, name, status)
        lea     rcx, [rip + fmt_fail]
        cmp     qword ptr [rbx + 56], 0
        jl      print_result
        mov     r9d, eax                # printf(fmt, name, position, status)
        mov     r8, [rbx + 56]
        lea     rcx, [rip + fmt_fail_pos]

print_result:
        call    printf
        add     rsp, 32
        pop     rbx
        ret

main:
        push    rbx
        push    rsi
        push    rdi
        sub     rsp, 32                 # stack is now 16-byte aligned

        # Part 1: the fixed cases
        lea     rbx, [rip + cases]
fixed_next:
        mov     rcx, rbx
        call    run_case
        add     rbx, 64
        lea     rax, [rip + cases_end]
        cmp     rbx, rax
        jb      fixed_next

        # Part 2: every bad value at every position (7 x 3 = 21 tests)
        lea     rbx, [rip + bad_values] # rbx = current bad value
bad_next_value:
        xor     esi, esi                # rsi = position 0..2
bad_next_position:
        lea     rdi, [rip + bad_grades]
        mov     rax, 0x4024000000000000 # 10.0
        mov     [rdi], rax
        mov     [rdi + 8], rax
        mov     [rdi + 16], rax
        mov     rax, [rbx + 8]          # plant the bad value
        mov     [rdi + rsi*8], rax

        lea     rcx, [rip + bad_case]
        mov     rax, [rbx]
        mov     [rcx], rax              # name
        mov     [rcx + 56], rsi         # position
        call    run_case

        inc     esi
        cmp     esi, 3
        jb      bad_next_position
        add     rbx, 16
        lea     rax, [rip + bad_values_end]
        cmp     rbx, rax
        jb      bad_next_value

        # Summary and exit code
        lea     rcx, [rip + fmt_total]
        mov     edx, [rip + total]
        mov     r8d, [rip + failed]
        call    printf

        xor     eax, eax
        cmp     dword ptr [rip + failed], 0
        setne   al                      # exit code 1 if any failure
        add     rsp, 32
        pop     rdi
        pop     rsi
        pop     rbx
        ret
