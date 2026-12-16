// test code

hello_msg: str Hello World;
panic_msg: str Panic;
my_int: int 10;

f _start ::
    c: int 13
    b: int 2
    println c
    ++ c
    println c
    * c 2 -> c
    / c 8 -> c
    if c -> func_2 c else func_3 c

    println c
    finish 0
;

f func_2 a: int ::

;

f func_3 a: int ::

;