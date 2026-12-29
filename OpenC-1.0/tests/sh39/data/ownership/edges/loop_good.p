i32 main() {
    usize index = 0;
    while index < 4 {
        Token value = create();
        scope release(value);
        index = index + 1;
    }
    return 0;
}
