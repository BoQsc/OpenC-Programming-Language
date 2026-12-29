import system.text;

usize sh39_files_count(bool legacy) { if legacy { return 19; } return 21; }

text sh39_files_name(bool legacy, usize index) {
    if legacy {
        if index == 0 { return "process-path-scratch"; }
        if index == 1 { return "process-exit"; }
        if index == 2 { return "chunk-input"; }
        if index == 3 { return "execution-environment"; }
        if index == 4 { return "directory-invalid-path"; }
        if index == 5 { return "utf16-errors"; }
        if index == 6 { return "float-specials"; }
        if index == 7 { return "integers"; }
        if index == 8 { return "float-display"; }
        if index == 9 { return "unicode-text"; }
        if index == 10 { return "bytes"; }
        if index == 11 { return "line-input"; }
        if index == 12 { return "invalid-input"; }
        if index == 13 { return "empty-input"; }
        if index == 14 { return "line-limit"; }
        if index == 15 { return "environment"; }
        if index == 16 { return "file-copy-atomic-path"; }
        if index == 17 { return "file-temporary-owned-roundtrip"; }
        if index == 18 { return "filesystem"; }
    } else {
        if index == 0 { return "temporary-roundtrip"; }
        if index == 1 { return "temporary-exclusivity"; }
        if index == 2 { return "temporary-missing"; }
        if index == 3 { return "temporary-denied"; }
        if index == 4 { return "temporary-invalid-paths"; }
        if index == 5 { return "temporary-repeated-cleanup"; }
        if index == 6 { return "copy-unicode-binary"; }
        if index == 7 { return "copy-empty"; }
        if index == 8 { return "copy-limit"; }
        if index == 9 { return "copy-limit-preserves"; }
        if index == 10 { return "copy-collision"; }
        if index == 11 { return "copy-overwrite"; }
        if index == 12 { return "copy-missing-source"; }
        if index == 13 { return "copy-missing-parent"; }
        if index == 14 { return "copy-denied-source"; }
        if index == 15 { return "copy-denied-destination"; }
        if index == 16 { return "copy-locked-source"; }
        if index == 17 { return "copy-same-path"; }
        if index == 18 { return "copy-alias"; }
        if index == 19 { return "copy-repeated-cleanup"; }
        if index == 20 { return "copy-invalid-paths"; }
    }
    return "";
}

