"""Independent clipboard-format copies; no clipboard APIs or content logging.

Only call free_duplicate for an owned copy not transferred by SetClipboardData.
The caller owns clipboard locking, source IDataObject lifetime and all-or-nothing
preflight across the complete format list. Every duplicate verifies its digest.
"""
import ctypes as C
from ctypes import wintypes as W
import hashlib
import struct

LIMIT = 64 * 1024**2
k = C.WinDLL('kernel32', use_last_error=True)
g = C.WinDLL('gdi32', use_last_error=True)
ole = C.WinDLL('ole32', use_last_error=True)
for dll, name, args, result in (
    (k,'GlobalSize',[W.HGLOBAL],C.c_size_t), (k,'GlobalLock',[W.HGLOBAL],C.c_void_p),
    (k,'GlobalUnlock',[W.HGLOBAL],W.BOOL), (k,'GlobalFree',[W.HGLOBAL],W.HGLOBAL),
    (ole,'OleDuplicateData',[W.HANDLE,W.WORD,W.UINT],W.HANDLE),
    (g,'CopyEnhMetaFileW',[W.HANDLE,W.LPCWSTR],W.HANDLE),
    (g,'GetEnhMetaFileBits',[W.HANDLE,W.UINT,C.c_void_p],W.UINT),
    (g,'GetMetaFileBitsEx',[W.HANDLE,W.UINT,C.c_void_p],W.UINT),
    (g,'GetObjectW',[W.HANDLE,C.c_int,C.c_void_p],C.c_int),
    (g,'GetBitmapBits',[W.HANDLE,W.LONG,C.c_void_p],W.LONG),
    (g,'DeleteObject',[W.HANDLE],W.BOOL),
    (g,'DeleteMetaFile',[W.HANDLE],W.BOOL),
    (g,'DeleteEnhMetaFile',[W.HANDLE],W.BOOL),
):
    fn = getattr(dll,name); fn.argtypes, fn.restype = args,result


class MetafilePict(C.Structure):
    _fields_ = [('mm',W.LONG),('xExt',W.LONG),('yExt',W.LONG),('hMF',W.HANDLE)]


class Bitmap(C.Structure):
    _fields_ = [('type',W.LONG),('width',W.LONG),('height',W.LONG),('stride',W.LONG),
                ('planes',W.WORD),('bpp',W.WORD),('bits',C.c_void_p)]


def _require(value, operation):
    if not value: raise OSError(C.get_last_error(), operation)
    return value


def _bits(function, handle, size=None):
    size = function(handle,0,None) if size is None else size
    if not 0 < size <= LIMIT: raise ValueError('unsupported or oversized GDI payload')
    data = C.create_string_buffer(size)
    if function(handle,size,data) != size: raise OSError('incomplete GDI payload read')
    return data.raw


def payload_digest(handle, format):
    """Return SHA256 of logical non-pointer fields plus complete native bytes."""
    _require(handle,'null source handle')
    prefix = struct.pack('<I',format)
    if format == 14:
        return hashlib.sha256(prefix + _bits(g.GetEnhMetaFileBits,handle)).hexdigest()
    if format == 2:
        b = Bitmap()
        if g.GetObjectW(handle,C.sizeof(b),C.byref(b)) != C.sizeof(b):
            raise OSError('GetObjectW BITMAP failed')
        fields = struct.pack('<llllHH',b.type,b.width,b.height,b.stride,b.planes,b.bpp)
        size = abs(b.height) * b.stride * b.planes
        return hashlib.sha256(prefix + fields + _bits(g.GetBitmapBits,handle,size)).hexdigest()
    if format in (0x80,9) or 0x200 <= format <= 0x3FF:
        raise ValueError('unsupported owner/private/palette clipboard format: ' + str(format))
    size = k.GlobalSize(handle)
    if not 0 < size <= LIMIT: raise ValueError('unsupported or oversized HGLOBAL format: ' + str(format))
    pointer = _require(k.GlobalLock(handle),'GlobalLock')
    try:
        if format == 3:
            if size < C.sizeof(MetafilePict): raise ValueError('short METAFILEPICT')
            p = MetafilePict.from_address(pointer)
            fields = struct.pack('<lll',p.mm,p.xExt,p.yExt)
            return hashlib.sha256(prefix + fields + _bits(g.GetMetaFileBitsEx,p.hMF)).hexdigest()
        return hashlib.sha256(prefix + C.string_at(pointer,size)).hexdigest()
    finally: k.GlobalUnlock(handle)


def free_duplicate(handle, format):
    """Release an untransferred copy, including METAFILEPICT's nested GDI object."""
    if not handle: return
    if format == 14: _require(g.DeleteEnhMetaFile(handle),'DeleteEnhMetaFile'); return
    if format == 2: _require(g.DeleteObject(handle),'DeleteObject bitmap'); return
    if format == 3:
        pointer = _require(k.GlobalLock(handle),'GlobalLock METAFILEPICT copy')
        try: _require(g.DeleteMetaFile(MetafilePict.from_address(pointer).hMF),'DeleteMetaFile')
        finally: k.GlobalUnlock(handle)
    if k.GlobalFree(handle): raise OSError(C.get_last_error(),'GlobalFree')


def duplicate(handle, format):
    """Make and verify an owned copy; fail without touching the source on error."""
    before = payload_digest(handle,format)
    copy = _require(g.CopyEnhMetaFileW(handle,None) if format == 14
                    else ole.OleDuplicateData(handle,format,0x2),'duplicate format ' + str(format))
    if copy == handle: raise ValueError('duplication returned the borrowed source handle')
    try:
        if payload_digest(copy,format) != before: raise ValueError('duplicated format payload differs: ' + str(format))
        return copy
    except BaseException:
        free_duplicate(copy,format)
        raise
