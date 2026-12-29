import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_assets_reviewed_authorities(text root) {
    return sh39_library_hash(sh39_workflow_join(root, "tests/sh39/resources/assets.p"), "e8f8696a86e669a47006438e350e398afce3ac26ee9b07028e8d2c18484aba67") &&
        sh39_library_hash(sh39_workflow_join(root, "tests/sh39/resources/codec.p"), "d0f979364f45c9ed51ae2251b4ff4ab8b7010bf8a934fc3064e24851ad2716c2");
}

unsafe bool sh39_assets_codec_inputs(text root, text snapshot, bool copy, ref DBuffer bindings, ref usize masters) {
    text[19] files = {"compiler/selfhost/source/sh39_assets_codec_gate.p", "compiler/selfhost/source/sh39_assets.p",
        "compiler/selfhost/source/sh39_assets_generate.p", "compiler/selfhost/source/sh39_assets_resize.p",
        "compiler/selfhost/source/sh39_assets_wic.p", "compiler/selfhost/source/sh39_codec.p",
        "compiler/selfhost/source/sh39_resources_codec.p", "compiler/selfhost/source/sh28_content.p",
        "tests/sh39/resources/assets.p", "tests/sh39/resources/codec.p",
        "compiler/selfhost/source/sh39_asset_pixel_fixtures.p", "compiler/selfhost/source/sh39_resource_codec_fixtures.p",
        "icons/design-v1/manifest.json", "icons/reference-v1/manifest.json",
        "compiler/selfhost/source/sh31_icon_data.p", "compiler/selfhost/source/sh31_icon_data_0.p",
        "compiler/selfhost/source/sh31_icon_data_1.p", "icons/design-v1/prompts.json", "icons/reference-v1/prompts.json"};
    bool passed = true; usize index = 0;
    while index < 19 {
        text relative = files[index]; text source = sh39_workflow_join(root, relative);
        passed = sh39_content_gate_path_safe(root, relative) && sh39_library_hash_input(source, 16777216, bindings) && passed;
        if copy && (index == 8 || index == 9 || index == 17 || index == 18) {
            passed = sh39_content_gate_copy(source, sh39_workflow_join(snapshot, relative)) && passed;
        }
        index = index + 1;
    }
    masters = 0; index = 17;
    while index < 19 {
        DBuffer prompts = sh39_library_read(sh39_workflow_join(root, files[index]), 1048576);
        text spec = d_buffer_text(prompts);
        bool valid = prompts.ok && sh39_json_valid(spec) && sh39_library_field(spec, "schema") == "openc.ui.icon-prompts.v1" &&
            sh39_library_field(spec, "license") == "CC0-1.0";
        text rows = "[]"; if valid { rows = sh39_json_field(spec, "assets"); }
        JsonState state = JsonState{cursor = 0, failed = false};
        while !state.failed {
            text row = sh39_library_next(rows, state); if row == "" { break; }
            text relative = sh39_library_field(row, "path");
            bool safe = sh39_resources_relative(relative) &&
                (cli_has_prefix(relative, "icons/design-v1/source/") || cli_has_prefix(relative, "icons/reference-v1/source/"));
            if safe {
                text source = sh39_workflow_join(root, relative);
                safe = sh39_content_gate_path_safe(root, relative) && sh39_library_hash_input(source, 16777216, bindings);
                if copy { safe = sh39_content_gate_copy(source, sh39_workflow_join(snapshot, relative)) && safe; }
            }
            passed = safe && passed; masters = masters + 1;
            if masters > 40 { state.failed = true; break; }
        }
        passed = valid && !state.failed && passed; d_buffer_destroy(prompts); index = index + 1;
    }
    return passed && masters == 40 && bindings.ok;
}

