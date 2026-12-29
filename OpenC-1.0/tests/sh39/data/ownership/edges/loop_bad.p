i32 main() {
    Token value = create();
    usize index = 0;
    while index < 2 { release(value); index = index + 1; }
    return 0;
}
