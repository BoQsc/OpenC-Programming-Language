import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextBuilder builder;
status created = data.builder(3, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status first = data.append(builder, "ab"); if !first.ok { return 2; }
status rejected = data.append(builder, "cd"); if rejected.ok { return 3; } io.print(rejected.code); io.println("");
text result; status finished = data.finish(builder, out result); if !finished.ok { return 4; } io.println(result);
data.TextBuilder empty; status empty_created = data.builder(0, out empty); if !empty_created.ok { return 5; } scope data.builder_destroy(empty);
text empty_text; status empty_finished = data.finish(empty, out empty_text); if !empty_finished.ok || empty_text != "" { return 6; }
data.TextBuilder excessive; status denied = data.builder(1048577, out excessive); if denied.ok { data.builder_destroy(excessive); return 7; }

return 0;
}
