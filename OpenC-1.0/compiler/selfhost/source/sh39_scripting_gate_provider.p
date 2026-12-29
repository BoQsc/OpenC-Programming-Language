import system.file;
import system.memory;
import system.path;
import system.text;

text sh39_scripting_provider_vector(usize index) {
    if index == 0 { return "u64 raw_1 = 0; if text(reinterpret(f64, raw_1)) != \"0.0\" { return 1; }\n"; }
    if index == 1 { return "u64 raw_2 = 1; if text(reinterpret(f64, raw_2)) != \"4.9406564584124659e-324\" { return 2; }\n"; }
    if index == 2 { return "u64 raw_3 = 9223372036854775808; if text(reinterpret(f64, raw_3)) != \"-0.0\" { return 3; }\n"; }
    if index == 3 { return "u64 raw_4 = 9223372036854775809; if text(reinterpret(f64, raw_4)) != \"-4.9406564584124659e-324\" { return 4; }\n"; }
    if index == 4 { return "u64 raw_5 = 4503599627370495; if text(reinterpret(f64, raw_5)) != \"2.2250738585072009e-308\" { return 5; }\n"; }
    if index == 5 { return "u64 raw_6 = 4503599627370496; if text(reinterpret(f64, raw_6)) != \"2.2250738585072009e-308\" { return 6; }\n"; }
    if index == 6 { return "u64 raw_7 = 4607182418800017408; if text(reinterpret(f64, raw_7)) != \"1.0\" { return 7; }\n"; }
    if index == 7 { return "u64 raw_8 = 4608308318706860032; if text(reinterpret(f64, raw_8)) != \"1.25\" { return 8; }\n"; }
    if index == 8 { return "u64 raw_9 = 4591870180066957722; if text(reinterpret(f64, raw_9)) != \"1.0e-1\" { return 9; }\n"; }
    if index == 9 { return "u64 raw_10 = 13831680355561635840; if text(reinterpret(f64, raw_10)) != \"-1.25\" { return 10; }\n"; }
    if index == 10 { return "u64 raw_11 = 4611686018427387904; if text(reinterpret(f64, raw_11)) != \"2.0\" { return 11; }\n"; }
    if index == 11 { return "u64 raw_12 = 4621819117588971520; if text(reinterpret(f64, raw_12)) != \"1.0e1\" { return 12; }\n"; }
    if index == 12 { return "u64 raw_13 = 4652007308841189376; if text(reinterpret(f64, raw_13)) != \"1.0e3\" { return 13; }\n"; }
    if index == 13 { return "u64 raw_14 = 9218868437227405311; if text(reinterpret(f64, raw_14)) != \"1.7976931348623164e308\" { return 14; }\n"; }
    if index == 14 { return "u64 raw_15 = 18442240474082181119; if text(reinterpret(f64, raw_15)) != \"-1.7976931348623164e308\" { return 15; }\n"; }
    if index == 15 { return "u64 raw_16 = 9218868437227405312; if text(reinterpret(f64, raw_16)) != \"inf\" { return 16; }\n"; }
    if index == 16 { return "u64 raw_17 = 18442240474082181120; if text(reinterpret(f64, raw_17)) != \"-inf\" { return 17; }\n"; }
    if index == 17 { return "u64 raw_18 = 9221120237041090561; if text(reinterpret(f64, raw_18)) != \"nan\" { return 18; }\n"; }
    if index == 18 { return "u64 raw_19 = 18444492273895866369; if text(reinterpret(f64, raw_19)) != \"nan\" { return 19; }\n"; }
    if index == 19 { return "u32 raw_20 = 0; if text(reinterpret(f32, raw_20)) != \"0.0\" { return 20; }\n"; }
    if index == 20 { return "u32 raw_21 = 1; if text(reinterpret(f32, raw_21)) != \"1.4012984643248169e-45\" { return 21; }\n"; }
    if index == 21 { return "u32 raw_22 = 2147483648; if text(reinterpret(f32, raw_22)) != \"-0.0\" { return 22; }\n"; }
    if index == 22 { return "u32 raw_23 = 2147483649; if text(reinterpret(f32, raw_23)) != \"-1.4012984643248169e-45\" { return 23; }\n"; }
    if index == 23 { return "u32 raw_24 = 8388607; if text(reinterpret(f32, raw_24)) != \"1.1754942106924415e-38\" { return 24; }\n"; }
    if index == 24 { return "u32 raw_25 = 8388608; if text(reinterpret(f32, raw_25)) != \"1.1754943508222872e-38\" { return 25; }\n"; }
    if index == 25 { return "u32 raw_26 = 1065353216; if text(reinterpret(f32, raw_26)) != \"1.0\" { return 26; }\n"; }
    if index == 26 { return "u32 raw_27 = 1067450368; if text(reinterpret(f32, raw_27)) != \"1.25\" { return 27; }\n"; }
    if index == 27 { return "u32 raw_28 = 1036831949; if text(reinterpret(f32, raw_28)) != \"1.0000000149011611e-1\" { return 28; }\n"; }
    if index == 28 { return "u32 raw_29 = 3214934016; if text(reinterpret(f32, raw_29)) != \"-1.25\" { return 29; }\n"; }
    if index == 29 { return "u32 raw_30 = 2139095039; if text(reinterpret(f32, raw_30)) != \"3.4028234663852878e38\" { return 30; }\n"; }
    if index == 30 { return "u32 raw_31 = 4286578687; if text(reinterpret(f32, raw_31)) != \"-3.4028234663852878e38\" { return 31; }\n"; }
    if index == 31 { return "u32 raw_32 = 2139095040; if text(reinterpret(f32, raw_32)) != \"inf\" { return 32; }\n"; }
    if index == 32 { return "u32 raw_33 = 4286578688; if text(reinterpret(f32, raw_33)) != \"-inf\" { return 33; }\n"; }
    if index == 33 { return "u32 raw_34 = 2143289345; if text(reinterpret(f32, raw_34)) != \"nan\" { return 34; }\n"; }
    if index == 34 { return "u32 raw_35 = 4290772993; if text(reinterpret(f32, raw_35)) != \"nan\" { return 35; }\n"; }
    return "";
}

