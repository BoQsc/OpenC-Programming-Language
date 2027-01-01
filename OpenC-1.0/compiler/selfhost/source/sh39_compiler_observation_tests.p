import system.memory;
import system.text;

unsafe bool sh39_compiler_observation_contract() {
    text compiler_sha = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text project_sha = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";
    text project = "C:/project 世界/openc.project.json";
    text command = "\"C:/compiler with spaces.exe\" \"build\" \"--project=C:/project 世界/openc.project.json\" \"--output=C:/project 世界/program.exe\" \"--no-cache\"";
    Sh39Capture sample = sh39_capture_create(65536); ptr byte sample_owner = reinterpret(ptr byte, &sample); scope sh39_capture_destroy_owner(sample_owner);
    sample.launched = true; sample.complete = true; sample.guarded_before_execution = true; sample.exit_observed = true;
    sample.exit_code = 0; sample.elapsed_ms = 100; sample.elapsed_ticks = 1000000; sample.ticks_per_second = 10000000;
    sample.peak_private = 2097152; sample.peak_job_private = 3145728; sample.peak_working_set = 4194304; d_put(sample.output, "checked\n");
    DBuffer serialized = d_buffer_create(65536); ptr byte serialized_owner = reinterpret(ptr byte, &serialized); scope d_buffer_destroy_owner(serialized_owner);
    sh39_compiler_observation_json(serialized, command, compiler_sha, project, project_sha, sample);
    if !sh39_compiler_observation_shape(d_buffer_text(serialized), command, compiler_sha, project, project_sha) { return false; }
    Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode original = cd_parse(context, d_buffer_text(serialized));
    text required = "compiler_sha256\0command_sha256\0private_limit_bytes\0job_private_limit_bytes\0working_set_limit_bytes\0command\0guarded_before_execution\0peak_private_bytes\0peak_job_private_bytes\0peak_working_set_bytes\0project\0project_sha256\0exit_observed\0";
    usize index = 0;
    while index < 13 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, sh39_ci_table_value(required, index), cd_new(context, 0, ""));
        DBuffer raw = d_buffer_create(65536); cd_emit(changed, raw);
        bool rejected = raw.ok && !sh39_compiler_observation_shape(d_buffer_text(raw), command, compiler_sha, project, project_sha);
        d_buffer_destroy(raw); if !rejected { return false; } index = index + 1;
    }
    text keys = "partial\0exit_code\0guarded_before_execution\0compiler_sha256\0command_sha256\0private_limit_bytes\0working_set_limit_bytes\0peak_private_bytes\0peak_job_private_bytes\0peak_working_set_bytes\0sample_interval_ms\0elapsed_ticks\0ticks_per_second\0memory_limit_exceeded\0timed_out\0output_exceeded\0complete\0root_only_process_limit\0stdout_bytes\0stderr_bytes\0";
    text values = "true\01\0false\0\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"\0\"cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc\"\0536870912\0134217728\0268435457\0268435457\067108865\0100\00\00\0true\0true\0true\0false\0true\00\01\0";
    index = 0;
    while index < 20 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, sh39_ci_table_value(keys, index), cd_parse(context, sh39_ci_table_value(values, index)));
        DBuffer raw = d_buffer_create(65536); cd_emit(changed, raw);
        bool rejected = raw.ok && !sh39_compiler_observation_shape(d_buffer_text(raw), command, compiler_sha, project, project_sha);
        d_buffer_destroy(raw); if !rejected { return false; } index = index + 1;
    }
    return context.ok && !sh39_compiler_observation_shape(d_buffer_text(serialized), text.concat(command, " --relaxed"), compiler_sha, project, project_sha) &&
        !sh39_compiler_observation_shape(d_buffer_text(serialized), command, compiler_sha, "C:/outside/openc.project.json", project_sha);
}
