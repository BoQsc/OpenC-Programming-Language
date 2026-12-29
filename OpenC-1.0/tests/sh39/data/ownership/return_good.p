i32 main() {
    Token value = create();
    scope release(value);
    if inspect(value) != 7 { return 1; }
    return 0;
}