unsafe bool sh39_scripting_provider(text compiler, text directory, bool coff, ref Sh28Host host, ref DBuffer observations) {
    if !sh39_scripting_mkdir(host, directory) { return false; }
    DBuffer source = d_buffer_create(32768);
    d_put(source, "i32 main() { unsafe {\n");
    usize index = 0;
    while index < 35 { d_put(source, sh39_scripting_provider_vector(index)); index = index + 1; }
    d_put(source, "} return 0; }\n");
    text source_path = sh39_workflow_join(directory, "core.p");
    text project = sh39_workflow_join(directory, "openc.project.json");
    DBuffer manifest = d_buffer_create(32768);
    d_put(manifest, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"application.core\":[");
    cli_json_text(manifest, "core.p"); d_put(manifest, "]}}");
    bool okay = source.ok && manifest.ok && sh39_write_new(source_path, d_buffer_text(source)) && sh39_write_new(project, d_buffer_text(manifest));
    text program = sh39_workflow_join(directory, "program.exe");
    DBuffer command = d_buffer_create(32768);
    if coff {
        sh39_scripting_command(command, compiler, "artifact");
        cli_workflow_command_named_argument(command, "--project=", project);
        d_put(command, " --kind=module-coff-set");
        cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "objects"));
        cli_workflow_command_named_argument(command, "--linked-exe=", program);
    } else {
        sh39_scripting_command(command, compiler, "build");
        cli_workflow_command_named_argument(command, "--project=", project);
        cli_workflow_command_named_argument(command, "--output=", program);
        d_put(command, " --no-cache");
    }
    DBuffer empty = d_buffer_create(1);
    Sh39ScriptObservation built = sh39_scripting_observe(host, d_buffer_text(command), directory, "build", empty, "", 120000);
    sh39_scripting_put_observation(observations, d_buffer_text(command), built);
    okay = okay && command.ok && built.guarded && built.exit_code == 0 && sh39_scripting_exists(host, program);
    sh39_scripting_observation_free(built);
    if okay {
        text alone = sh39_workflow_join(directory, "alone");
        bool alone_created = sh39_scripting_mkdir(host, alone);
        text copied = sh39_workflow_join(alone, "program.exe");
        okay = alone_created && sh39_snapshot_file(program, copied, true);
        command.length = 0; sh39_scripting_command(command, copied, "");
        Sh39ScriptObservation executed = sh39_scripting_observe(host, d_buffer_text(command), alone, "execution", empty, "", 120000);
        d_put(observations, ","); sh39_scripting_put_observation(observations, d_buffer_text(command), executed);
        okay = okay && command.ok && executed.guarded && executed.exit_code == 0 && executed.stdout.length == 0 && executed.stderr.length == 0;
        sh39_scripting_observation_free(executed);
    }
    d_buffer_destroy(empty); d_buffer_destroy(command); d_buffer_destroy(manifest); d_buffer_destroy(source);
    return okay && observations.ok && sh39_scripting_provider_vector(35) == "";
}
