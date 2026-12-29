import system.memory;
import system.io;
import system.process;
import system.text;

struct Sh39NetworkTls { usize crypt_library; usize security_library; usize key_library; usize store; usize certificate; usize private_key; ptr byte credential; bool ready; bool cleanup_ok; }

unsafe Sh39NetworkTls sh39_network_tls_create() { return Sh39NetworkTls{crypt_library = 0, security_library = 0, key_library = 0, store = 0, certificate = 0, private_key = 0, credential = null, ready = false, cleanup_ok = true}; }

unsafe bool sh39_network_tls_failure(text stage, usize code) { DBuffer message = d_buffer_create(256); d_put(message, "native TLS oracle "); d_put(message, stage); d_put(message, " failed: "); d_put_usize(message, code); d_put_byte(message, 10); io.error(d_buffer_text(message)); d_buffer_destroy(message); return false; }

unsafe bool sh39_network_tls_release(ref Sh39NetworkTls tls) {
    usize returned = 0; usize[2] arguments = {sh28_address(tls.credential), 0};
    if tls.ready { status released = sh39_network_call("secur32.dll", "FreeCredentialsHandle", reinterpret(ptr byte, &arguments), 1, returned); if !released.ok || returned != 0 { tls.cleanup_ok = false; } tls.ready = false; }
    if tls.certificate == 0 && tls.store != 0 { arguments[0] = tls.store; arguments[1] = 0; status enumerated = sh39_network_call("crypt32.dll", "CertEnumCertificatesInStore", reinterpret(ptr byte, &arguments), 2, returned); if enumerated.ok && returned != 0 { tls.certificate = returned; } else { tls.cleanup_ok = false; } }
    if tls.private_key == 0 && tls.certificate != 0 { usize[3] result = {0, 0, 0}; usize[6] acquire = {tls.certificate, 65604, 0, sh28_address(reinterpret(ptr byte, &result)), sh28_address(reinterpret(ptr byte, &result) + 8), sh28_address(reinterpret(ptr byte, &result) + 16)};
        status acquired = sh39_network_call("crypt32.dll", "CryptAcquireCertificatePrivateKey", reinterpret(ptr byte, &acquire), 6, returned);
        if acquired.ok && returned != 0 && result[1] == 4294967295 && result[2] != 0 { tls.private_key = result[0]; } else { tls.cleanup_ok = false; }
    }
    if tls.private_key != 0 { arguments[0] = tls.private_key; arguments[1] = 0; status deleted = sh39_network_call("ncrypt.dll", "NCryptDeleteKey", reinterpret(ptr byte, &arguments), 2, returned); if !deleted.ok || returned != 0 { tls.cleanup_ok = false; sh39_network_call("ncrypt.dll", "NCryptFreeObject", reinterpret(ptr byte, &arguments), 1, returned); } tls.private_key = 0; }
    if tls.certificate != 0 { arguments[0] = tls.certificate; sh39_network_call("crypt32.dll", "CertFreeCertificateContext", reinterpret(ptr byte, &arguments), 1, returned); }
    if tls.store != 0 { arguments[0] = tls.store; arguments[1] = 0; sh39_network_call("crypt32.dll", "CertCloseStore", reinterpret(ptr byte, &arguments), 2, returned); } memory.free(tls.credential);
    tls.certificate = 0; tls.store = 0; tls.credential = null;
    if tls.key_library != 0 { sh28_platform_library_close(tls.key_library); tls.key_library = 0; } if tls.security_library != 0 { sh28_platform_library_close(tls.security_library); tls.security_library = 0; } if tls.crypt_library != 0 { sh28_platform_library_close(tls.crypt_library); tls.crypt_library = 0; } return tls.cleanup_ok;
}

unsafe void sh39_network_tls_close(ptr byte owner) { ref Sh39NetworkTls tls = *reinterpret(ptr Sh39NetworkTls, owner); sh39_network_tls_release(tls); }

