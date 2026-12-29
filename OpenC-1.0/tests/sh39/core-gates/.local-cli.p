import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool cli_has_prefix(text value, text prefix) {
    usize value_length = text.byte_length(value);
    usize prefix_length = text.byte_length(prefix);
    if value_length < prefix_length { return false; }
    return text.equal(
        project_slice(value, 0, prefix_length), prefix
    );
}

unsafe text cli_remove_prefix(text value, text prefix) {
    usize prefix_length = text.byte_length(prefix);
    return project_slice(
        value, prefix_length, text.byte_length(value) - prefix_length
    );
}

unsafe i32 build_default_windows(
    text project_path,
    text output_executable,
    text timing_path
) {
    return build_default_windows_options(
        project_path, output_executable, timing_path, true);
}

unsafe i32 build_default_windows_options(
    text project_path, text output_executable,
    text timing_path, bool use_cache
) {
    DBuffer record = d_buffer_create(
        text.byte_length(output_executable) + 32
    );
    d_put(record, output_executable);
    d_put(record, ".build.json");
    if !record.ok {
        d_buffer_destroy(record);
        return 1;
    }
    BuildTimings timings = build_timings_empty();
    timings.emission_mode = 2;
    NativeArtifactOptions options = native_artifact_default_options();
    options.subsystem = project_windows_subsystem(project_path);
    if options.subsystem == 0 {
        io.error("error: project subsystem must be console or windows\n");
        d_buffer_destroy(record);
        return 64;
    }
    DBuffer manifest_path=d_buffer_create(32768);ptr byte manifest_cleanup_owner=reinterpret(ptr byte,&manifest_path);scope d_buffer_destroy_owner(manifest_cleanup_owner);
    if !project_windows_manifest(project_path,manifest_path) {io.error("error: project windows_manifest must be one nonempty path string\n");d_buffer_destroy(record);return 64;}
    options.manifest_path=d_buffer_text(manifest_path);
    DBuffer cache_path = d_buffer_create(text.byte_length(output_executable) + 40);
    ptr byte cache_path_cleanup_owner = reinterpret(ptr byte, &cache_path); scope d_buffer_destroy_owner(cache_path_cleanup_owner);
    if use_cache && cache_path.ok {
        d_put(cache_path, output_executable);
        d_put(cache_path, ".openc-cache/objects");
        if cache_path.ok {
            options.kind = native_artifact_cached_executable();
            options.cache_prefix = d_buffer_text(cache_path);
        }
    }
    i32 result = emit_bootstrap_d_mode_artifact(
        project_path, output_executable, true, true, timings, options
    );
    text build_record = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"FAILED\",\n  \"backend\": \"openc-x64-pe32\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false,\n  \"tinycc_invoked\": false,\n  \"external_assembler_invoked\": false,\n  \"external_linker_invoked\": false\n}\n";
    if result == 0 {
        build_record = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"PASS\",\n  \"backend\": \"openc-x64-pe32\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false,\n  \"tinycc_invoked\": false,\n  \"external_assembler_invoked\": false,\n  \"external_linker_invoked\": false\n}\n";
    }
    status record_written = file.write_text(
        d_buffer_text(record), build_record
    );
    bool timing_written = true;
    if text.byte_length(timing_path) != 0 {
        timing_written = write_build_timings(
            timing_path, timings, result == 0
        );
    }
    d_buffer_destroy(record);
    if !record_written.ok || !timing_written { return 1; }
    return result;
}


