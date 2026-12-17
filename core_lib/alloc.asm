; alloc.asm
alloc.list_remove:
    mov     rax, [rdi + B_NEXTF]
    mov     rdx, [rdi + B_PREVF]
    test    rdx, rdx
    jz      alloc.is_head
    mov     [rdx + B_NEXTF], rax
    jmp     alloc.fix_next
alloc.is_head:
    mov     [free_head], rax
alloc.fix_next:
    test    rax, rax
    jz      alloc.done
    mov     [rax + B_PREVF], rdx
alloc.done:
    ret

alloc.list_push:
    mov     rax, [free_head]
    mov     [rdi + B_NEXTF], rax
    mov     qword [rdi + B_PREVF], 0
    test    rax, rax
    jz      alloc.set
    mov     [rax + B_PREVF], rdi
alloc.set:
    mov     [free_head], rdi
    ret

alloc.coalesce_insert:
    mov     rsi, [rdi + B_SIZE]
    and     rsi, ~F_MASK

    lea     r8, [rdi + rsi]
    mov     rcx, [r8 + B_SIZE]
    test    rcx, F_INUSE
    jnz     alloc.prev
    xchg    rdi, r8
    call    alloc.list_remove
    xchg    rdi, r8
    and     rcx, ~F_MASK
    add     rsi, rcx

alloc.prev:
    mov     rcx, [rdi + B_PREV]
    test    rcx, rcx
    jz      alloc.write
    mov     r8, rdi
    sub     r8, rcx
    test    qword [r8 + B_SIZE], F_INUSE
    jnz     alloc.write
    mov     rdi, r8
    call    alloc.list_remove
    add     rsi, rcx

alloc.write:
    mov     [rdi + B_SIZE], rsi
    mov     [rdi + rsi + B_PREV], rsi
    jmp     alloc.list_push

alloc.heap_init:
    xor     edi, edi
    mov     eax, SYS_BRK
    syscall
    lea     r8, [rax + 15]
    and     r8, -16
    lea     rdi, [r8 + HDR]
    mov     eax, SYS_BRK
    syscall
    cmp     rax, rdi
    jne     .fail
    mov     qword [r8 + B_PREV], 0
    mov     qword [r8 + B_SIZE], F_INUSE
    mov     [heap_start], r8
    mov     [heap_end], rdi
    mov     eax, 1
    ret
.fail:
    xor     eax, eax
    ret

heap_grow:
    lea     rsi, [rdi + PAGE - 1]
    and     rsi, -PAGE
    cmp     rsi, HEAP_CHUNK
    jae     .size_ok
    mov     esi, HEAP_CHUNK
.size_ok:
    mov     r8, rsi
    mov     rdi, [heap_end]
    add     rdi, rsi
    mov     eax, SYS_BRK
    syscall
    cmp     rax, rdi
    jne     .fail
    mov     rcx, [heap_end]
    mov     [heap_end], rdi
    lea     rdi, [rcx - HDR]
    mov     [rdi + B_SIZE], r8
    mov     [rdi + r8 + B_PREV], r8
    mov     qword [rdi + r8 + B_SIZE], F_INUSE
    call    alloc.coalesce_insert
    mov     eax, 1
    ret
.fail:
    xor     eax, eax
    ret

alloc.malloc:
    push    rbx
    push    r12
    test    rdi, rdi
    jz      .null
    mov     rax, MAX_REQ
    cmp     rdi, rax
    ja      .null

    lea     rbx, [rdi + HDR + 15]
    and     rbx, -16
    cmp     rbx, MIN_BLOCK
    jae     .sized
    mov     ebx, MIN_BLOCK
.sized:
    cmp     rbx, MMAP_THRESHOLD
    jae     .big

    cmp     qword [heap_start], 0
    jne     .search
    call    alloc.heap_init
    test    rax, rax
    jz      .big

.search:
    mov     rdi, [free_head]
.loop:
    test    rdi, rdi
    jz      .grow
    mov     rax, [rdi + B_SIZE]
    cmp     rax, rbx
    jae     .found
    mov     rdi, [rdi + B_NEXTF]
    jmp     .loop

.grow:
    mov     rdi, rbx
    call    heap_grow
    test    rax, rax
    jz      .big
    jmp     .search

