"""Build an uncompressed Arma PBO. The native installer verifies the embedded files."""
from pathlib import Path
import hashlib, struct, sys
src=Path(__file__).parent
root=Path("dist/@MEXFOR_Complements_ACRE2")
(root/"addons").mkdir(parents=True,exist_ok=True)
entries={"config.cpp":(src/"config.cpp").read_bytes(),"boot.sqf":(src/"boot.sqf").read_bytes()}
hashes=[]
for bits in (32,64):
    name=f"acre2_win{bits}.dll"
    data=(Path("upstream/plugin")/name).read_bytes()
    entries["plugin\\"+name]=data
    hashes.append(hashlib.sha256(data).hexdigest().upper())
known=set(Path("previous.txt").read_text(encoding="ascii").split())
assert known and all(len(x)==64 and all(c in '0123456789ABCDEF' for c in x) for x in known)
(src/"hashes.h").write_text(f'constexpr char latest32[]="{hashes[0]}", latest64[]="{hashes[1]}";\n'+"constexpr const char* older[]={"+",".join('"'+x+'"' for x in sorted(known))+"};\n")
header=bytearray(b'\0'+struct.pack('<5I',0x56657273,0,0,0,0)+b'prefix\0mexfor_acre2_boot\0\0')
body=b''
for name,data in entries.items():
    header+=name.encode()+b'\0'+struct.pack('<5I',0,0,0,0,len(data))
    body+=data
pbo=header+bytes(21)+body
(root/'addons/mexfor_acre2_boot.pbo').write_bytes(pbo+b'\0'+hashlib.sha1(pbo).digest())
