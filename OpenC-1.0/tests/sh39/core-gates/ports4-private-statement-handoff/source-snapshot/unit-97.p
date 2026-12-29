import system.memory;
import system.text;

struct Sh39ContentEnvironment {
    usize kernel;
    ptr byte path;
    ptr byte home;
    ptr byte root;
    bool changed;
}

unsafe bool sh39_content_gate_env_set(usize kernel, text name, ptr byte value) {
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return false; }
    usize function = sh39_content_gate_export(kernel, "SetEnvironmentVariableW");
    bool set = function != 0 && sh39_content_gate_call(function, 2, sh28_platform_word(wide), sh28_platform_word(value), 0, 0, 0, 0) != 0;
    memory.free(wide); return set;
}

unsafe ptr byte sh39_content_gate_env_get(usize kernel, text name) {
    ptr byte wide = sh28_platform_utf16(name); ptr byte value = memory.alloc(65536);
    if wide == null || value == null { memory.free(wide); memory.free(value); return null; }
    usize function = sh39_content_gate_export(kernel, "GetEnvironmentVariableW");
    usize count = sh39_content_gate_call(function, 3, sh28_platform_word(wide), sh28_platform_word(value), 32768, 0, 0, 0);
    memory.free(wide);
    if count == 0 { *value = cast(byte, 0); *(value + 1) = cast(byte, 0); }
    if count >= 32768 { memory.free(value); return null; }
    return value;
}

unsafe void sh39_content_gate_environment_restore(ptr byte owner) {
    ref Sh39ContentEnvironment saved = *reinterpret(ptr Sh39ContentEnvironment, owner);
    if saved.changed {
        ptr byte path = saved.path; ptr byte home = saved.home; ptr byte root = saved.root;
        if path != null && *path == cast(byte, 0) && *(path + 1) == cast(byte, 0) { path = null; }
        if home != null && *home == cast(byte, 0) && *(home + 1) == cast(byte, 0) { home = null; }
        if root != null && *root == cast(byte, 0) && *(root + 1) == cast(byte, 0) { root = null; }
        sh39_content_gate_env_set(saved.kernel, "PATH", path); sh39_content_gate_env_set(saved.kernel, "OPENC_HOME", home); sh39_content_gate_env_set(saved.kernel, "OPENC_ROOT", root);
    }
    memory.free(saved.path); memory.free(saved.home); memory.free(saved.root);
    sh28_platform_library_close(saved.kernel);
}

unsafe bool sh39_content_gate_environment(ref Sh39ContentEnvironment saved) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    saved.kernel = kernel; saved.path = sh39_content_gate_env_get(kernel, "PATH"); saved.home = sh39_content_gate_env_get(kernel, "OPENC_HOME"); saved.root = sh39_content_gate_env_get(kernel, "OPENC_ROOT");
    if saved.path == null || saved.home == null || saved.root == null { return false; }
    ptr byte system = memory.alloc(65536); if system == null { return false; } scope memory.free(system);
    usize function = sh39_content_gate_export(kernel, "GetSystemDirectoryW");
    usize count = sh39_content_gate_call(function, 2, sh28_platform_word(system), 32768, 0, 0, 0, 0);
    if count == 0 || count >= 32768 { return false; }
    saved.changed = true;
    return sh39_content_gate_env_set(kernel, "PATH", system) && sh39_content_gate_env_set(kernel, "OPENC_HOME", null) && sh39_content_gate_env_set(kernel, "OPENC_ROOT", null);
}
