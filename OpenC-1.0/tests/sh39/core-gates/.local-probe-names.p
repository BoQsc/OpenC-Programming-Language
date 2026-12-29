import system.memory;
unsafe i32 main() { DBuffer bytes=d_buffer_create(4096); DBuffer other=d_buffer_create(4096); DBuffer third=d_buffer_create(4096); Sh39PlatformPe image=sh39_platform_pe(bytes); Sh39CoreRun run=sh39_core_begin("", "", "", "", "", ""); usize[20] sites={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}; usize ordinal=0; sh39_core_pool_names("", bytes, 0, reinterpret(ptr byte, &sites), ordinal); return 0; }

