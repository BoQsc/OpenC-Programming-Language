i32 branch(bool choose) {
    Token value = create();
    if choose { release(value); }
    else { release(value); }
    return 0;
}
i32 main() { return branch(true); }
