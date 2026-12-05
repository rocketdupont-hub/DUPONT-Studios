import os,struct,pathlib
b=pathlib.Path("mexfor_acre2_boot.pbo").read_bytes();i=0;files=[]
def string():
 global i
 j=b.index(0,i);s=b[i:j].decode();i=j+1;return s
while True:
 name=string();kind,_,_,_,n=struct.unpack_from("<5I",b,i);i+=20
 if not name:
  if kind==0x56657273:
   while string():string()
   continue
  break
 files.append((name,n))
dst=pathlib.Path(os.environ["PA_PLUGIN"])
for name,n in files:
 if name=="plugin\\"+dst.name:dst.write_bytes(b[i:i+n]);break
 i+=n
assert dst.is_file()