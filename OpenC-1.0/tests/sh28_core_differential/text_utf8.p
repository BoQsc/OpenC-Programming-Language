import system.text;
import system.io;
i32 main() {
    text value="A🙂"; io.print(text.length(value)); io.print(":");
    io.print(text.byte_length(value)); io.print(":");
    u32 scalar; status got=text.scalar_at(value, 1, out scalar);
    if !got.ok {return 1;} io.print(scalar); io.print(":");
    u8 missing; status failed=text.byte_at(value, 99, out missing);
    io.print(failed.ok); io.println(""); return 0;
}
