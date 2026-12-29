import system.io;
import system.memory;

text never_called() { return "SH39-UNREACHABLE-CONSTANT-MUST-NOT-BE-LINKED-834721"; }
external(c, "InterlockedCompareExchange64") unsafe i64 unused_external(ptr i64 destination, i64 exchange, i64 comparand);

i32 reachable(i32 value) { if value == 0 { return 73; } return reachable(value - 1); }

i32 main() {
    if reachable(4) != 73 { return 1; }
    io.println("native-live-graph-ok");
    return 0;
}
