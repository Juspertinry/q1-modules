#!/usr/bin/env python3
"""Generate the module's patch from a stock Quest 2 libmrengine.so.

Emits same-length in-place rewrites instead of shipping Meta's shader blob:
blank comment lines become the #define, and the greyscale return(s) become the
tinted one. Writes ../module/mr_patch and ../module/mr_colour_ks.bin.

Usage: python gen_payload.py [libmrengine.so]
"""
import hashlib, re, sys

BASE   = 0xdec0dab1efeed310
TB_OFF = 0x71869
LENGTH = 4714
DEFINE = b'#define PTT vec3(1.000,1.000,1.000)'
OLD_RET = (
    b'float luminance = sampleLinearGrayscale(grayscaleCameraTexture, grayscaleTexCoord);'
)
NEW_RET = (
    b'float l=sampleLinearGrayscale(grayscaleCameraTexture,grayscaleTexCoord);\n'
    b'return vec4(l*PTT,l);'
)


def keystream(n0, count):
    return bytes(((((BASE >> (n % 56)) & 0xFFFFFFFF) + n) & 0xFF) for n in range(n0, n0 + count))


def decode(so, tb):
    out = bytearray(LENGTH)
    out[0] = 0x0a
    ks = keystream(1, LENGTH - 1)
    for i in range(LENGTH - 1):
        out[i + 1] = ks[i] ^ so[tb + i]
    return bytes(out)


def cipher(plain_off, text):
    ks = keystream(plain_off, len(text))
    return bytes(ks[i] ^ text[i] for i in range(len(text)))


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else 'libmrengine.so'
    so = open(src, 'rb').read()
    txt = decode(so, TB_OFF)
    if b'samplePassthroughTextures' not in txt:
        raise SystemExit('unexpected blob contents; not a supported build')
    if b'PTT' in txt:
        raise SystemExit('macro name PTT already present in the shader')

    windows = []

    # Blank lines (stripped comments) right before samplePassthroughTextures,
    # starting at a line boundary so #define is valid GLSL.
    fn_at = txt.find(b'vec4 samplePassthroughTextures(')
    m = re.search(rb'(?<=\n)(?:     \n){6,}', txt[:fn_at])
    if m is None:
        raise SystemExit('no blank-line block big enough to host the define')
    # Use just the first 6 lines (36 bytes) so the change stays minimal.
    a_start = m.start()
    a_old = txt[a_start:a_start + 36]
    a_new = DEFINE + b' ' * (len(a_old) - len(DEFINE) - 1) + b'\n'
    windows.append((a_start, a_old, a_new))

    # Patch both the dynamic-mode grayscale case and the #else grayscale path.
    pos = fn_at
    while True:
        hit = txt.find(OLD_RET, pos)
        if hit == -1:
            break
        line_start = txt.rfind(b'\n', 0, hit) + 1
        ret_end = txt.find(b'return vec4(luminance);', hit)
        if ret_end == -1:
            break
        ret_end += len(b'return vec4(luminance);')
        b_old = txt[line_start:ret_end]
        if len(b_old) < len(NEW_RET):
            raise SystemExit(f'window does not fit: need {len(NEW_RET)}, have {len(b_old)}')
        b_new = NEW_RET + b' ' * (len(b_old) - len(NEW_RET))
        windows.append((line_start, b_old, b_new))
        pos = ret_end

    if len(windows) < 2:
        raise SystemExit('could not find grayscale return in samplePassthroughTextures')

    # Table-relative offsets (relative to TB_OFF).
    lines = []
    for p_off, old, new in windows:
        t_off = p_off - 1
        exp_md5 = hashlib.md5(cipher(p_off, old)).hexdigest()
        lines.append('%d %s %s' % (t_off, exp_md5, cipher(p_off, new).hex()))
    open('../module/mr_patch', 'w', newline='\n').write('\n'.join(lines) + '\n')

    c_at = windows[0][0] + DEFINE.find(b'vec3(') + len(b'vec3(')
    open('../module/mr_colour_ks.bin', 'wb').write(keystream(c_at, 17))

    print('TABLE_OFF     =', TB_OFF)
    print('COLOUR_OFF    =', c_at - 1)
    print('stock so md5  =', hashlib.md5(so).hexdigest())
    print()
    for p_off, old, new in windows:
        print(f'window @plain {p_off} ({len(old)} bytes)')
        print('  was :', repr(old.decode('utf-8', 'replace')))
        print('  now :', repr(new.decode('utf-8', 'replace')))
    print()
    print('patch file size:', len('\n'.join(lines)) + 1, 'bytes')


if __name__ == '__main__':
    main()
