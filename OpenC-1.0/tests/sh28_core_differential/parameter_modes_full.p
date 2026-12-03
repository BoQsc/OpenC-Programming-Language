import system.io;
resource R{usize id=0;}
status fill(out i32 x){x=1;return status{code=0,message=""};}
void read(ref const i32 x){io.print("read:");io.print(x);io.println("");}
void consume(own R r){io.print("consume:");io.print(r.id);io.println("");}
i32 main(){i32 x;status s=fill(out x);if !s.ok{return 2;}read(x);R r=R{id=5};consume(r);return x;}
