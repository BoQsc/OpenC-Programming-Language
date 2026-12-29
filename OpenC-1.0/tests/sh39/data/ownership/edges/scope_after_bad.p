i32 main() {
    Token value = create();
    { scope release(value); }
    if inspect(value) == 7 { return 0; }
    return 1;
}