text sh39_files_fixture(bool legacy, usize index) {
    if legacy {
        if index == 0 { return "tests/sh28_core_differential/sh37_process-path-scratch.p"; }
        if index == 1 { return "tests/sh28_core_differential/sh37_process-exit.p"; }
        if index == 2 { return "tests/sh28_core_differential/sh37_chunk-input.p"; }
        if index == 3 { return "tests/sh28_core_differential/sh37_execution-environment.p"; }
        if index == 4 { return "tests/sh28_core_differential/sh37_directory-invalid-path.p"; }
        if index == 5 { return "tests/sh28_core_differential/sh37_utf16-errors.p"; }
        if index == 6 { return "tests/sh28_core_differential/sh37_float-specials.p"; }
        if index == 7 { return "tests/sh28_core_differential/sh37_integers.p"; }
        if index == 8 { return "tests/sh28_core_differential/sh37_float-display.p"; }
        if index == 9 { return "tests/sh28_core_differential/sh37_unicode-text.p"; }
        if index == 10 { return "tests/sh28_core_differential/sh37_bytes.p"; }
        if index == 11 { return "tests/sh28_core_differential/sh37_line-input.p"; }
        if index == 12 { return "tests/sh39/gates/files_sh37_invalid-input.p"; }
        if index == 13 { return "tests/sh28_core_differential/sh37_empty-input.p"; }
        if index == 14 { return "tests/sh28_core_differential/sh37_line-limit.p"; }
        if index == 15 { return "tests/sh39/gates/files_sh37_environment.p"; }
        if index == 16 { return "tests/sh28_core_differential/sh37_file-copy-atomic-path.p"; }
        if index == 17 { return "tests/sh28_core_differential/sh37_file-temporary-owned-roundtrip.p"; }
        if index == 18 { return "tests/sh28_core_differential/sh37_filesystem.p"; }
    } else {
        if index == 0 { return "tests/sh39/gates/files_sh38_temporary-roundtrip.p"; }
        if index == 1 { return "tests/sh39/gates/files_sh38_temporary-exclusivity.p"; }
        if index == 2 { return "tests/sh39/gates/files_sh38_temporary-missing.p"; }
        if index == 3 { return "tests/sh39/gates/files_sh38_temporary-denied.p"; }
        if index == 4 { return "tests/sh39/gates/files_sh38_temporary-invalid-paths.p"; }
        if index == 5 { return "tests/sh39/gates/files_sh38_temporary-repeated-cleanup.p"; }
        if index == 6 { return "tests/sh39/gates/files_sh38_copy-unicode-binary.p"; }
        if index == 7 { return "tests/sh39/gates/files_sh38_copy-empty.p"; }
        if index == 8 { return "tests/sh39/gates/files_sh38_copy-limit.p"; }
        if index == 9 { return "tests/sh39/gates/files_sh38_copy-limit-preserves.p"; }
        if index == 10 { return "tests/sh39/gates/files_sh38_copy-collision.p"; }
        if index == 11 { return "tests/sh39/gates/files_sh38_copy-overwrite.p"; }
        if index == 12 { return "tests/sh39/gates/files_sh38_copy-missing-source.p"; }
        if index == 13 { return "tests/sh39/gates/files_sh38_copy-missing-parent.p"; }
        if index == 14 { return "tests/sh39/gates/files_sh38_copy-denied-source.p"; }
        if index == 15 { return "tests/sh39/gates/files_sh38_copy-denied-destination.p"; }
        if index == 16 { return "tests/sh39/gates/files_sh38_copy-locked-source.p"; }
        if index == 17 { return "tests/sh39/gates/files_sh38_copy-same-path.p"; }
        if index == 18 { return "tests/sh39/gates/files_sh38_copy-alias.p"; }
        if index == 19 { return "tests/sh39/gates/files_sh38_copy-repeated-cleanup.p"; }
        if index == 20 { return "tests/sh39/gates/files_sh38_copy-invalid-paths.p"; }
    }
    return "";
}

