import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
text value; status found = process.environment("SH37_VALUE", out value); if !found.ok { return 1; } io.println(value);
text absent; status missing = process.environment("SH37_MISSING_9779345", out absent); io.print(missing.code); io.println("");
return 0;
}
