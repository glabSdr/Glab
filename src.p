// test code

hello_msg: str Hello World;
panic_msg: str Panic;
my_int: int 10;

f _start ::
    c: int 13
    println c
    + c 1 -> c
    println c
    call plus_one c
    println c
    finish 0
;

f custom_print_num a: int ::
    println a
;
f plus_one a: int ::
    println a
    + a 3 -> a
    println a
    - a 2 -> a
    println a
;