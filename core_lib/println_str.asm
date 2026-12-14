;; println_str.asm
println_str:
    mov rsi, [rsp + 8]
    xor rdx, rdx
.count_loop:
    cmp byte [rsi + rdx], 0
    je .print
    inc rdx
    jmp .count_loop
.print:
    test rdx, rdx
    jz .newline
    mov rax, 1
    mov rdi, 1
    syscall
.newline:
    push 10
    mov rax, 1
    mov rdi, 1
    mov rsi, rsp
    mov rdx, 1
    syscall
    add rsp, 8
    ret