import system.io;
i32 main() {
    io.print(cast(i8,-1)); io.print(":"); io.print(cast(i16,-2)); io.print(":");
    io.print(cast(i32,-3)); io.print(":"); io.print(cast(i64,-4)); io.print(":");
    io.print(cast(u8,1)); io.print(":"); io.print(cast(u16,2)); io.print(":");
    io.print(cast(u32,3)); io.print(":"); io.print(cast(u64,4)); io.print(":");
    io.print(cast(isize,-5)); io.print(":"); io.print(cast(usize,5)); io.print(":");
    io.print(true); io.print(":"); io.println("text"); io.error("user-error\n"); return 0;
}