.found:
    mov     r12, rax
    call    alloc.list_remove
    mov     rax, r12
    sub     rax, rbx
    cmp     rax, MIN_BLOCK
    jb      .whole

    lea     rsi, [rdi + rbx]
    mov     [rsi + B_PREV], rbx
    mov     [rsi + B_SIZE], rax
    mov     [rsi + rax + B_PREV], rax
    lea     rcx, [rbx + F_INUSE]
    mov     [rdi + B_SIZE], rcx
    push    rdi
    mov     rdi, rsi
    call    alloc.list_push
    pop     rdi
    jmp     .ret

.whole:
    or      qword [rdi + B_SIZE], F_INUSE
.ret:
    lea     rax, [rdi + HDR]
    pop     r12
    pop     rbx
    ret

.big:
    lea     rsi, [rbx + PAGE - 1]
    and     rsi, -PAGE
    mov     r12, rsi
    xor     edi, edi
    mov     edx, PROT_RW
    mov     r10d, MAP_PRIV_ANON
    mov     r8, -1
    xor     r9d, r9d
    mov     eax, SYS_MMAP
    syscall
    cmp     rax, -4095
    jae     .null
    mov     qword [rax + B_PREV], 0
    lea     rcx, [r12 + F_INUSE + F_MMAP]
    mov     [rax + B_SIZE], rcx
    add     rax, HDR
    pop     r12
    pop     rbx
    ret

.null:
    xor     eax, eax
    pop     r12
    pop     rbx
    ret

alloc.free:
    test    rdi, rdi
    jz      .ret
    sub     rdi, HDR
    mov     rsi, [rdi + B_SIZE]
    test    rsi, F_INUSE
    jz      .ret
    test    rsi, F_MMAP
    jnz     .unmap
    jmp     alloc.coalesce_insert
.unmap:
    and     rsi, ~F_MASK
    mov     eax, SYS_MUNMAP
    syscall
.ret:
    ret

alloc.calloc:
    mov     rax, rdi
    mul     rsi
    jc      .null
    push    rax
    mov     rdi, rax
    call    alloc.malloc
    pop     rcx
    test    rax, rax
    jz      .ret
    mov     rdx, rax
    mov     rdi, rax
    xor     eax, eax
    rep     stosb
    mov     rax, rdx
.ret:
    ret
.null:
    xor     eax, eax
    ret

alloc.realloc:
    test    rdi, rdi
    jnz     .have_ptr
    mov     rdi, rsi
    jmp     alloc.malloc
.have_ptr:
    test    rsi, rsi
    jnz     .resize
    call    alloc.free
    xor     eax, eax
    ret

.resize:
    mov     rax, MAX_REQ
    cmp     rsi, rax
    ja      .fail
    mov     r8, [rdi - HDR + B_SIZE]
    mov     rax, r8
    and     rax, ~F_MASK
    sub     rax, HDR
    cmp     rax, rsi
    jae     .same

    test    r8, F_MMAP
    jnz     .move
    and     r8, ~F_MASK
    lea     r9, [rdi - HDR]
    lea     r10, [r9 + r8]
    mov     r11, [r10 + B_SIZE]
    test    r11, F_INUSE
    jnz     .move
    lea     rcx, [r8 + r11]
    lea     rdx, [rsi + HDR + 15]
    and     rdx, -16
    cmp     rcx, rdx
    jb      .move

    push    rdi
    push    rdx
    mov     rdi, r10
    call    alloc.list_remove
    pop     rax
    pop     rdi
    mov     rdx, rcx
    sub     rdx, rax
    cmp     rdx, MIN_BLOCK
    jb      .take_all
    lea     rsi, [r9 + rax]
    mov     [rsi + B_PREV], rax
    mov     [rsi + B_SIZE], rdx
    mov     [rsi + rdx + B_PREV], rdx
    lea     r8, [rax + F_INUSE]
    mov     [r9 + B_SIZE], r8
    push    rdi
    mov     rdi, rsi
    call    alloc.list_push
    pop     rdi
    jmp     .same
.take_all:
    lea     r8, [rcx + F_INUSE]
    mov     [r9 + B_SIZE], r8
    mov     [r9 + rcx + B_PREV], rcx
.same:
    mov     rax, rdi
    ret

.move:
    push    rbx
    push    r12
    push    r13
    mov     rbx, rdi
    mov     r12, rax
    mov     rdi, rsi
    call    alloc.malloc
    test    rax, rax
    jz      .out
    mov     r13, rax
    mov     rdi, rax
    mov     rsi, rbx
    mov     rcx, r12
    rep     movsb
    mov     rdi, rbx
    call    alloc.free
    mov     rax, r13
.out:
    pop     r13
    pop     r12
    pop     rbx
    ret
.fail:
    xor     eax, eax
    ret