unsafe bool sh39_assets_codec_outputs(text root, ref DBuffer bindings) {
    text[7] files = {"icons/design-v1/manifest.json", "icons/reference-v1/manifest.json",
        "compiler/selfhost/source/sh31_icon_data.p", "compiler/selfhost/source/sh31_icon_data_0.p",
        "compiler/selfhost/source/sh31_icon_data_1.p", "compiler/selfhost/source/sh39_asset_pixel_fixtures.p",
        "compiler/selfhost/source/sh39_resource_codec_fixtures.p"};
    usize index = 0; bool passed = true;
    while index < 7 {
        DBuffer digest = d_buffer_create(65);
        passed = cli_workflow_sha256(sh39_workflow_join(root, files[index]), digest) && digest.length == 64 && passed;
        d_put(bindings, files[index]); d_put(bindings, " "); d_put(bindings, d_buffer_text(digest)); d_put(bindings, "\n");
        d_buffer_destroy(digest); index = index + 1;
    }
    return passed && bindings.ok;
}

unsafe bool sh39_assets_codec_run(ref Sh39ContentGate gate, text verb, text root, text option, i32 expected, text diagnostic) {
    DBuffer command = d_buffer_create(32768); cli_workflow_command_start(command, gate.compiler, verb);
    if root != "" { cli_workflow_command_named_argument(command, "--root=", root); }
    if option != "" { cli_workflow_command_argument(command, option); }
    DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
    bool passed = sh39_content_gate_run(gate, command, gate.output, "", expected, 180000, stdout, stderr);
    if expected == 0 {
        passed = passed && stderr.length == 0;
        if verb == "tool codec-check" {
            passed = passed && sh39_json_valid(d_buffer_text(stdout)) && sh39_json_field(d_buffer_text(stdout), "status") == "\"PASS\"" &&
                sh39_json_field(d_buffer_text(stdout), "scope") == "\"literal-codec-component\"" && sh39_json_integer(d_buffer_text(stdout), "cases") == 12 &&
                sh39_json_integer(d_buffer_text(stdout), "ascii85_cases") == 269 && sh39_json_integer(d_buffer_text(stdout), "quoted_safe85_cases") == 269;
        } else { passed = passed && d_buffer_text(stdout) == "icons=40 packed=67234\n"; }
    }
    if diagnostic != "" { passed = passed && native_contains(d_buffer_text(stderr), diagnostic); }
    sh39_content_gate_assert(gate, passed, "exact native asset/codec command result and streams");
    d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(command); return passed;
}

