import system.io;
resource R{usize id=0;}
void r_destroy(own R r){io.print("destroy:");io.print(r.id);io.println("");}
void done(own R r){io.print("done:");io.print(r.id);io.println("");r_destroy(r);}
i32 main(){R r=R{id=3};done(r);return 0;}