text sh39_files_fixture_sha256(bool legacy, usize index) {
    if legacy {
        if index == 0 { return "a86a938ceb9a65b68979c9508fcb70316753ab7a16a6571551f84a85d1421991"; }
        if index == 1 { return "d9ef6dcfaa59bfda64fdc118224f77352b4e75823147bd2eec2f81cdd14bf7b4"; }
        if index == 2 { return "5ea2eb836a92f3320eb4ea208060896e004de946896c2606e4572c317f74121d"; }
        if index == 3 { return "775b72a0d43a658680860dfe93976d90bc52454c1f819b1d8084e08318c231f4"; }
        if index == 4 { return "8a889ae7c391f81b8f9d9d79511eba552c2ae41ca687fef26e1e618fd9068047"; }
        if index == 5 { return "6a4d6a09de9ec6e66a54dcbf6dae0074378ed11776ba0db44e87e7938d60b15c"; }
        if index == 6 { return "a730cbb15cc19155808475111d15a2cd736650307130d8c6299575fabe5e47ae"; }
        if index == 7 { return "8c5d329927fc3eaf36aa7c5bcf8f63baf4d883bac9f4b9fd4e431f4568d9995b"; }
        if index == 8 { return "1fcb4079e27aa4184385aebe7842e1f7e430c2825fae442ced5ee40052610149"; }
        if index == 9 { return "2ecf0b42d28a3a7d6107062a475c75ba43994786edb9b90f102cc9870a887071"; }
        if index == 10 { return "d9b2935611e0ba07b314827236fa8dc477acb8185bc531cec2e98081afa21f8c"; }
        if index == 11 { return "5a59fb420ea690cc3d9bf5dc595b9d8df753f77984c8e289c13d2b314e3e98d8"; }
        if index == 12 { return "55140b5531c1139ddffce446f3ca6a9b42e22a3723744a91c6fea5520d00aeed"; }
        if index == 13 { return "55140b5531c1139ddffce446f3ca6a9b42e22a3723744a91c6fea5520d00aeed"; }
        if index == 14 { return "55140b5531c1139ddffce446f3ca6a9b42e22a3723744a91c6fea5520d00aeed"; }
        if index == 15 { return "6a21ec55d91e1f105db0c60beeaf22bb9dfe061a1144934e48d43bc7f9887c24"; }
        if index == 16 { return "3692304014fe20aeff243a075ac9e98b4a49926253e22e61b564b34e4eba4cd6"; }
        if index == 17 { return "cb0b640ef013613dbce0efb58ca5007d860dc8facd27896ecbbae6de3f4b76ea"; }
        if index == 18 { return "5395b18bdcf2aab5c407d7f30a374ab2b3bc7d43e601434341a58ff426dd0b5f"; }
    } else {
        if index == 0 { return "56afe040a32aef01bd6037ab26947a2f8b251778bfed25b84f7cc3b5645ee567"; }
        if index == 1 { return "4b745a69ea2af8aa974e4faa2d2fd086aa605b2c1d7e92d5615865951e4f0a57"; }
        if index == 2 { return "441e998cae84d61da712f5ef46d429c0e651fc9274b729d62cbf211f30cd7cd2"; }
        if index == 3 { return "48574a779280f65c2cb39d9fc2de778f20a52b0d5b5d200b6940f167c3a5036e"; }
        if index == 4 { return "2b4b3f72a07524f0486fb385d66864d2e41299b794adf5b0b90def8bf01f1c0f"; }
        if index == 5 { return "e350bdb0a1379105b01c731f66fa973299485543bd8ff67a9b6707ff396c12d6"; }
        if index == 6 { return "e01eb187b902eb18799ee352f6c5b790b340b5c385d21f4fffe4601963375d01"; }
        if index == 7 { return "f64c9053034d3304ef6e59c359fbfc2d5c4f79f60d654bd77c12f6fa4ac095d4"; }
        if index == 8 { return "c37eb3cf8850335ba9a7b1e8a6aa41860c769af112ff860ac15ed30779bb0ddc"; }
        if index == 9 { return "9404e2f47152f404b179daeb84612b4d465578fc4f5bb5129e52f01298164993"; }
        if index == 10 { return "8a6108a78517c7a26cfb38bc70f50e3bbb4448baa062688486c8c3ef3d686df9"; }
        if index == 11 { return "3d6df297eb697828f3315d518cacc1724991cd88e4d123336d3fc98bd50f695d"; }
        if index == 12 { return "b7e4f04b99ae4eb439a9ad320022e80e6a337dafa61a04a17eb5a4fb08161c2e"; }
        if index == 13 { return "366a326b7feab2cfbf5c75a033b3c2e0b3df68075317ec651df84f2e733d230b"; }
        if index == 14 { return "328e4233896102bf430c1159cab889a22485c79dbb01e7ba4fdfb6179db9a413"; }
        if index == 15 { return "da97406862666f4da97e6e9d4ae45a25828621aa910ad18bef2333a3c1bb5d8c"; }
        if index == 16 { return "b9d52d7899223fd8716e1135a745099b19fb7275d7e0f2e3b0c34b4981b38bfc"; }
        if index == 17 { return "825f1b9d9883237927f192db7065aec63fd01e3b24c6d7d9ad86df60fbe8c573"; }
        if index == 18 { return "f4b5b03e3974e4cdc5b2c79be43def12c9861f2ec3d51d50ffdf42c273555ed7"; }
        if index == 19 { return "4fef802e75f191d2001fdfc5e0675062246757faa3b363cecb1448785b37105d"; }
        if index == 20 { return "55128caf05cfcafa9791f49bdbcdd480a27fee3c03a3b7c60e360c994ebf3e94"; }
    }
    return "";
}

