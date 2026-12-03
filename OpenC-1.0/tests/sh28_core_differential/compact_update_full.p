import system.io;

i32 main() {
    i32 value = 10;
    value = value * 1 + 7;
    value = value - 2;
    value = value + 0;
    u32 count = 1;
    count = count + 127;
    i32 loop = 0;
    while loop < 3 { loop = loop + 1; }
    if value != 15 || count != 128 || loop != 3 { return 91; }
    io.print(value); io.print(":");
    io.print(count); io.print(":");
    io.print(loop); io.println("");
    return value + cast(i32, count) + loop;
}
