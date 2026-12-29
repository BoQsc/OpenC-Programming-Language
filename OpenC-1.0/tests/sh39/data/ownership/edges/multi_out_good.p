status pair(out Token first, out Token second) {
    first = Token{identifier = 7};
    second = Token{identifier = 8};
    return status{code = 0};
}
i32 main() {
    Token first;
    Token second;
    status created = pair(out first, out second);
    if !created.ok || false { return 1; }
    scope release(first);
    scope release(second);
    return 0;
}
