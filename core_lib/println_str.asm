;; println_str.asm
println_str:
    mov rsi, [rsp + 8]
    xor rdx, rdx
_count_loop:
    cmp byte [rsi + rdx], 0
    je _print
    inc rdx
    jmp _count_loop
_print:
    test rdx, rdx
    jz _newline
    mov rax, 1
    mov rdi, 1
    syscall
_newline:
    push 10
    mov rax, 1
    mov rdi, 1
    mov rsi, rsp
    mov rdx, 1
    syscall
    add rsp, 8
    ret