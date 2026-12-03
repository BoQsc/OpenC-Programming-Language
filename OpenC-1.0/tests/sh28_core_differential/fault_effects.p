import system.io;
import system.file;
i32 divide(i32 divisor){return 1/divisor;}
i32 main(){status saved=file.write_text("before-fault.txt", "committed"); if !saved.ok{return 2;} io.println("before"); io.error("user-before\n"); return divide(0);}
