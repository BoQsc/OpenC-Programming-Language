status number(out usize value) { value = 7; return status{code = 0}; }
i32 main() {
    usize value;
    status created = number(out value);
    if !created.ok { return 1; }
    usize[3] values = {1, value, 2};
    return cast(i32, values[1]) - 7;
}
