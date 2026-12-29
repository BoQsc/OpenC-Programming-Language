import system.process;
import system.text;
import system.io;

export usize snapshot_count() { return process.argument_count(); }
export unsafe usize snapshot_hash(usize index) {
    text value = process.argument(index);
    usize size = text.byte_length(value);
    usize result = size * 100000;
    usize at = 0;
    while at < size {
        result = result + cast(usize, text.byte_at_unchecked(value, at)) * (at + 1);
        at = at + 1;
    }
    return result;
}
i32 main() {
    usize count = process.argument_count();
    usize repeat = 0;
    while repeat < 3 {
        usize index = 0;
        while index < count {
            io.print(index); io.print(":"); io.println(process.argument(index));
            index = index + 1;
        }
        repeat = repeat + 1;
    }
    return 0;
}

