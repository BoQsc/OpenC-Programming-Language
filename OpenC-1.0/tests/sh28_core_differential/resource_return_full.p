import system.io;
resource R{usize id=0;}
R make(){io.println("make:9");return R{id=9};}
R forward(){R r=make();return r;}
void r_destroy(own R r){io.print("destroy:");io.print(r.id);io.println("");}
i32 main(){R r=forward();scope r_destroy(r);return 0;}
