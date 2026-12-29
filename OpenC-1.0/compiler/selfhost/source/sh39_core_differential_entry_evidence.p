import system.text;

unsafe ptr Sh39CDNode cd_ir_entry_evidence(ref Sh39CD context, ptr Sh39CDNode ir) {
    ptr Sh39CDNode pending = cd_arr(context); ptr Sh39CDNode reached = cd_arr(context); ptr Sh39CDNode calls = cd_arr(context); ptr Sh39CDNode opcodes = cd_arr(context);
    cd_push(context, pending, cd_join(context, cd_join(context, cd_s(ir, "entry_module"), "."), cd_s(ir, "entry_function")));
    usize index = 0; ptr Sh39CDNode modules = cd_get(ir, "modules");
    while index < cd_len(pending) && context.ok {
        text name = cd_text(cd_at(pending, index)); index = index + 1; if cd_has(reached, name) { continue; }
        bool found = false; usize module_index = 0;
        while module_index < cd_len(modules) {
            ptr Sh39CDNode functions = cd_get(cd_at(modules, module_index), "functions"); usize function_index = 0;
            while function_index < cd_len(functions) {
                ptr Sh39CDNode function = cd_at(functions, function_index); function_index = function_index + 1;
                if cd_s(function, "name") != name { continue; } found = true;
                ptr Sh39CDNode blocks = cd_get(function, "blocks"); usize block_index = 0;
                while block_index < cd_len(blocks) {
                    ptr Sh39CDNode instructions = cd_get(cd_at(blocks, block_index), "instructions"); block_index = block_index + 1; usize instruction_index = 0;
                    while instruction_index < cd_len(instructions) {
                        ptr Sh39CDNode instruction = cd_at(instructions, instruction_index); instruction_index = instruction_index + 1;
                        text opcode = cd_s(instruction, "opcode"); cd_setadd(context, opcodes, opcode);
                        if opcode == "call" || opcode == "scope.register" {
                            text target = cd_s(instruction, "text"); cd_setadd(context, calls, target); cd_setadd(context, pending, target);
                        }
                    }
                }
            }
            module_index = module_index + 1;
        }
        if found { cd_setadd(context, reached, name); }
    }
    ptr Sh39CDNode result = cd_obj(context); cd_set(context, result, "functions", cd_sorted(context, reached));
    cd_set(context, result, "calls", cd_sorted(context, calls)); cd_set(context, result, "opcodes", cd_sorted(context, opcodes));
    cd_puts(context, result, "dynamic_hits", "unknown"); cd_puts(context, result, "overload_resolution", "all emitted functions with the same name are candidates"); return result;
}
