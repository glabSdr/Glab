;; println_int.asm
println_int:
    push rbx
    push r12
    mov rax, rdi
    lea r12, [num_buf + 20]
    mov byte [r12], 0
    xor ebx, ebx
    test rax, rax
    jns .positive
    neg rax
    mov ebx, 1
.positive:
    mov rcx, 10
.convert_loop:
    dec r12
    xor rdx, rdx
    div rcx
    add dl, '0'
    mov [r12], dl
    test rax, rax
    jnz .convert_loop
    test ebx, ebx
    jz .do_print
    dec r12
    mov byte [r12], '-'
.do_print:
    lea rdx, [num_buf + 20]
    sub rdx, r12
    mov rax, 1
    mov rdi, 1
    mov rsi, r12
    syscall
    mov rax, 1
    mov rdi, 1
    push 10
    mov rsi, rsp
    mov rdx, 1
    syscall
    add rsp, 8
    pop r12
    pop rbx
    ret