text sh39_files_expected(bool legacy, usize index) {
    if legacy {
        if index == 0 { return "paths-ok\n"; }
        if index == 1 { return "exit\n"; }
        if index == 2 { return "chunk\0bytes"; }
        if index == 3 { return "🙂\nlast\nfirst\n2\n"; }
        if index == 4 { return "2\n2\n"; }
        if index == 5 { return "3\n2\n"; }
        if index == 6 { return "nan\ninf\n-inf\n"; }
        if index == 7 { return "18446744073709551615\n-9223372036854775808\n2\n2\n1\n"; }
        if index == 8 { return "1.25\n1.25\n-0.0\n"; }
        if index == 9 { return "世界🙂\n世界🙂\n🙂\n5\n1\nA🙂世界\n"; }
        if index == 10 { return "65\n2\n2\n"; }
        if index == 11 { return "prompt>世界🙂\n\nlast\n1\n"; }
        if index == 12 { return "3\n"; }
        if index == 13 { return "1\n"; }
        if index == 14 { return "2\n"; }
        if index == 15 { return "value 世界🙂\n1\n"; }
        if index == 16 { return "copy Україна 🙂\ntrue true\ntrue true\ntrue true\nreplacement 世界🙂\n"; }
        if index == 17 { return "temporary 世界🙂\n"; }
        if index == 18 { return "first.txt\n18\nsecond.txt\n1\nmissing rejected\n"; }
    } else {
        if index == 0 { return "temporary-roundtrip-ok\n"; }
        if index == 1 { return "temporary-exclusivity-ok\n"; }
        if index == 2 { return "temporary-missing-ok\n"; }
        if index == 3 { return "temporary-denied-ok\n"; }
        if index == 4 { return "temporary-invalid-paths-ok\n"; }
        if index == 5 { return "temporary-repeated-cleanup-ok\n"; }
        if index == 6 { return "copy-unicode-binary-ok\n"; }
        if index == 7 { return "copy-empty-ok\n"; }
        if index == 8 { return "copy-limit-ok\n"; }
        if index == 9 { return "copy-limit-preserves-ok\n"; }
        if index == 10 { return "copy-collision-ok\n"; }
        if index == 11 { return "copy-overwrite-ok\n"; }
        if index == 12 { return "copy-missing-source-ok\n"; }
        if index == 13 { return "copy-missing-parent-ok\n"; }
        if index == 14 { return "copy-denied-source-ok\n"; }
        if index == 15 { return "copy-denied-destination-ok\n"; }
        if index == 16 { return "copy-locked-source-ok\n"; }
        if index == 17 { return "copy-same-path-ok\n"; }
        if index == 18 { return "copy-alias-ok\n"; }
        if index == 19 { return "copy-repeated-cleanup-ok\n"; }
        if index == 20 { return "copy-invalid-paths-ok\n"; }
    }
    return "";
}

