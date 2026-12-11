"""Minimal APK Signature Scheme v2 signer (RSA-2048, SHA-256)."""
import hashlib, struct, sys, datetime, os
from cryptography import x509
from cryptography.x509.oid import NameOID
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa, padding

def lp(b): return struct.pack('<I', len(b)) + b

def load_or_make_key(keydir):
    kp, cp = os.path.join(keydir, 'key.pem'), os.path.join(keydir, 'cert.der')
    if os.path.exists(kp):
        key = serialization.load_pem_private_key(open(kp,'rb').read(), None)
        return key, open(cp,'rb').read()
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'Signal Lost Debug')])
    now = datetime.datetime(2026,1,1)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now).not_valid_after(now + datetime.timedelta(days=365*30))
            .sign(key, hashes.SHA256()))
    os.makedirs(keydir, exist_ok=True)
    open(kp,'wb').write(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    der = cert.public_bytes(serialization.Encoding.DER)
    open(cp,'wb').write(der)
    return key, der

def main(src, dst, keydir):
    data = open(src,'rb').read()
    eocd = data.rfind(b'PK\x05\x06')
    assert eocd >= 0
    cd_size, cd_off = struct.unpack('<II', data[eocd+12:eocd+20])
    assert cd_off + cd_size == eocd
    assert data[cd_off-16:cd_off] != b'APK Sig Block 42', 'already signed'
    sections = [data[:cd_off], data[cd_off:eocd], data[eocd:]]
    chunks = []
    for s in sections:
        for i in range(0, len(s), 1 << 20):
            c = s[i:i + (1 << 20)]
            chunks.append(hashlib.sha256(b'\xa5' + struct.pack('<I', len(c)) + c).digest())
    top = hashlib.sha256(b'\x5a' + struct.pack('<I', len(chunks)) + b''.join(chunks)).digest()
    key, cert = load_or_make_key(keydir)
    ALG = 0x0103
    digests = lp(lp(struct.pack('<I', ALG) + lp(top)))
    certs = lp(lp(cert))
    signed_data = digests + certs + lp(b'')
    sig = key.sign(signed_data, padding.PKCS1v15(), hashes.SHA256())
    pub = key.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
    signer = lp(signed_data) + lp(lp(struct.pack('<I', ALG) + lp(sig))) + lp(pub)
    v2 = lp(lp(signer))
    pair = struct.pack('<I', 0x7109871a) + v2
    pairs = struct.pack('<Q', len(pair)) + pair
    size = len(pairs) + 8 + 16
    block = struct.pack('<Q', size) + pairs + struct.pack('<Q', size) + b'APK Sig Block 42'
    new_eocd = bytearray(sections[2])
    new_eocd[16:20] = struct.pack('<I', cd_off + len(block))
    open(dst,'wb').write(sections[0] + block + sections[1] + bytes(new_eocd))
    print('signed', dst, 'cert sha256', hashlib.sha256(cert).hexdigest())

if __name__ == '__main__':
    main(*sys.argv[1:4])
