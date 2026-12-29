export resource Token { usize identifier; }

export Token create() {
    return Token{identifier = 7};
}

export status acquire(out Token result) {
    result = Token{identifier = 7};
    return status{code = 0};
}

export status acquire_if(bool succeed, out Token result) {
    if !succeed { return status{code = 1}; }
    result = Token{identifier = 7};
    return status{code = 0};
}

export void release(own Token value) { }

export usize inspect(ref const Token value) { return value.identifier; }
