import system.memory;

unsafe bool mi_engine_query(ref MiOfflineEngine engine, text store, ptr byte owner, ref usize count) {
    if engine.fixture != null { return mi_fault_query(engine, store, owner, count); }
    return mi_provider_rule(engine.state, store, engine.request.name, owner, count, engine.outcome);
}
unsafe bool mi_engine_program(ref MiOfflineEngine engine, ptr byte rule, text store) {
    if engine.fixture != null { return mi_fault_program(engine); }
    return mi_provider_program(engine.state, rule, store, engine.request.program, engine.outcome, engine.raw);
}
unsafe bool mi_engine_mutate(ref MiOfflineEngine engine, ptr byte rule, bool create) {
    if engine.fixture != null { return mi_fault_mutate(engine, create); }
    return mi_provider_mutate(engine.state, rule, engine.request.program, create, engine.outcome);
}
unsafe bool mi_engine_profiles(ref MiOfflineEngine engine, ref usize mask) {
    if engine.fixture != null { return mi_fault_profiles(engine, mask); }
    return mi_provider_context(engine.state, mask, engine.context_changed, engine.outcome, engine.raw);
}
