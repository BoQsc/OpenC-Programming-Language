import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool migration_environment_contract(ref DBuffer block) {
    text[15] names = {"APPDATA", "COMSPEC", "LOCALAPPDATA", "OPENC_HOME", "OPENC_ROOT", "PATH", "PATHEXT", "PSModulePath", "PYTHONHOME", "PYTHONPATH", "SystemRoot", "TEMP", "TMP", "USERPROFILE", "WINDIR"};
    usize cursor = 0; usize index = 0; usize windows_start = 0; usize windows_bytes = 0;
    while index < 15 {
        text name = names[index]; usize character = 0;
        while character < text.byte_length(name) {
            if cursor + 2 > block.length || *(block.data + cursor) != cast(byte, byte_at_or_zero(name, character)) || *(block.data + cursor + 1) != cast(byte, 0) { return false; }
            cursor = cursor + 2; character = character + 1;
        }
        if cursor + 2 > block.length || *(block.data + cursor) != cast(byte, 61) || *(block.data + cursor + 1) != cast(byte, 0) { return false; }
        cursor = cursor + 2; usize start = cursor;
        while cursor + 2 <= block.length && (*(block.data + cursor) != cast(byte, 0) || *(block.data + cursor + 1) != cast(byte, 0)) { cursor = cursor + 2; }
        if cursor + 2 > block.length { return false; } usize bytes = cursor - start;
        if index == 1 || index == 3 || index == 4 || index == 5 || index == 7 || index == 8 || index == 9 { if bytes != 0 { return false; } }
        else if bytes == 0 { return false; }
        if index == 6 {
            if bytes != 8 { return false; }
            text extension = ".EXE"; character = 0;
            while character < 4 {
                if *(block.data + start + character * 2) != cast(byte, byte_at_or_zero(extension, character)) || *(block.data + start + character * 2 + 1) != cast(byte, 0) { return false; }
                character = character + 1;
            }
        }
        if index == 10 { windows_start = start; windows_bytes = bytes; }
        if index == 14 {
            if bytes != windows_bytes { return false; } character = 0;
            while character < bytes { if *(block.data + start + character) != *(block.data + windows_start + character) { return false; } character = character + 1; }
        }
        cursor = cursor + 2; index = index + 1;
    }
    return block.ok && cursor + 2 == block.length && *(block.data + cursor) == cast(byte, 0) && *(block.data + cursor + 1) == cast(byte, 0);
}

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    Sh39MigrationIsolation value = sh39_migration_isolation_create(process.argument(0));
    bool ready = value.ok && value.profile_created && value.attributes_initialized && value.root_created && value.root_granted;
    bool cleaned = sh39_migration_isolation_end(value);
    Sh39MigrationIsolation existing = sh39_migration_isolation_create(process.argument(0));
    bool rejected = !existing.ok && !existing.root_created && !existing.profile_created;
    bool existing_cleaned = sh39_migration_isolation_end(existing);
    Sh39MigrationIsolation invalid = sh39_migration_isolation_create("");
    bool invalid_rejected = !invalid.ok && !invalid.root_created && !invalid.profile_created;
    bool invalid_cleaned = sh39_migration_isolation_end(invalid);
    DBuffer block = d_buffer_create(65536); ptr byte block_owner = reinterpret(ptr byte, &block); scope d_buffer_destroy_owner(block_owner);
    bool environment = sh39_migration_environment(process.argument(0), block) && migration_environment_contract(block);
    if ready && cleaned && rejected && existing_cleaned && invalid_rejected && invalid_cleaned && environment {
        io.println("migration isolation lifecycle/environment PASS 7 checks"); return 0;
    }
    return 1;
}
