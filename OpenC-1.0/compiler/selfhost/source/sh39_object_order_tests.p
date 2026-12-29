import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_object_order_contracts(bool malformed) {
    ptr byte memory_bytes = memory.alloc(size_of(IrContext)); if memory_bytes == null { return false; } scope memory.free(memory_bytes); usize cursor = 0;
    while cursor < size_of(IrContext) { *(memory_bytes + cursor) = cast(byte, 0); cursor = cursor + 1; } ref IrContext context = *reinterpret(ptr IrContext, memory_bytes); context.symbols.length = 4;
    DBuffer expected = d_buffer_create(256); DBuffer objects = d_buffer_create(256); DBuffer canonical = d_buffer_create(256); bool passed = true; usize symbol = 0;
    while symbol < 4 { usize target = symbol + 1; if symbol == 3 { target = 4294967295; } sh39_live_record(expected, symbol, symbol == 0, target); symbol = symbol + 1; }
    if !malformed {
        usize permutation = 0; usize tested = 0;
        while permutation < 256 {
            usize first = permutation & 3; usize second = (permutation >> 2) & 3; usize third = (permutation >> 4) & 3; usize fourth = (permutation >> 6) & 3;
            if first != second && first != third && first != fourth && second != third && second != fourth && third != fourth {
                usize[4] order = {first, second, third, fourth}; objects.length = 0; canonical.length = 0; usize index = 0;
                while index < 4 { usize target = order[index] + 1; if order[index] == 3 { target = 4294967295; } sh39_live_record(objects, order[index], order[index] == 0, target); index = index + 1; }
                DBuffer before = d_buffer_create(256); d_put(before, d_buffer_text(objects)); bool changed = false; bool valid = native_object_order(context, objects, canonical, changed);
                if permutation == 228 { valid = valid && !changed && sh39_library_same(objects, expected); } else { valid = valid && changed && sh39_library_same(canonical, expected); }
                passed = valid && sh39_library_same(before, objects) && passed; d_buffer_destroy(before); tested = tested + 1;
            } permutation = permutation + 1;
        } passed = tested == 24 && passed;
    } else {
        usize variant = 0; while variant < 5 {
            objects.length = 0; canonical.length = 0; d_put(objects, d_buffer_text(expected));
            if variant == 0 { objects.length = 0; } if variant == 1 { pe32_patch_u32(objects, native_object_span(objects, 0), 0); }
            if variant == 2 { pe32_patch_u32(objects, 0, 4); } if variant == 3 { objects.length = objects.length - 1; } if variant == 4 { objects.length = 536870913; }
            bool changed = false; passed = !native_object_order(context, objects, canonical, changed) && !changed && canonical.length == 0 && passed; objects.length = 0; variant = variant + 1;
        }
    }
    passed = expected.ok && objects.ok && canonical.ok && passed; d_buffer_destroy(expected); d_buffer_destroy(objects); d_buffer_destroy(canonical); return passed;
}

unsafe bool sh39_object_order_actual(text compiler, text root, text output, ref DBuffer observations) {
    text inputs = sh39_reference_path(output, "inputs"); bool ready = sh39_library_mkdir(inputs) &&
        sh39_write_new(sh39_reference_path(inputs, "openc.project.json"), "{\"name\":\"canonical-source-order\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"z.part\":[\"z.p\"],\"a.main\":[\"main.p\"],\"m.left\":[\"left.p\"],\"n.right\":[\"right.p\"]}}") &&
        sh39_write_new(sh39_reference_path(inputs, "z.p"), "export i32 answer() { return 42; }\n") && sh39_write_new(sh39_reference_path(inputs, "left.p"), "export i32 answer() { return 20; }\n") && sh39_write_new(sh39_reference_path(inputs, "right.p"), "export i32 answer() { return 11; }\n") &&
        sh39_write_new(sh39_reference_path(inputs, "main.p"), "import z.part; import m.left; import n.right;\ni32 main() { if part.answer() + left.answer() + right.answer() != 73 { return 1; } return 0; }\n");
    DBuffer expected = d_buffer_create(65); usize index = 0; bool passed = ready; d_put_byte(observations, 91);
    while ready && index < 4 {
        text selection = "1"; text name = "serial"; if index == 1 { selection = "2"; name = "two"; } if index == 2 { selection = "4"; name = "four"; } if index == 3 { selection = "auto"; name = "default"; }
        text directory = sh39_reference_path(output, name); Sh39ChunksSample sample = sh39_chunks_sample(root, compiler, sh39_reference_path(inputs, "openc.project.json"), directory, selection, false, index == 3, false);
        if index == 0 { d_put(expected, d_buffer_text(sample.hash)); } bool exact = sample.passed && expected.length == 64 && sh39_library_same(expected, sample.hash);
        DBuffer command = d_buffer_create(32768); sh39_host_quote(command, sh39_reference_path(directory, "program.exe")); Sh39Capture execution = sh39_capture_create(65536);
        bool executed = exact && command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, execution) && sh39_compiler_capture_valid(execution) && execution.exit_code == 0 && execution.output.length == 0 && execution.errors.length == 0;
        if index != 0 { d_put_byte(observations, 44); } d_put(observations, "{\"mode\":"); cli_json_text(observations, name); d_put(observations, ",\"build\":"); d_put(observations, d_buffer_text(sample.record)); d_put(observations, ",\"execution\":"); sh39_capture_report(observations, execution); d_put(observations, ",\"passed\":"); native_put_bool(observations, exact && executed); d_put_byte(observations, 125);
        passed = exact && executed && passed; sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); d_buffer_destroy(command); sh39_chunks_sample_destroy(reinterpret(ptr byte, &sample)); index = index + 1;
    }
    d_put_byte(observations, 93); d_buffer_destroy(expected); return passed && index == 4 && observations.ok;
}

unsafe bool sh39_object_order_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-object-order-contracts", false);
    sh39_gate_assert(gate, "canonical-order-and-image-writer-bound", sh39_gate_bind(gate, "compiler/selfhost/source/backend_native_object_order.p") && sh39_gate_bind(gate, "compiler/selfhost/source/backend_native_image.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_object_order_tests.p"));
    sh39_gate_case(gate, "all-24-variable-record-permutations-and-unchanged-caller-input", sh39_object_order_contracts(false)); sh39_gate_case(gate, "five-empty-duplicate-range-truncation-and-stream-bound-rejections", sh39_object_order_contracts(true));
    DBuffer observations = d_buffer_create(1048576); bool actual = sh39_object_order_actual(compiler, root, gate.output, observations);
    sh39_gate_assert(gate, "actual-four-mode-observations-retained", observations.ok && sh39_write_new(sh39_reference_path(gate.output, "four-mode-observations.json"), d_buffer_text(observations)));
    sh39_gate_case(gate, "actual-unordered-module-project-serial-two-four-default-exact-images-and-execution", actual); d_buffer_destroy(observations); bool passed = sh39_gate_finish(gate, 3, report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 sh39_object_order_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool object-order-check ROOT FRESH_OUTPUT\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3)); if root == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64; }
    DBuffer report = d_buffer_create(1048576); bool passed = sh39_object_order_tests(process.executable_path(), root, output, report); io.print(d_buffer_text(report)); d_buffer_destroy(report); sh28_platform_release_text(root); sh28_platform_release_text(output); if passed { return 0; } return 1;
}
