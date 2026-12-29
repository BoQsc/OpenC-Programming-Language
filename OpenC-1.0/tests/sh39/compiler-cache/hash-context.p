unsafe bool cli_cache_sha256_runtime(ptr byte data, usize length, ptr byte digest) { return false; }
export unsafe i32 hash_bytes(ptr byte data, usize length, ptr byte digest) { if cli_cache_sha256_runtime(data,length,digest) { return 1; } return 0; }
i32 main(){return 0;}
