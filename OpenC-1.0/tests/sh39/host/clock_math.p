import system.host;
import system.io;

i32 main() {
    host.Instant start = host.Instant{ticks = 100, frequency = 3};
    host.Instant end = host.Instant{ticks = 110, frequency = 3}; u64 elapsed;
    status calculated = host.elapsed_nanoseconds(start, end, out elapsed); if !calculated.ok { return 1; } if elapsed != cast(u64, 3333333333) { return 1; }
    end.frequency = 4; u64 mismatched; status mismatch = host.elapsed_nanoseconds(start, end, out mismatched); if mismatch.ok { return 2; }
    end.frequency = 3; end.ticks = 99; u64 reversed; status backwards = host.elapsed_nanoseconds(start, end, out reversed); if backwards.ok { return 3; }
    start.frequency = 1; start.ticks = 0; end.frequency = 1; end.ticks = ~cast(u64, 0);
    u64 overflowed; status overflow = host.elapsed_nanoseconds(start, end, out overflowed); if overflow.ok { return 4; }
    start.frequency = 1000000000; end.frequency = 1000000000; end.ticks = ~cast(u64, 0);
    u64 boundary_value; status boundary = host.elapsed_nanoseconds(start, end, out boundary_value); if !boundary.ok || boundary_value != ~cast(u64, 0) { return 5; }
    io.println("host-clock-math-ok"); return 0;
}
