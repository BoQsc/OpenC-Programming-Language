import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.TextBuilder builder;
status created = data.builder(32, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status first = data.append(builder, "Hello "); if !first.ok { return 2; }
status second = data.append(builder, "世界🙂"); if !second.ok { return 3; }
text result; status finished = data.finish(builder, out result); if !finished.ok { return 4; } io.println(result);
status last = data.append(builder, "!"); if !last.ok { return 5; }
io.println(result);
text updated; status updated_result = data.finish(builder, out updated); if !updated_result.ok { return 6; } io.println(updated);

return 0;
}
