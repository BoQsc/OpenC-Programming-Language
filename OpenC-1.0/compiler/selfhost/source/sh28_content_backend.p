import system.text;

// SH-28 extends the canonical runtime data area from 96 to 128 bytes.
// +96 is the process-owned 3072-byte table pointer; +104 is an aligned
// qword lock (0 free, 1 held). +112 is optional Shell32 ownership/release
// state; +120 caches the immutable USER32 context resolver. Slots 0..95 retain their SH-27 meanings
// in native images and module COFF links.
unsafe void sh28_content_native_lock(ref NativeFunction function) {
    native_data_address(function, 104, 10);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1));
    usize retry = function.code.bytes.length;
    // PAUSE reduces speculative execution and cache pressure under contention.
    x64_emit_u8(function.code, 243); x64_emit_u8(function.code, 144);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    native_atomic_compare_exchange_r10_r11(function);
    native_atomic_retry(function, retry);
    // LOCK CMPXCHG provides the acquire barrier on the supported x86-64 target.
}

unsafe void sh28_content_native_unlock(ref NativeFunction function) {
    native_data_address(function, 104, 10);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    // An aligned qword store is atomic and has release ordering on x86-64.
    // No target other than Win64 x86-64 is claimed by this emitter.
    x64_mov_memory_r64(function.code, 10, 0, 0);
}

unsafe void sh28_content_native_acquire(ref NativeFunction function, usize result) {
    sh28_content_native_lock(function);
    native_data_address(function, 96, 10);
    x64_mov_r64_memory(function.code, 0, 10, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
    x64_emit_u8(function.code, 192);
    usize ready = native_skip(function.code, 5);
    // The existing tracked allocator uses HEAP_ZERO_MEMORY and returns a
    // 16-byte aligned payload. Initialization happens under the same lock as
    // later content publication, so only one table is allocated per image.
    x64_mov_r64_imm64(function.code, 8, cast(u64, 3072));
    native_heap_allocate_named_r8(function,
        "fatal[OPENC-NATIVE-ALLOC-BUDGET]: SH28 content cache allocation failed\n");
    native_data_address(function, 96, 10);
    x64_mov_memory_r64(function.code, 10, 0, 0);
    native_skip_end(function.code, ready);
    native_store(function, result, 0);
    // Return with the lock held. sh28_content_read releases it on every
    // nonfatal path; allocation failure terminates the complete process.
}

unsafe bool sh28_content_native_intrinsic(
    ref IrContext context, ref DCompilerCallSpan call_span,
    ref NativeFunction function, usize instruction, usize result
) {
    bool acquire = native_compiler_span_is(call_span, "sh38_content_cache_acquire");
    bool release = native_compiler_span_is(call_span, "sh28_content_cache_release");
    if !acquire && !release { return false; }
    if d_operand_count(context, instruction) != 0 {
        function.code.ok = false;
        return true;
    }
    if acquire { sh28_content_native_acquire(function, result); }
    else { sh28_content_native_unlock(function); }
    return true;
}
