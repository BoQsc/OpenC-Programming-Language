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
    text[13] required = {"compiler_sha256", "command_sha256", "private_limit_bytes", "job_private_limit_bytes", "working_set_limit_bytes", "command", "guarded_before_execution", "peak_private_bytes", "peak_job_private_bytes", "peak_working_set_bytes", "project", "project_sha256", "exit_observed"};
    usize index = 0;
    while index < 13 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, required[index], cd_new(context, 0, ""));
        DBuffer raw = d_buffer_create(65536); cd_emit(changed, raw);
        bool rejected = raw.ok && !sh39_compiler_observation_shape(d_buffer_text(raw), command, compiler_sha, project, project_sha);
        d_buffer_destroy(raw); if !rejected { return false; } index = index + 1;
    }
    text[20] keys = {"partial", "exit_code", "guarded_before_execution", "compiler_sha256", "command_sha256", "private_limit_bytes", "working_set_limit_bytes", "peak_private_bytes", "peak_job_private_bytes", "peak_working_set_bytes", "sample_interval_ms", "elapsed_ticks", "ticks_per_second", "memory_limit_exceeded", "timed_out", "output_exceeded", "complete", "root_only_process_limit", "stdout_bytes", "stderr_bytes"};
    text[20] values = {"true", "1", "false", "\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"", "\"cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc\"", "536870912", "134217728", "268435457", "268435457", "67108865", "100", "0", "0", "true", "true", "true", "false", "true", "0", "1"};
    index = 0;
    while index < 20 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, keys[index], cd_parse(context, values[index]));
        DBuffer raw = d_buffer_create(65536); cd_emit(changed, raw);
        bool rejected = raw.ok && !sh39_compiler_observation_shape(d_buffer_text(raw), command, compiler_sha, project, project_sha);
        d_buffer_destroy(raw); if !rejected { return false; } index = index + 1;
    }
    return context.ok && !sh39_compiler_observation_shape(d_buffer_text(serialized), text.concat(command, " --relaxed"), compiler_sha, project, project_sha) &&
        !sh39_compiler_observation_shape(d_buffer_text(serialized), command, compiler_sha, "C:/outside/openc.project.json", project_sha);
}
