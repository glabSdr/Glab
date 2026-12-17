vec.new:
    xor     esi, esi
vec.with_capacity:
    cmp     rdi, VEC_PTR
    ja      vec.with_capacity.bad_kind
    push    rbx
    push    r12
    push    r13
    mov     rbx, rdi
    mov     r12, rsi
    xor     r13d, r13d
    test    rbx, rbx
    jz      vec.with_capacity.alloc_hdr
    mov     r13d, 3
    mov     rax, r12
    shr     rax, 60
    jnz     .fail

vec.with_capacity.alloc_hdr:
    mov     edi, V_SIZE
    call    alloc.alloc
    test    rax, rax
    jz      vec.with_capacity.fail
    mov     qword [rax + V_BUF], 0
    mov     qword [rax + V_LEN], 0
    mov     qword [rax + V_CAP], 0
    mov     [rax + V_SHIFT], r13
    mov     [rax + V_KIND], rbx
    test    r12, r12
    jz      .done

    push    rax
    mov     rdi, r12
    mov     ecx, r13d
    shl     rdi, cl
    call    alloc.alloc
    pop     rdx
    test    rax, rax
    jz      .free_hdr
    mov     [rdx + V_BUF], rax
    mov     [rdx + V_CAP], r12
    mov     rax, rdx
.done:
    pop     r13
    pop     r12
    pop     rbx
    ret

.free_hdr:
    mov     rdi, rdx
    call    alloc.free
vec.with_capacity.fail:
    pop     r13
    pop     r12
    pop     rbx
vec.with_capacity.bad_kind:
    xor     eax, eax
    ret

vec.len:
    mov     rax, [rdi + V_LEN]
    ret

vec.get:
    cmp     rsi, [rdi + V_LEN]
    jae     ret_none
    mov     rax, [rdi + V_BUF]
    cmp     qword [rdi + V_SHIFT], 0
    jne     .qword
    movzx   eax, byte [rax + rsi]
    mov     edx, 1
    ret
.qword:
    mov     rax, [rax + rsi*8]
    mov     edx, 1
    ret

ret_none:
    xor     eax, eax
    xor     edx, edx
    ret

vec.set:
    cmp     rsi, [rdi + V_LEN]
    jae     .oob
    mov     rax, [rdi + V_BUF]
    cmp     qword [rdi + V_SHIFT], 0
    jne     .qword
    mov     [rax + rsi], dl
    mov     eax, 1
    ret
.qword:
    mov     [rax + rsi*8], rdx
    mov     eax, 1
    ret
.oob:
    xor     eax, eax
    ret

vec.push:
    mov     rax, [rdi + V_LEN]
    cmp     rax, [rdi + V_CAP]
    jb      .store
    push    rdi
    push    rsi
    call    vec.grow
    pop     rsi
    pop     rdi
    test    rax, rax
    jz      .fail
    mov     rax, [rdi + V_LEN]
.store:
    mov     rdx, [rdi + V_BUF]
    cmp     qword [rdi + V_SHIFT], 0
    jne     .qword
    mov     [rdx + rax], sil
    jmp     .inc
.qword:
    mov     [rdx + rax*8], rsi
.inc:
    inc     qword [rdi + V_LEN]
    mov     eax, 1
    ret
.fail:
    xor     eax, eax
    ret

vec.pop:
    mov     rsi, [rdi + V_LEN]
    test    rsi, rsi
    jz      ret_none
    dec     rsi
    mov     [rdi + V_LEN], rsi
    mov     rax, [rdi + V_BUF]
    cmp     qword [rdi + V_SHIFT], 0
    jne     .qword
    movzx   eax, byte [rax + rsi]
    mov     edx, 1
    ret
.qword:
    mov     rax, [rax + rsi*8]
    mov     edx, 1
    ret

vec.rm:
    mov     r8, [rdi + V_LEN]
    cmp     rsi, r8
    jae     ret_none
    mov     rdx, [rdi + V_BUF]
    mov     rcx, [rdi + V_SHIFT]
    test    rcx, rcx
    jnz     .qword
    movzx   r9d, byte [rdx + rsi]
    jmp     .shift
.qword:
    mov     r9, [rdx + rsi*8]
.shift:
    dec     r8
    mov     [rdi + V_LEN], r8
    sub     r8, rsi
    shl     r8, cl
    mov     rax, rsi
    shl     rax, cl
    lea     rdi, [rdx + rax]
    mov     eax, 1
    shl     rax, cl
    lea     rsi, [rdi + rax]
    mov     rcx, r8
    rep     movsb
    mov     rax, r9
    mov     edx, 1
    ret

vec.free:
    test    rdi, rdi
    jz      .ret
    push    rdi
    mov     rdi, [rdi + V_BUF]
    call    alloc.free
    pop     rdi
    jmp     alloc.free
.ret:
    ret

vec.grow:
    push    rbx
    push    r12
    push    r13
    mov     rbx, rdi
    mov     r12, [rbx + V_CAP]
    test    r12, r12
    jnz     .double
    mov     r12d, 4
    cmp     qword [rbx + V_SHIFT], 0
    jne     .calc
    mov     r12d, 8
    jmp     .calc
.double:
    add     r12, r12
    jc      .fail
.calc:
    mov     rcx, [rbx + V_SHIFT]
    mov     rdi, r12
    shl     rdi, cl
    mov     rax, rdi
    shr     rax, cl
    cmp     rax, r12
    jne     .fail
    call    alloc.alloc
    test    rax, rax
    jz      .fail
    mov     r13, rax

    mov     rdx, [rbx + V_LEN]
    mov     rcx, [rbx + V_SHIFT]
    shl     rdx, cl
    mov     rcx, rdx
    mov     rdi, r13
    mov     rsi, [rbx + V_BUF]
    rep     movsb

    mov     rdi, [rbx + V_BUF]
    call    alloc.free
    mov     [rbx + V_BUF], r13
    mov     [rbx + V_CAP], r12
    mov     eax, 1
.out:
    pop     r13
    pop     r12
    pop     rbx
    ret
.fail:
    xor     eax, eax
    jmp     .out

vec.as_ptr:
    mov     rax, [rdi + V_BUF]
    ret