unsafe bool sh39_network_tls_open(text root, text fixture_digest, ref Sh39NetworkTls tls) {
    usize crypt_library; status crypt_opened = sh28_platform_library_open("crypt32.dll", out crypt_library); if !crypt_opened.ok { return false; } tls.crypt_library = crypt_library;
    usize security_library; status security_opened = sh28_platform_library_open("secur32.dll", out security_library); if !security_opened.ok { return false; } tls.security_library = security_library;
    usize key_library; status key_opened = sh28_platform_library_open("ncrypt.dll", out key_library); if !key_opened.ok { return false; } tls.key_library = key_library;
    text filename = sh39_library_join(root, "tests/sh39/network-gates/tls-fixture.json"); if !sh39_library_hash(filename, fixture_digest) { return false; }
    DBuffer fixture = sh39_library_read(filename, 32768); ptr byte fixture_owner = reinterpret(ptr byte, &fixture); scope d_buffer_destroy_owner(fixture_owner); text spec = d_buffer_text(fixture);
    if !fixture.ok || !sh39_library_hash(sh39_library_join(root, "standard_library/system.http/tests/certificate.pem"), sh39_library_field(spec, "certificate_sha256")) || !sh39_library_hash(sh39_library_join(root, "standard_library/system.http/tests/key.pem"), sh39_library_field(spec, "key_sha256")) { return false; }
    DBuffer decoded = d_buffer_create(16384); ptr byte decoded_owner = reinterpret(ptr byte, &decoded); scope d_buffer_destroy_owner(decoded_owner); if !sh39_library_unhex(sh39_library_field(spec, "pfx_hex"), decoded) { return false; }
    ptr byte scratch = memory.alloc(128); if scratch == null { return false; } scope memory.free(scratch); sh39_network_clear(scratch, 128); sh28_u32(scratch, 0, decoded.length); memory.store_usize(scratch + 8, sh28_address(decoded.data));
    usize returned = 0; usize[9] arguments = {sh28_address(scratch), sh28_address(scratch + 16), 512, 0, 0, 0, 0, 0, 0};
    status imported = sh39_network_call("crypt32.dll", "PFXImportCertStore", reinterpret(ptr byte, &arguments), 3, returned); if !imported.ok || returned == 0 { return sh39_network_tls_failure("PFX import", returned); } tls.store = returned;
    arguments[0] = tls.store; arguments[1] = 0; status enumerated = sh39_network_call("crypt32.dll", "CertEnumCertificatesInStore", reinterpret(ptr byte, &arguments), 2, returned); if !enumerated.ok || returned == 0 { return sh39_network_tls_failure("certificate enumeration", returned); } tls.certificate = returned;
    ptr byte context = sh28_pointer(tls.certificate); DBuffer certificate_hash = d_buffer_create(65); winmd_sha256_hex(sh28_pointer(memory.load_usize(context + 8)), sh39_host_number(context, 16, 4), certificate_hash);
    bool same = certificate_hash.ok && d_buffer_text(certificate_hash) == sh39_library_field(spec, "certificate_der_sha256"); d_buffer_destroy(certificate_hash); if !same { return sh39_network_tls_failure("certificate DER binding", 0); }
    sh39_network_clear(scratch, 128); arguments[0] = tls.certificate; arguments[1] = 65604; arguments[2] = 0; arguments[3] = sh28_address(scratch); arguments[4] = sh28_address(scratch + 8); arguments[5] = sh28_address(scratch + 16);
    usize private_api; status private_found = sh28_platform_symbol(tls.crypt_library, "CryptAcquireCertificatePrivateKey", out private_api); if !private_found.ok { return false; }
    usize kernel; status kernel_opened = sh28_platform_library_open("kernel32.dll", out kernel); if !kernel_opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize error_api; status error_found = sh28_platform_symbol(kernel, "GetLastError", out error_api); if !error_found.ok { return false; }
    returned = sh28_platform_call(private_api, reinterpret(ptr byte, &arguments), 6);
    if returned == 0 { return sh39_network_tls_failure("private key acquisition", sh28_platform_call(error_api, null, 0)); }
    if sh39_host_number(scratch, 8, 4) != 4294967295 || sh39_host_number(scratch, 16, 4) == 0 { return sh39_network_tls_failure("owned CNG key required", 0); } tls.private_key = memory.load_usize(scratch);
    sh39_network_clear(scratch, 128); sh28_u32(scratch, 0, 4); sh28_u32(scratch, 4, 1); memory.store_usize(scratch + 80, tls.certificate); memory.store_usize(scratch + 8, sh28_address(scratch + 80)); sh28_u32(scratch, 56, 1024);
    tls.credential = memory.alloc(32); if tls.credential == null { return false; } sh39_network_clear(tls.credential, 32);
    ptr byte package = sh28_platform_utf16("Microsoft Unified Security Protocol Provider"); if package == null { return false; } scope memory.free(package);
    arguments[0] = 0; arguments[1] = sh28_address(package); arguments[2] = 1; arguments[3] = 0; arguments[4] = sh28_address(scratch); arguments[5] = 0; arguments[6] = 0; arguments[7] = sh28_address(tls.credential); arguments[8] = sh28_address(tls.credential + 16);
    status acquired = sh39_network_call("secur32.dll", "AcquireCredentialsHandleW", reinterpret(ptr byte, &arguments), 9, returned); if !acquired.ok || (returned & 4294967295) != 0 { return sh39_network_tls_failure("credential acquisition", returned & 4294967295); } tls.ready = true; return true;
}

