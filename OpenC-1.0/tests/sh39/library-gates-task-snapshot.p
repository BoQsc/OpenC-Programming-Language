import system.io;
import system.memory;
import system.process;
import system.task;

external(c, "CloseHandle") unsafe i32 snapshot_close_handle(usize handle);

i32 main() {
    text executable = process.executable_path(); bool helper = process.argument_count() == 2 && process.argument(0) == "--helper";
    if helper { executable = process.argument(1); }
    else if process.argument_count() != 0 { while true {} }
    text[1] arguments = {"child"}; text[1] variables = {""}; task.Task child;
    status started = task.start(executable, arguments, "", variables[..0], 10000, 4096, 33554432, out child); if !started.ok { return 2; } scope task.close(child);
    task.ResourceSnapshot live; status measured = task.resource_snapshot(child, out live);
    if !measured.ok { return 3; } if live.working_set_bytes == 0 || live.peak_working_set_bytes < live.working_set_bytes { return 4; }
    unsafe {
        usize handle = memory.load_usize(child.state + 8); if snapshot_close_handle(handle) == 0 { return 5; }
    }
    task.ResourceSnapshot closed; status closed_status = task.resource_snapshot(child, out closed); if closed_status.code != 3 { return 6; }
    unsafe { memory.store_usize(child.state + 8, 0); }
    task.ResourceSnapshot bad; status bad_status = task.resource_snapshot(child, out bad); if bad_status.code != 2 { return 7; }
    io.println("task-resource-snapshot-ok"); return 0;
}
