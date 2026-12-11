import system.io;
import system.memory;
import system.process;
import system.task;
import system.text;

status forward(ref Task child, bool diagnostic, ref Bytes buffer) {
    usize received; status read = task.read_chunk(child, diagnostic, buffer, out received);
    if !read.ok { return read; }
    if received == 0 { return status{code = 0}; }
    status written = io.write_chunk(buffer, received, diagnostic);
    if written.ok || written.code != 4 { return written; }
    usize capacity = buffer.length; buffer.length = received;
    text value; status decoded = text.decode_utf8(buffer, out value); buffer.length = capacity;
    if !decoded.ok { return decoded; }
    if diagnostic { io.error(value); } else { io.print(value); }
    return status{code = 0};
}

i32 failure(status reason) {
    if reason.code == 4 { io.error("Pipeline timed out\n"); return 4; }
    if reason.code == 5 { io.error("Pipeline output limit exceeded\n"); return 5; }
    io.error("Could not run or forward pipeline\n"); return 3;
}

i32 main() {
    usize count = process.argument_count();
    if count < 3 || count > 131 { io.error("usage: task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]\n"); return 2; }
    usize separator = 1;
    while separator < count && process.argument(separator) != "--" { separator = separator + 1; }
    if separator >= count - 1 || separator > 65 || count - separator - 2 > 64 { io.error("usage: task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]\n"); return 2; }
    text[64] producer_arguments = {"", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", ""};
    text[64] consumer_arguments = {
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", ""};
    usize index = 0;
    while index < separator - 1 { producer_arguments[index] = process.argument(index + 1); index = index + 1; }
    index = 0;
    while index < count - separator - 2 { consumer_arguments[index] = process.argument(index + separator + 2); index = index + 1; }
    text[1] variables = {""};
    Task producer; status produced = task.start(process.argument(0), producer_arguments[0..separator - 1], "", variables[0..0], 30000, 16777216, 67108864, out producer);
    if !produced.ok { return failure(produced); }
    scope task.close(producer);
    status producer_input = task.end_input(producer); if !producer_input.ok { return failure(producer_input); }
    Task consumer; status consumed = task.start(process.argument(separator + 1), consumer_arguments[0..count - separator - 2], "", variables[0..0], 30000, 16777216, 67108864, out consumer);
    if !consumed.ok { return failure(consumed); }
    scope task.close(consumer);
    Bytes pending; status pending_allocated = memory.allocate(16384, out pending); if !pending_allocated.ok { return failure(pending_allocated); }
    scope memory.bytes_destroy(pending);
    Bytes output; status output_allocated = memory.allocate(16384, out output); if !output_allocated.ok { return failure(output_allocated); }
    scope memory.bytes_destroy(output);
    usize pending_count = 0; bool input_ended = false;
    while true {
        State producer_state; status producer_polled = task.poll(producer, 0, out producer_state); if !producer_polled.ok { return failure(producer_polled); }
        State consumer_state; status consumer_polled = task.poll(consumer, 0, out consumer_state); if !consumer_polled.ok { return failure(consumer_polled); }
        if pending_count == 0 {
            usize received; status read = task.read_chunk(producer, false, pending, out received); if !read.ok { return failure(read); }
            pending_count = received;
        }
        if pending_count != 0 {
            status sent = task.write_chunk(consumer, pending, pending_count);
            if sent.ok { pending_count = 0; }
            else if sent.code != 1 { return failure(sent); }
        }
        if producer_state.stdout_closed && pending_count == 0 && !input_ended {
            status ended = task.end_input(consumer); if !ended.ok { return failure(ended); } input_ended = true;
        }
        status producer_errors = forward(producer, true, output); if !producer_errors.ok { return failure(producer_errors); }
        status consumer_output = forward(consumer, false, output); if !consumer_output.ok { return failure(consumer_output); }
        status consumer_errors = forward(consumer, true, output); if !consumer_errors.ok { return failure(consumer_errors); }
        if producer_state.finished && consumer_state.finished {
            if consumer_state.exit_code != 0 { return consumer_state.exit_code; }
            return producer_state.exit_code;
        }
        State waited; status delay = task.poll(consumer, 5, out waited); if !delay.ok { return failure(delay); }
    }
    return 3;
}
