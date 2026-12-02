import sys, struct

def align(src, dst, align=4):
    data = open(src, 'rb').read()
    # EOCD
    eocd = data.rfind(b'PK\x05\x06')
    assert eocd != -1, "no EOCD"
    total, = struct.unpack_from('<H', data, eocd + 10)
    cdoff, = struct.unpack_from('<I', data, eocd + 16)
    # leer central dir -> lista de entradas (offset local, metodo, nombre)
    entries = []
    p = cdoff
    for _ in range(total):
        assert data[p:p+4] == b'PK\x01\x02'
        method, = struct.unpack_from('<H', data, p+10)
        csize,  = struct.unpack_from('<I', data, p+20)
        n, = struct.unpack_from('<H', data, p+28)
        m, = struct.unpack_from('<H', data, p+30)
        k, = struct.unpack_from('<H', data, p+32)
        flags, = struct.unpack_from('<H', data, p+8)
        lho, = struct.unpack_from('<I', data, p+42)
        name = data[p+46:p+46+n]
        entries.append({'cd':p,'method':method,'csize':csize,'flags':flags,
                        'lho':lho,'name':name})
        p += 46 + n + m + k
    entries.sort(key=lambda e: e['lho'])

    out = bytearray()
    newoff = {}
    for e in entries:
        lho = e['lho']
        assert data[lho:lho+4] == b'PK\x03\x04', "no LFH @%d" % lho
        n, = struct.unpack_from('<H', data, lho+26)
        m, = struct.unpack_from('<H', data, lho+28)
        hdr = bytearray(data[lho:lho+30])
        fname = data[lho+30:lho+30+n]
        extra = data[lho+30+n:lho+30+n+m]
        data_start = lho+30+n+m
        payload = data[data_start:data_start+e['csize']]
        # descriptor de datos si flag bit 3
        desc = b''
        if e['flags'] & 0x08:
            q = data_start + e['csize']
            if data[q:q+4] == b'PK\x07\x08':
                desc = data[q:q+16]
            else:
                desc = data[q:q+12]
        # alineacion: .so almacenado -> 4096, resto -> align
        a = 4096 if (e['method'] == 0 and e['name'].endswith(b'.so')) else align
        this_off = len(out)
        pad = 0
        if e['method'] == 0:  # solo las almacenadas requieren alineacion de datos
            need = (this_off + 30 + n + m) % a
            pad = (a - need) % a
        new_m = m + pad
        struct.pack_into('<H', hdr, 28, new_m)
        newoff[e['lho']] = this_off
        out += hdr + fname + extra + (b'\x00' * pad) + payload + desc

    # central dir con offsets corregidos
    cd_start = len(out)
    p = cdoff
    for _ in range(total):
        n, = struct.unpack_from('<H', data, p+28)
        m, = struct.unpack_from('<H', data, p+30)
        k, = struct.unpack_from('<H', data, p+32)
        rec = bytearray(data[p:p+46+n+m+k])
        oldlho, = struct.unpack_from('<I', rec, 42)
        struct.pack_into('<I', rec, 42, newoff[oldlho])
        out += rec
        p += 46 + n + m + k
    cd_size = len(out) - cd_start
    # EOCD
    e2 = bytearray(data[eocd:eocd+22])
    struct.pack_into('<I', e2, 12, cd_size)
    struct.pack_into('<I', e2, 16, cd_start)
    out += e2
    open(dst, 'wb').write(out)
    print("alineado: %d entradas, cd@%d" % (total, cd_start))

align(sys.argv[1], sys.argv[2])
