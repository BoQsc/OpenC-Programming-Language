import system.io;
import system.memory;
import system.process;

unsafe bool migration_capture_rejected(text command, text directory, usize timeout, ptr byte environment, ptr byte sid) {
    Sh39Capture result = sh39_capture_create(8192); ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
    bool captured = sh39_process_capture_isolated(command, directory, "", timeout, environment, sid, result);
    return !captured && !result.launched && !result.complete && !result.isolated && result.output.length == 0 && result.errors.length == 0;
}

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    Sh39MigrationIsolation isolation = sh39_migration_isolation_create(process.argument(0));
    ptr byte isolation_owner = reinterpret(ptr byte, &isolation); scope sh39_migration_isolation_destroy_owner(isolation_owner);
    DBuffer environment = d_buffer_create(65536); ptr byte environment_owner = reinterpret(ptr byte, &environment); scope d_buffer_destroy_owner(environment_owner);
    if !isolation.ok || !sh39_migration_environment(process.argument(0), environment) { return 1; }
    if !migration_capture_rejected("missing.exe", "", 1000, environment.data, null) { return 2; }
    if !migration_capture_rejected("missing.exe", "", 1000, null, isolation.sid) { return 3; }
    ptr byte invalid = memory.alloc(65536); if invalid == null { return 4; } scope memory.free(invalid);
    usize index = 0; while index < 65536 { *(invalid + index) = cast(byte, 65); index = index + 1; }
    if !migration_capture_rejected("missing.exe", "", 1000, invalid, isolation.sid) { return 5; }
    if !migration_capture_rejected("bad\0command", "", 1000, environment.data, isolation.sid) { return 6; }
    if !migration_capture_rejected("missing.exe", "bad\0directory", 1000, environment.data, isolation.sid) { return 7; }
    if !migration_capture_rejected("missing.exe", "", 0, environment.data, isolation.sid) { return 8; }
    if !migration_capture_rejected("missing.exe", "", 10800001, environment.data, isolation.sid) { return 9; }
    if !migration_capture_rejected("", "", 1000, environment.data, isolation.sid) { return 10; }
    if !sh39_migration_isolation_end(isolation) { return 11; }
    io.println("isolated capture rejection PASS 8 checks; profile cleaned"); return 0;
}