unsafe bool sh39_assets_codec_gate(text compiler, text root, text output, text name, ref DBuffer report) {
    if name != "sh39-assets-codec" { return false; }
    status created = sh28_template_create_directory(output); if !created.ok { return false; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = compiler, root = root, output = output,
        observations = d_buffer_create(4194304), assertions = 0, failures = 0, commands = 0};
    ptr byte observations_owner = reinterpret(ptr byte, &gate.observations); scope d_buffer_destroy_owner(observations_owner);
    DBuffer compiler_hash = d_buffer_create(65); DBuffer self_hash = d_buffer_create(65);
    bool identified = cli_workflow_sha256(compiler, compiler_hash) && cli_workflow_sha256(process.executable_path(), self_hash) &&
        d_buffer_text(compiler_hash) == d_buffer_text(self_hash);
    bool authority = sh39_assets_reviewed_authorities(root);
    text snapshot = sh39_workflow_join(output, "asset-input");
    cli_release_ensure_directory(sh39_workflow_join(snapshot, "icons/design-v1/source"));
    cli_release_ensure_directory(sh39_workflow_join(snapshot, "icons/reference-v1/source"));
    cli_release_ensure_directory(sh39_workflow_join(snapshot, "compiler/selfhost/source"));
    cli_release_ensure_directory(sh39_workflow_join(snapshot, "tests/sh39/resources"));
    DBuffer before = d_buffer_create(131072); usize masters = 0;
    bool inputs = identified && authority && sh39_assets_codec_inputs(root, snapshot, true, before, masters);
    sh39_content_gate_assert(gate, inputs, "all 40 PNG masters and reviewed fixture authorities copied with complete source bindings");
    bool pixels = false; bool codec = false; bool compressed = false; bool generated = false; bool checked = false;
    bool stale = false; bool restored = false; bool malformed = false; bool final_check = false; bool arguments = false; bool codec_arguments = false;
    bool descriptors = false; bool descriptor_restored = false;
    if inputs {
        pixels = sh39_assets_fixture_tests(snapshot); compressed = sh39_resources_codec_tests();
        sh39_content_gate_assert(gate, pixels, "all 40 original Pillow pixel/source hashes and alpha bounds; exact current and legacy packed lengths");
        sh39_content_gate_assert(gate, compressed, "all seven original compressor vectors and malformed-stream contracts");
        codec = sh39_assets_codec_run(gate, "tool codec-check", "", "", 0, "");
        generated = sh39_assets_codec_run(gate, "tool assets", snapshot, "", 0, "");
        DBuffer canonical = d_buffer_create(32768); DBuffer produced = d_buffer_create(32768);
        generated = sh39_assets_codec_outputs(root, canonical) && sh39_assets_codec_outputs(snapshot, produced) && sh39_library_same(canonical, produced) && generated;
        sh39_content_gate_assert(gate, generated, "seven genuinely generated outputs equal complete canonical output hashes");
        checked = sh39_assets_codec_run(gate, "tool assets", snapshot, "--check", 0, "");
        text mutated_path = sh39_workflow_join(snapshot, "compiler/selfhost/source/sh31_icon_data_0.p");
        DBuffer original = sh39_library_read(mutated_path, 131072); DBuffer mutated = d_buffer_create(original.length + 2);
        if original.ok { d_put(mutated, d_buffer_text(original)); d_put(mutated, "\n"); }
        bool mutation = original.ok && mutated.ok && sh39_library_write(mutated_path, mutated);
        DBuffer mutated_hash = d_buffer_create(65); mutation = mutation && cli_workflow_sha256(mutated_path, mutated_hash);
        stale = mutation && sh39_assets_codec_run(gate, "tool assets", snapshot, "--check", 1, "stale generated output: compiler/selfhost/source/sh31_icon_data_0.p") &&
            sh39_hash_matches(mutated_path, d_buffer_text(mutated_hash));
        sh39_content_gate_assert(gate, stale, "stale check fails without repairing or changing the mutated output");
        restored = sh39_assets_codec_run(gate, "tool assets", snapshot, "", 0, "");
        produced.length = 0; restored = sh39_assets_codec_outputs(snapshot, produced) && sh39_library_same(canonical, produced) && restored;
        text master = "icons/design-v1/source/add.png"; text master_path = sh39_workflow_join(snapshot, master);
        bool damaged = sh39_content_gate_write(master_path, "not a PNG\n");
        malformed = damaged && sh39_assets_codec_run(gate, "tool assets", snapshot, "--check", 1, "asset input/codec validation failed");
        produced.length = 0; malformed = sh39_assets_codec_outputs(snapshot, produced) && sh39_library_same(canonical, produced) && malformed;
        bool master_restored = sh39_content_gate_copy(sh39_workflow_join(root, master), master_path);
        sh39_content_gate_assert(gate, malformed && master_restored, "malformed PNG is rejected without publishing outputs; owned master restored");
        text descriptor_path = sh39_workflow_join(snapshot, "icons/design-v1/prompts.json");
        text[3] invalid_descriptors = {"{\"schema\":\"unknown\",\"license\":\"CC0-1.0\",\"assets\":[]}",
            "{\"license\":\"CC0-1.0\",\"assets\":[]}",
            "{\"schema\":\"openc.ui.icon-prompts.v1\",\"license\":\"unknown\",\"assets\":[]}"};
        descriptors = true; usize descriptor_index = 0;
        while descriptor_index < 3 {
            bool installed = sh39_content_gate_write(descriptor_path, invalid_descriptors[descriptor_index]);
            bool rejected = installed && sh39_assets_codec_run(gate, "tool assets", snapshot, "--check", 1,
                "asset descriptor schema/license invalid: icons/design-v1/prompts.json");
            produced.length = 0; rejected = sh39_assets_codec_outputs(snapshot, produced) && sh39_library_same(canonical, produced) && rejected;
            sh39_content_gate_assert(gate, rejected, "unknown/missing schema or license rejected before any output publication");
            descriptors = rejected && descriptors; descriptor_index = descriptor_index + 1;
        }
        descriptor_restored = sh39_content_gate_copy(sh39_workflow_join(root, "icons/design-v1/prompts.json"), descriptor_path);
        final_check = master_restored && descriptor_restored && sh39_assets_codec_run(gate, "tool assets", snapshot, "--check", 0, "");
        arguments = sh39_assets_codec_run(gate, "tool assets", snapshot, "--unknown", 64, "usage: openc tool assets");
        codec_arguments = sh39_assets_codec_run(gate, "tool codec-check", "", "--unknown", 64, "");
        d_buffer_destroy(canonical); d_buffer_destroy(produced); d_buffer_destroy(original); d_buffer_destroy(mutated); d_buffer_destroy(mutated_hash);
    }
    DBuffer after = d_buffer_create(131072); usize final_masters = 0;
    bool immutable = inputs && sh39_assets_codec_inputs(root, snapshot, false, after, final_masters) && sh39_library_same(before, after) &&
        sh39_hash_matches(compiler, d_buffer_text(compiler_hash)) && sh39_hash_matches(process.executable_path(), d_buffer_text(self_hash));
    sh39_content_gate_assert(gate, immutable, "supplied compiler and all original source/fixture/output bindings unchanged");
    bool partial = gate.commands != 12 || !pixels || !compressed || !codec || !descriptors;
    bool passed = inputs && pixels && compressed && codec && generated && checked && stale && restored && malformed && final_check && arguments &&
        codec_arguments && descriptors && descriptor_restored && immutable && !partial && gate.failures == 0 && gate.observations.ok;
    d_put(report, "{\"schema\":\"openc.sh39.assets_codec_gate.v1\",\"gate\":\"sh39-assets-codec\",\"implementation_language\":\"OpenC\",\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(compiler_hash)); d_put(report, ",\"same_image_internal_observers\":"); native_put_bool(report, identified);
    d_put(report, ",\"asset_cases_completed\":"); if pixels { d_put_usize(report, 40); } else { d_put_usize(report, 0); }
    d_put(report, ",\"codec_cases_completed\":"); if codec { d_put_usize(report, 12); } else { d_put_usize(report, 0); }
    d_put(report, ",\"ascii85_cases_completed\":"); if codec { d_put_usize(report, 269); } else { d_put_usize(report, 0); }
    d_put(report, ",\"quoted_safe85_cases_completed\":"); if codec { d_put_usize(report, 269); } else { d_put_usize(report, 0); }
    d_put(report, ",\"compressor_vectors_completed\":"); if compressed { d_put_usize(report, 7); } else { d_put_usize(report, 0); }
    d_put(report, ",\"descriptor_rejections_completed\":"); if descriptors { d_put_usize(report, 3); } else { d_put_usize(report, 0); }
    d_put(report, ",\"commands\":"); d_put_usize(report, gate.commands); d_put(report, ",\"assertions\":"); d_put_usize(report, gate.assertions);
    d_put(report, ",\"failures\":"); d_put_usize(report, gate.failures); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"partial\":"); native_put_bool(report, partial); d_put(report, ",\"python_invoked\":false,\"helper_executable_required\":false,\"observations\":[");
    d_put(report, d_buffer_text(gate.observations)); d_put(report, "],\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool saved = report.ok && sh39_content_gate_write(sh39_workflow_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(compiler_hash); d_buffer_destroy(self_hash); return passed && saved;
}