text sh39_files_public_calls(bool legacy, usize index) {
    if legacy {
        if index == 0 { return "[[\"io\",\"println\"],[\"process\",\"current_directory\"],[\"process\",\"executable_directory\"],[\"process\",\"executable_path\"]]"; }
        if index == 1 { return "[[\"io\",\"println\"],[\"process\",\"exit\"]]"; }
        if index == 2 { return "[[\"io\",\"read_chunk\"],[\"io\",\"write_chunk\"],[\"memory\",\"allocate\"],[\"memory\",\"bytes_destroy\"]]"; }
        if index == 3 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"memory\",\"bytes_destroy\"],[\"process\",\"environment\"],[\"process\",\"execute\"],[\"text\",\"decode_utf8\"]]"; }
        if index == 4 { return "[[\"file\",\"info\"],[\"file\",\"open_directory\"],[\"io\",\"print\"],[\"io\",\"println\"]]"; }
        if index == 5 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"memory\",\"allocate\"],[\"memory\",\"bytes_destroy\"],[\"memory\",\"set_byte\"],[\"text\",\"decode_utf16\"]]"; }
        if index == 6 { return "[[\"io\",\"println\"],[\"text\",\"format_f64\"]]"; }
        if index == 7 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"text\",\"format_i64\"],[\"text\",\"format_u64\"],[\"text\",\"parse_i64\"],[\"text\",\"parse_u64\"]]"; }
        if index == 8 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"text\",\"format_f64\"]]"; }
        if index == 9 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"memory\",\"bytes_destroy\"],[\"text\",\"concat\"],[\"text\",\"decode_utf16\"],[\"text\",\"encode_utf16\"],[\"text\",\"find\"],[\"text\",\"slice\"],[\"text\",\"trim\"]]"; }
        if index == 10 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"memory\",\"allocate\"],[\"memory\",\"byte_at\"],[\"memory\",\"bytes_destroy\"],[\"memory\",\"set_byte\"]]"; }
        if index == 11 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"io\",\"read_line\"]]"; }
        if index == 12 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"io\",\"read_line\"]]"; }
        if index == 13 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"io\",\"read_line\"]]"; }
        if index == 14 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"io\",\"read_line\"]]"; }
        if index == 15 { return "[[\"io\",\"print\"],[\"io\",\"println\"],[\"process\",\"environment\"]]"; }
        if index == 16 { return "[[\"file\",\"copy\"],[\"file\",\"read_text\"],[\"file\",\"write_text\"],[\"io\",\"print\"],[\"io\",\"println\"],[\"text\",\"equal\"]]"; }
        if index == 17 { return "[[\"file\",\"close\"],[\"file\",\"flush\"],[\"file\",\"read_text\"],[\"file\",\"rename\"],[\"file\",\"temporary\"],[\"file\",\"write_all\"],[\"io\",\"println\"]]"; }
        if index == 18 { return "[[\"file\",\"close_directory\"],[\"file\",\"create_directory\"],[\"file\",\"info\"],[\"file\",\"next_entry\"],[\"file\",\"open_directory\"],[\"file\",\"remove\"],[\"file\",\"rename\"],[\"file\",\"write_text\"],[\"io\",\"print\"],[\"io\",\"println\"]]"; }
    } else {
        if index == 0 { return "[[\"file\",\"read_text\"],[\"file\",\"remove\"],[\"file\",\"write_text\"]]"; }
        if index == 1 { return "[[\"file\",\"remove\"]]"; }
        if index == 2 { return "[[\"file\",\"close\"],[\"file\",\"temporary\"]]"; }
        if index == 3 { return "[[\"file\",\"close\"],[\"file\",\"temporary\"]]"; }
        if index == 4 { return "[[\"file\",\"close\"],[\"file\",\"temporary\"],[\"process\",\"argument\"]]"; }
        if index == 5 { return "[[\"file\",\"remove\"]]"; }
        if index == 6 { return "[[\"file\",\"copy\"]]"; }
        if index == 7 { return "[[\"file\",\"copy\"]]"; }
        if index == 8 { return "[[\"file\",\"copy\"]]"; }
        if index == 9 { return "[[\"file\",\"copy\"]]"; }
        if index == 10 { return "[[\"file\",\"copy\"]]"; }
        if index == 11 { return "[[\"file\",\"copy\"]]"; }
        if index == 12 { return "[[\"file\",\"copy\"]]"; }
        if index == 13 { return "[[\"file\",\"copy\"]]"; }
        if index == 14 { return "[[\"file\",\"copy\"]]"; }
        if index == 15 { return "[[\"file\",\"copy\"]]"; }
        if index == 16 { return "[[\"file\",\"copy\"]]"; }
        if index == 17 { return "[[\"file\",\"copy\"]]"; }
        if index == 18 { return "[[\"file\",\"copy\"]]"; }
        if index == 19 { return "[[\"file\",\"copy\"]]"; }
        if index == 20 { return "[[\"process\",\"argument\"]]"; }
    }
    return "";
}

