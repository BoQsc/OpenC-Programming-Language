import system.io;

i32 main() {
    io.print(cast(i64, -9223372036854775807) - 1); io.println("");
    io.print(cast(i64, -2147483648)); io.println("");
    io.print(cast(i64, -1)); io.println("");
    io.print(cast(i64, 0)); io.println("");
    io.print(cast(i64, 9223372036854775807)); io.println("");
    io.print(cast(u64, 0)); io.println("");
    io.print(cast(u64, 4294967295)); io.println("");
    u64 high = 9223372036854775808;
    u64 maximum = 18446744073709551615;
    io.print(high); io.println("");
    io.print(maximum); io.println("");
    io.print(false); io.println("");
    io.print(true); io.println("");
    io.print("Unicode: 世界🙂\n");
    io.error("error channel\n");
    return 0;
}
