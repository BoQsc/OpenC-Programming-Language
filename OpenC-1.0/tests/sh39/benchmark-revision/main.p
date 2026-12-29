import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 main() {
    unsafe {
        if !sh39_benchmark_revision_model_contract() { return 1; }
        if process.argument_count() != 1 { return 64; }
        ptr byte data = memory.alloc(1048576); if data == null { return 2; } scope memory.free(data);
        usize length = 0;
        if !sh39_benchmark_revision_source(false, 0, data, 1048576, length) { return 3; }
        status large = file.write_bytes(text.concat(process.argument(0), "/generated-large.p"), data, length); if !large.ok { return 4; }
        length = 0;
        if !sh39_benchmark_revision_source(true, 0, data, 1048576, length) { return 5; }
        status control = file.write_bytes(text.concat(process.argument(0), "/generated-control.p"), data, length); if !control.ok { return 6; }
        length = 0; if sh39_benchmark_revision_source(false, 8, data, 1048576, length) ||
            sh39_benchmark_revision_source(true, 4, data, 1048576, length) ||
            sh39_benchmark_revision_source(false, 0, data, 16, length) { return 7; }
        io.println("benchmark-revision-model-contract-ok");
    }
    return 0;
}