text sh39_files_authority(bool legacy) { if legacy { return "compiler/selfhost/verify_sh37_libraries.py"; } return "compiler/selfhost/verify_sh38_files.py"; }

text sh39_files_authority_sha256(bool legacy) { if legacy { return "e9f2a55702c43d0b54960426b3aab02c3d34d33ec63297cfdc3815990e6f3bb7"; } return "60fff3d707f46e7334e2054f0bbe3b0ee0d283a3db0a3bf0e7c6f317f54db52b"; }

text sh39_files_helper_sha256() { return "33cba11b53fa335c93d933c76d94b1bc39aad41bf7b371421a3c709c9641d85f"; }

text sh39_files_original_fixture_sha256(bool legacy, usize index) {
    if legacy {
        if index == 3 { return "359faf4c6d768cebe6cde723eb8861093b6d4bff18f7c253a4574fbfdd135297"; }
        if index == 4 { return "b8de7b8991b349647cfd0e35264876948059a311a878fb377ac0a526633f4932"; }
        return "";
    }
    if index == 2 { return "f1541f455c7eb4a4fcf742f59a75f0569a5f971da47a58c4d96dca4856f73ab2"; }
    if index == 3 { return "3402b64920758f618fe87c288061d6b7b88cc25c458dba8eff81abe3aceb534b"; }
    if index == 4 { return "96727f89440d831b991da1bd709c37dd021590becec684616ed4d6cd6c6a241c"; }
    return "";
}

text sh39_files_cleanup_insertion(usize index, usize clause) {
    if (index == 2 || index == 3) && clause == 0 { return "if rejected.ok { file.close(absent); return 1; }\n"; }
    if index == 4 {
        if clause == 0 { return "if empty_status.ok { file.close(empty); return 1; } "; }
        if clause == 1 { return "if nul_status.ok { file.close(nul); return 2; } "; }
        if clause == 2 { return "if wildcard_status.ok { file.close(wildcard); return 3; } "; }
        if clause == 3 { return "if device_status.ok { file.close(device); return 4; } "; }
        if clause == 4 { return "if oversized_status.ok { file.close(oversized); return 5; } "; }
    }
    return "";
}

unsafe bool sh39_files_fixture_migration(bool legacy, usize index, ref DBuffer source) {
    text original = sh39_files_original_fixture_sha256(legacy, index); if original == "" { return true; }
    usize required = 1; if !legacy && index == 4 { required = 5; }
    DBuffer restored = d_buffer_create(source.length + 1); usize cursor = 0; usize found = 0; text bytes = d_buffer_text(source);
    while cursor < source.length {
        text insertion = sh39_files_cleanup_insertion(index, found);
        if legacy && index == 3 { insertion = "if rejected.ok { scope memory.bytes_destroy(absent_output); scope memory.bytes_destroy(absent_errors); return 6; }\n"; }
        if legacy && index == 4 { insertion = "if opened.ok { scope file.close_directory(directory); return 6; } "; }
        if found < required && insertion != "" && starts_with_ascii(bytes, cursor, insertion) { cursor = cursor + text.byte_length(insertion); found = found + 1; }
        else { d_put_byte(restored, byte_at_or_zero(bytes, cursor)); cursor = cursor + 1; }
    }
    DBuffer digest = d_buffer_create(65); if restored.ok { winmd_sha256_hex(restored.data, restored.length, digest); }
    bool okay = source.ok && restored.ok && found == required && digest.ok && d_buffer_text(digest) == original;
    d_buffer_destroy(digest); d_buffer_destroy(restored); return okay;
}
