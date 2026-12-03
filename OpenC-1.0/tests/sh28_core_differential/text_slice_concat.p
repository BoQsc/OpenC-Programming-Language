import system.text;
import system.io;
i32 main(){text part;status sliced=text.slice("abcd",1,2,out part);if sliced.ok {text joined=text.concat(part,"!");io.println(joined);}return 0;}
