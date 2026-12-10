import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;
i32 main() {
text first; status found_first = process.environment("SH37_世界", out first); if !found_first.ok { return 1; } io.println(first);
text second; status found_second = process.environment("SH37_Z", out second); if !found_second.ok { return 2; } io.println(second);
text third; status found_third = process.environment("SH37_A", out third); if !found_third.ok { return 3; } io.println(third);
return 0;
}
