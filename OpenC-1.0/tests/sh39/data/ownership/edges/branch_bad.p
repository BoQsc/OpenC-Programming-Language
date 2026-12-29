i32 branch(bool choose) {
    Token value = create();
    if choose { release(value); }
    if inspect(value) == 7 { return 0; }
    return 1;
}
i32 main() { return branch(true); }
