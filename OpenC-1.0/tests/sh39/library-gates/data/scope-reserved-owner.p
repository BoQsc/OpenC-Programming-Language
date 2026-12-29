import system.data;
import system.io;
import system.memory;
import system.text;

resource Reserved{ptr byte pointer;}void reserved_destroy(own Reserved value){}
i32 main(){Reserved value=Reserved{pointer=null};scope reserved_destroy(value);ref Reserved borrowed=value;reserved_destroy(value);io.println("unexpected");return 0;}