unsafe void sh39_network_tls_context_close(ptr byte context) {
    usize returned = 0; usize[1] arguments = {sh28_address(context)}; sh39_network_call("secur32.dll", "DeleteSecurityContext", reinterpret(ptr byte, &arguments), 1, returned);
}

unsafe bool sh39_network_send_all(ref Sh39NetworkApi api, usize socket, ptr byte data, usize length, usize timeout) {
    usize start = process.monotonic_milliseconds(); usize offset = 0;
    while offset < length {
        usize sent = sh39_network_send(api, socket, data + offset, length - offset);
        if sent == 4294967295 { if sh39_network_proc(api, 13, null, 0) != 10035 { return false; } sh39_network_poll_one(api, socket, 16, 5); }
        else if sent == 0 || sent > length - offset { return false; } else { offset = offset + sent; }
        if process.monotonic_milliseconds() - start > timeout { return false; }
    } return true;
}

unsafe bool sh39_network_tls_certificate_flight(ref Sh39NetworkApi api, ref Sh39NetworkTls tls, usize socket) {
    if !tls.ready { return false; } ptr byte state = memory.alloc(160); ptr byte data = memory.alloc(65536);
    if state == null || data == null { memory.free(state); memory.free(data); return false; } scope memory.free(state); scope memory.free(data); sh39_network_clear(state, 160);
    usize used = 0; usize started = process.monotonic_milliseconds(); bool context_created = false; bool emitted = false; bool need_read = true;
    while process.monotonic_milliseconds() - started < 5000 && used < 65536 {
        if need_read { usize received = sh39_network_receive(api, socket, data + used, 65536 - used);
            if received == 4294967295 { if sh39_network_proc(api, 13, null, 0) != 10035 { break; } sh39_network_poll_one(api, socket, 256, 5); continue; }
            if received == 0 || received > 65536 - used { break; } used = used + received;
        }
        sh39_network_clear(state + 32, 128); sh28_u32(state + 32, 0, used); sh28_u32(state + 32, 4, 2); memory.store_usize(state + 40, sh28_address(data));
        sh28_u32(state + 64, 4, 2); memory.store_usize(state + 88, sh28_address(state + 32)); sh28_u32(state + 80, 4, 2);
        sh28_u32(state + 96, 4, 1); memory.store_usize(state + 104, sh28_address(state + 64));
        usize context_pointer = 0; if context_created { context_pointer = sh28_address(state); }
        usize[9] arguments = {sh28_address(tls.credential), context_pointer, sh28_address(state + 80), 98588, 16, sh28_address(state), sh28_address(state + 96), sh28_address(state + 112), sh28_address(state + 120)};
        usize returned = 0; status accepted = sh39_network_call("secur32.dll", "AcceptSecurityContext", reinterpret(ptr byte, &arguments), 9, returned);
        if !accepted.ok { break; } usize code = returned & 4294967295; if code == 2148074264 { need_read = true; continue; }
        if code == 0 || code == 590610 { context_created = true; }
        usize length = sh39_host_number(state, 64, 4); usize buffer = memory.load_usize(state + 72);
        if buffer != 0 { bool sent = length != 0 && length <= 65536 && sh39_network_send_all(api, socket, sh28_pointer(buffer), length, 3000); usize[1] free_arguments = {buffer}; sh39_network_call("secur32.dll", "FreeContextBuffer", reinterpret(ptr byte, &free_arguments), 1, returned); if sent && length > 256 { emitted = true; } if !sent { break; } }
        if code != 0 && code != 590610 { break; }
        if code == 0 { while process.monotonic_milliseconds() - started < 5000 { usize received = sh39_network_receive(api, socket, data, 65536); if received != 4294967295 { break; } if sh39_network_proc(api, 13, null, 0) != 10035 { break; } sh39_network_poll_one(api, socket, 256, 5); } break; }
        usize extra = 0; if sh39_host_number(state, 52, 4) == 5 { extra = sh39_host_number(state, 48, 4); } if extra > used { break; }
        usize index = 0; while index < extra { *(data + index) = *(data + used - extra + index); index = index + 1; } used = extra; need_read = extra == 0;
    }
    if context_created { sh39_network_tls_context_close(state); } return emitted;
}
