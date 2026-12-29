import system.data;
import system.io;
import system.memory;
import system.text;
resource ScopeMark { usize identifier; }
void scope_mark_destroy(own ScopeMark mark) { io.print("d"); io.print(mark.identifier); io.println(""); }
i32 scope_return(bool early) {
ScopeMark outer = ScopeMark{identifier = 7}; scope scope_mark_destroy(outer);
{ ScopeMark inner = ScopeMark{identifier = 8}; scope scope_mark_destroy(inner); if early { return 42; } }
return 0;
}
void scope_fault() {
ScopeMark inner = ScopeMark{identifier = 2}; scope scope_mark_destroy(inner);
i32[1] values = {7}; usize index = 1; io.print(values[index]);
}

i32 main() {
ScopeMark outer = ScopeMark{identifier = 9}; scope scope_mark_destroy(outer);
usize index = 0;
while index < 3 {
ScopeMark iteration = ScopeMark{identifier = index + 1}; scope scope_mark_destroy(iteration);
{ ScopeMark nested = ScopeMark{identifier = index + 4}; scope scope_mark_destroy(nested);
if index == 0 { index = index + 1; continue; }
if index == 1 { break; }
}
index = index + 1;
}
io.println("end");

return 0;
}
