import system.io;

struct Small { u64 first; u64 second; u64 third; u64 fourth; }
struct Large { Small first; Small second; Small third; Small fourth; u64 tail; }
struct Tail { byte[135] bytes; }
struct Holder { Large child; usize input; bool pending; }
struct CopyNode { usize kind; text value; text key; ptr CopyNode child; ptr CopyNode next; }

unsafe bool copy_node_equal(ptr CopyNode first, ptr CopyNode second) {
    if first == null || second == null { return first == second; }
    if (*first).kind != (*second).kind || (*first).value != (*second).value { return false; }
    ptr CopyNode left = (*first).child; ptr CopyNode right = (*second).child;
    while left != null && right != null {
        if !copy_node_equal(left, right) { return false; }
        left = (*left).next; right = (*right).next;
    }
    return left == null && right == null;
}

unsafe bool copy_node_contains(ptr CopyNode array, ptr CopyNode value) {
    if array == null { return false; }
    ptr CopyNode current = (*array).child;
    while current != null {
        if copy_node_equal(current, value) { return true; }
        current = (*current).next;
    }
    return false;
}

Large relay(Large value) { return value; }
Tail relay_tail(Tail value) { return value; }
u64 arguments_six(u64 first, u64 second, u64 third, u64 fourth, u64 fifth, u64 sixth) {
    return first + second * 2 + third * 3 + fourth * 4 + fifth * 5 + sixth * 6;
}
f64 arguments_float(f64 first, u64 second, f64 third, f64 fourth, f64 fifth) {
    return first + cast(f64, second) + third + fourth + fifth;
}
void change_value(ref u64 value, u64 replacement) { value = replacement; }
void count_cleanup(ref u64 value) { value = value + 1; }
bool nested_reference(text first, text second, usize timeout, bool pending, ref Holder host) {
    ref Large child = host.child;
    if child.tail != 99 || host.input != 17 || host.pending != pending || timeout != 90000 || first != "first" || second != "second" { return false; }
    child.tail = 123;
    return host.child.tail == 123;
}

i32 frame_scalar_probe(i32 number) {
    return number + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1;
}

i32 frame_nested_probe(i32 number) {
    Small guard = Small{first = 17, second = 29, third = 41, fourth = 53};
    i32 result = frame_scalar_probe(number);
    if guard.first != 17 || guard.second != 29 || guard.third != 41 || guard.fourth != 53 { return -1; }
    return result + 7;
}

i32 main() {
    if frame_scalar_probe(42) != 262 || frame_nested_probe(42) != 269 { return 19; }
    CopyNode leaf = CopyNode{kind = 3, value = "shared node 世界🙂", key = "rule", child = null, next = null};
    CopyNode root = CopyNode{kind = 4, value = "", key = "", child = null, next = null};
    unsafe {
        ptr CopyNode array = &root; ptr CopyNode value = &leaf;
        usize round = 0;
        while round < 64 {
            root.child = null;
            if copy_node_contains(array, value) { return 17; }
            root.child = value;
            if !copy_node_equal(value, value) || !copy_node_contains(array, value) { return 18; }
            round = round + 1;
        }
    }
    u64 cleanups = 0;
    while true { scope count_cleanup(cleanups); break; }
    if cleanups != 1 { return 15; }
    usize iterations = 0;
    while iterations < 3 {
        scope count_cleanup(cleanups);
        iterations = iterations + 1;
        if iterations < 3 { continue; }
        break;
    }
    if iterations != 3 || cleanups != 4 { return 16; }
    u64 mutable = 7;
    u64 independent = mutable;
    mutable = 19;
    if independent != 7 { return 9; }
    change_value(mutable, 23);
    if mutable != 23 || independent != 7 { return 10; }
    usize rounds = 0;
    u64 sum = 0;
    while rounds < 4 {
        u64 snapshot = mutable;
        mutable = mutable + 1;
        sum = sum + snapshot;
        rounds = rounds + 1;
    }
    if sum != 98 || mutable != 27 { return 11; }
    if arguments_six(1, 2, 3, 4, 5, 6) != 91 { return 12; }
    if arguments_float(1.5, 2, 3.25, 4.5, 5.75) != 17.0 { return 13; }
    text[4] labels = {"first", "", "世界🙂", "last"};
    i32[4] signed_values = {-1, 0, 9, 2147483647};
    u64[3] wide_values = {0, 4294967296, 18446744073709551615};
    f64[3] fractions = {1.5, 2.25, 0.0};
    if labels[0] != "first" || labels[1] != "" || labels[2] != "世界🙂" || labels[3] != "last" { return 5; }
    if signed_values[0] != -1 || signed_values[1] != 0 || signed_values[2] != 9 || signed_values[3] != 2147483647 { return 6; }
    if wide_values[0] != 0 || wide_values[1] != 4294967296 || wide_values[2] != 18446744073709551615 { return 7; }
    if fractions[0] != 1.5 || fractions[1] != 2.25 || fractions[2] != 0.0 { return 8; }
    Small first = Small{first = 1, second = 2, third = 3, fourth = 4};
    Small second = Small{first = 11, second = 12, third = 13, fourth = 14};
    Large original = Large{first = first, second = second, third = first, fourth = second, tail = 99};
    Large copied = relay(original);
    Holder host = Holder{child = original, input = 17, pending = true};
    if !nested_reference("first", "second", 90000, true, host) || host.child.tail != 123 { return 14; }
    if copied.first.first != 1 || copied.first.fourth != 4 || copied.second.third != 13 ||
        copied.third.second != 2 || copied.fourth.fourth != 14 || copied.tail != 99 { return 1; }
    copied.first.first = 87;
    if original.first.first != 1 || copied.first.first != 87 { return 2; }
    Tail bytes = Tail{bytes = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}};
    usize index = 0;
    while index < 135 { bytes.bytes[index] = cast(byte, index); index = index + 1; }
    Tail other = relay_tail(bytes);
    index = 0;
    while index < 135 {
        if other.bytes[index] != cast(byte, index) { return 3; }
        index = index + 1;
    }
    i64 negative = -2147483648;
    i64 smaller = -2147483649;
    u64 positive = 4294967295;
    if negative + 1 != -2147483647 || smaller + 1 != negative || positive + 1 != 4294967296 { return 4; }
    io.println("aggregate-copy-and-signed-immediates-ok");
    return 0;
}
