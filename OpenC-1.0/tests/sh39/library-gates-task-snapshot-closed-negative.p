import system.task;
import system.process;

i32 main() {
    text[1] arguments = {"child"}; text[1] variables = {""}; task.Task value;
    status started = task.start(process.executable_path(), arguments, "", variables[..0], 10000, 4096, 33554432, out value); if !started.ok { return 2; }
    task.close(value);
    task.ResourceSnapshot snapshot; status read = task.resource_snapshot(value, out snapshot);
    if read.ok { return 1; } return 0;
}
