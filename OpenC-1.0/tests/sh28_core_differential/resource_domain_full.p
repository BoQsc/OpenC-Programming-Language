import system.io;
resource R{usize id=0;}
R r_move(own R x){return x;}
R r_copy(ref const R x){io.print("copy:");io.print(x.id);io.println("");return R{id=x.id};}
void r_destroy(own R x){io.print("destroy:");io.print(x.id);io.println("");}
i32 main(){R a=R{id=4};R b=r_copy(a);R c=r_move(a);r_destroy(b);r_destroy(c);return 0;}
