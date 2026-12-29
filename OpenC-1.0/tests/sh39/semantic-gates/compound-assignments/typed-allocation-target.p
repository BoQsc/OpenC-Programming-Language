import system.memory;unsafe i32 main(){ptr byte base=memory.alloc(4);scope memory.free(base);ptr i32 p=reinterpret(ptr i32,base);*p+=2;return 0;}

