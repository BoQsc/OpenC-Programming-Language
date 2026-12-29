import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

// Top-level const belongs to the source location, not the copied value.
// Preserve nested const on pointers/slices and the identity of borrow types.
unsafe usize resolution_unqualified_value_type(ptr byte type_data, usize type_id) {
    while read_record_field(type_data, type_id, 4) / 8 % 2 == 1 {
        usize element = read_record_field(type_data, type_id, 1);
        if element == type_id { break; }
        type_id = element;
    }
    return type_id;
}

// A plain referent read precedes value conversion and exact overload matching.
// It neither consumes an owner nor changes borrow identity or mutability.
unsafe usize resolution_value_read_type(ptr byte type_data, usize actual, usize expected) {
    if read_record_field(type_data, expected, 0) == 12 { return actual; }
    if read_record_field(type_data, actual, 0) == 12 {
        usize element = read_record_field(type_data, actual, 1);
        if semantic_type_resource(type_data, element) { return actual; }
        actual = element;
    }
    return resolution_unqualified_value_type(type_data, actual);
}

// Qualified and local spellings can have separate records for the same
// declaration. Borrow identity follows that declaration, never its layout or
// a numeric value conversion. Const permission is checked by the caller.
unsafe bool resolution_same_referent_type(ptr byte type_data, usize actual, usize expected) {
    actual = resolution_unqualified_value_type(type_data, actual);
    expected = resolution_unqualified_value_type(type_data, expected);
    if actual == expected { return true; }
    if read_record_field(type_data, actual, 0) != 9 ||
        read_record_field(type_data, expected, 0) != 9 { return false; }
    return read_record_field(type_data, actual, 1) == read_record_field(type_data, expected, 1) &&
        read_record_field(type_data, actual, 2) == read_record_field(type_data, expected, 2) &&
        read_record_field(type_data, actual, 3) == read_record_field(type_data, expected, 3);
}

unsafe bool resolution_lossless(
    ptr byte type_data,
    usize source_type,
    usize target_type
) {
    if source_type == target_type { return true; }
    usize source_kind = read_record_field(type_data, source_type, 0);
    usize target_kind = read_record_field(type_data, target_type, 0);
    if target_kind == 12 &&
        read_record_field(type_data, source_type, 4) % 2 == 1 &&
        read_record_field(type_data, target_type, 4) % 2 == 0 {
        return false;
    }
    if read_record_field(type_data, source_type, 4) / 8 % 2 == 1 {
        usize preserved = read_record_field(type_data, source_type, 1);
        if preserved != source_type {
            return resolution_lossless(type_data, preserved, target_type);
        }
    }
    if read_record_field(type_data, target_type, 4) / 8 % 2 == 1 {
        usize preserved = read_record_field(type_data, target_type, 1);
        if preserved != target_type {
            return resolution_lossless(type_data, source_type, preserved);
        }
    }
    if target_kind == 12 {
        usize element = source_type;
        if source_kind == 12 { element = read_record_field(type_data, source_type, 1); }
        // A borrow cannot widen the object it denotes. Only a value read
        // followed by a value conversion may change numeric width.
        return resolution_same_referent_type(
            type_data, element, read_record_field(type_data, target_type, 1)
        );
    }
    if source_kind == 12 {
        if semantic_type_resource(type_data, read_record_field(type_data, source_type, 1)) { return false; }
        return resolution_lossless(
            type_data,
            read_record_field(type_data, source_type, 1), target_type
        );
    }
    if source_kind == 9 && target_kind == 9 {
        return read_record_field(type_data, source_type, 1) ==
                read_record_field(type_data, target_type, 1) &&
            read_record_field(type_data, source_type, 2) ==
                read_record_field(type_data, target_type, 2) &&
            read_record_field(type_data, source_type, 3) ==
                read_record_field(type_data, target_type, 3);
    }
    if source_kind == 2 && target_kind == 2 {
        return read_record_field(type_data, source_type, 3) <=
            read_record_field(type_data, target_type, 3);
    }
    if ((source_kind == 3 || source_kind == 6) && target_kind == 3) {
        return read_record_field(type_data, source_type, 3) <=
            read_record_field(type_data, target_type, 3);
    }
    if source_kind == 4 && target_kind == 4 {
        return read_record_field(type_data, source_type, 3) <=
            read_record_field(type_data, target_type, 3);
    }
    return false;
}
