str.new:
    mov     edi, VEC_BYTE
    jmp     vec.new

str.with_capacity:
    mov     rsi, rdi
    mov     edi, VEC_BYTE
    jmp     vec.with_capacity

str.len:        jmp vec.len
str.push:       jmp vec.push
str.pop:        jmp vec.pop
str.get:        jmp vec.get
str.set:        jmp vec.set
str.rm:         jmp vec.rm
str.as_ptr:     jmp vec.as_ptr
str.free:       jmp vec.free


str.push_str:
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     rbx, rdi
    mov     r12, rsi
    mov     r13, rdx
    xor     r14d, r14d
.loop:
    cmp     r14, r13
    jae     .ok
    mov     rdi, rbx
    movzx   esi, byte [r12 + r14]
    call    vec.push
    test    rax, rax
    jz      .rollback
    inc     r14
    jmp     .loop
.ok:
    mov     eax, 1
    jmp     .out
.rollback:
    test    r14, r14
    jz      .fail
    mov     rdi, rbx
    call    vec.pop
    dec     r14
    jmp     .rollback
.fail:
    xor     eax, eax
.out:
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

str.append:
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     rbx, rdi
    mov     r12, rsi
    mov     rdi, rsi
    call    vec.len
    mov     r13, rax
    xor     r14d, r14d
.loop:
    cmp     r14, r13
    jae     .ok
    mov     rdi, r12
    mov     rsi, r14
    call    vec.get
    mov     rdi, rbx
    mov     rsi, rax
    call    vec.push
    test    rax, rax
    jz      .rollback
    inc     r14
    jmp     .loop
.ok:
    mov     eax, 1
    jmp     .out
.rollback:
    test    r14, r14
    jz      .fail
    mov     rdi, rbx
    call    vec.pop
    dec     r14
    jmp     .rollback
.fail:
    xor     eax, eax
.out:
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

str.from:
    push    rbx
    push    r12
    push    r13
    mov     r12, rdi
    mov     r13, rsi
    mov     edi, VEC_BYTE
    call    vec.with_capacity
    test    rax, rax
    jz      .out
    mov     rbx, rax
    mov     rdi, rax
    mov     rsi, r12
    mov     rdx, r13
    call    str.push_str
    test    rax, rax
    jz      .fail
    mov     rax, rbx
.out:
    pop     r13
    pop     r12
    pop     rbx
    ret
.fail:
    mov     rdi, rbx
    call    vec.free
    xor     eax, eax
    jmp     .out

str.from_cstr:
    xor     esi, esi
.scan:
    cmp     byte [rdi + rsi], 0
    je      .found
    inc     rsi
    jmp     .scan
.found:
    jmp     str.from

str.clone:
    push    rbx
    push    r12
    push    r13
    mov     r12, rdi
    call    vec.len
    mov     rsi, rax
    mov     edi, VEC_BYTE
    call    vec.with_capacity
    test    rax, rax
    jz      .out
    mov     rbx, rax
    mov     rdi, rax
    mov     rsi, r12
    call    str.append
    test    rax, rax
    jz      .fail
    mov     rax, rbx
.out:
    pop     r13
    pop     r12
    pop     rbx
    ret
.fail:
    mov     rdi, rbx
    call    vec.free
    xor     eax, eax
    jmp     .out

str.insert:
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     rbx, rdi
    mov     r12, rsi
    mov     r13, rdx
    call    vec.len
    cmp     r12, rax
    ja      .fail
    mov     r14, rax
    mov     rdi, rbx
    mov     rsi, r13
    call    vec.push
    test    rax, rax
    jz      .fail
.shift:
    cmp     r14, r12
    jbe     .put
    mov     rdi, rbx
    lea     rsi, [r14 - 1]
    call    vec.get
    mov     rdi, rbx
    mov     rsi, r14
    mov     rdx, rax
    call    vec.set
    dec     r14
    jmp     .shift
.put:
    mov     rdi, rbx
    mov     rsi, r12
    mov     rdx, r13
    call    vec.set
    mov     eax, 1
    jmp     .out
.fail:
    xor     eax, eax
.out:
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

str.clear:
    push    rbx
    mov     rbx, rdi
.loop:
    mov     rdi, rbx
    call    vec.pop
    test    rdx, rdx
    jnz     .loop
    pop     rbx
    ret

str.eq:
    push    rbx
    push    r12
    push    r13
    mov     rbx, rdi
    mov     r12, rsi
    call    vec.len
    mov     r13, rax
    mov     rdi, r12
    call    vec.len
    cmp     rax, r13
    jne     .no
    test    r13, r13
    jz      .yes
    mov     rdi, r12
    call    vec.as_ptr
    push    rax
    mov     rdi, rbx
    call    vec.as_ptr
    pop     rdi
    mov     rsi, rax
    mov     rcx, r13
    repe    cmpsb
    jne     .no
.yes:
    mov     eax, 1
    jmp     .out
.no:
    xor     eax, eax
.out:
    pop     r13
    pop     r12
    pop     rbx
    ret

str.write:
    push    rbx
    push    r12
    push    r13
    push    r14
    mov     rbx, rdi
    mov     r12, rsi
    call    vec.len
    mov     r13, rax
    mov     rdi, rbx
    call    vec.as_ptr
    mov     r14, rax
    xor     ebx, ebx
.loop:
    test    r13, r13
    jz      .done
    mov     eax, SYS_WRITE
    mov     rdi, r12
    mov     rsi, r14
    mov     rdx, r13
    syscall
    test    rax, rax
    js      .out
    jz      .done
    add     rbx, rax
    add     r14, rax
    sub     r13, rax
    jmp     .loop
.done:
    mov     rax, rbx
.out:
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret