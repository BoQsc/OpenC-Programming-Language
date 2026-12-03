import system.io;
resource R{usize id=0;}
R make(){return R{id=7};}
void r_destroy(own R r){io.print("destroy:");io.print(r.id);io.println("");}
void inspect(ref const R r){io.print("inspect:");io.print(r.id);io.println("");}
i32 main(){R r=make();scope r_destroy(r);inspect(r);return 0;}
