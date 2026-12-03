import system.io;
resource A{usize id=0;}resource B{A a;}
void a_destroy(own A a){io.print("nested:");io.print(a.id);io.println("");}
void b_destroy(own B b){a_destroy(b.a);}
i32 main(){A a=A{id=11};B b=B{own a=a};scope b_destroy(b);return 0;}
