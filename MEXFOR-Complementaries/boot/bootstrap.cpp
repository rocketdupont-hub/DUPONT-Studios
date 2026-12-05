#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <wincrypt.h>
#include <shlobj.h>
#include <tlhelp32.h>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>
#include <set>
#include <map>
#include <array>
#include <cstdio>
#include <cstring>
#include <cstdint>
#include <stdexcept>
#include "hashes.h"

namespace fs=std::filesystem;
using Bytes=std::vector<unsigned char>;
using Path=fs::path;
static const wchar_t title[]=L"MEXFOR Complements - ACRE2";
static const char stock64[]="01E9DDCC9DD45EBD494EF7B9458FCA5946A30C4FBE9C9D79DA87B3855ECDBA6E";
static HMODULE module;
static void require(bool value,const char* message){if(!value)throw std::runtime_error(message);}
static std::string digest(const Bytes& bytes){
    std::array<unsigned char,32> hash{};
    HCRYPTPROV provider=0;HCRYPTHASH ctx=0;DWORD len=32;
    require(CryptAcquireContextW(&provider,nullptr,nullptr,PROV_RSA_AES,CRYPT_VERIFYCONTEXT)!=FALSE,"No se pudo inicializar SHA-256.");
    bool ok=CryptCreateHash(provider,CALG_SHA_256,0,0,&ctx) &&
        CryptHashData(ctx,bytes.data(),static_cast<DWORD>(bytes.size()),0) &&
        CryptGetHashParam(ctx,HP_HASHVAL,hash.data(),&len,0);
    if(ctx)CryptDestroyHash(ctx);
    CryptReleaseContext(provider,0);
    require(ok && len==32,"Error al verificar SHA-256.");
    char hex[65]={};for(size_t i=0;i<32;++i)std::snprintf(hex+i*2,3,"%02X",hash[i]);return hex;
}
static Bytes read(const Path& p){
    std::ifstream in(p,std::ios::binary|std::ios::ate);
    auto n=in.tellg();
    require(n>0 && n<=16*1024*1024,"Archivo ausente o incompatible.");
    Bytes b(static_cast<size_t>(n));in.seekg(0);in.read(reinterpret_cast<char*>(b.data()),n);
    require(in.good(),"Lectura incompleta.");return b;
}
struct Plugin {bool x64;const char* name() const {return x64?"acre2_win64.dll":"acre2_win32.dll";}
    const char* expected() const {return x64?latest64:latest32;}
    const char* original() const {return x64?stock64:"EA52AC6AF6AD002D4374741F54571BA37DF5B49C8AEC50EB0DFBD4DDB652C52D";}
};
static Bytes payload(const Path& p,Plugin plugin){
    auto b=read(p);size_t cursor=0,offset=0,target=0,size=0;
    auto str=[&](){size_t start=cursor;while(cursor<b.size() && b[cursor])++cursor;
        require(cursor<b.size(),"Cabecera PBO incompleta.");++cursor;
        return std::string(reinterpret_cast<char*>(&b[start]),cursor-start-1);};
    auto word=[&](){require(cursor+4<=b.size(),"Cabecera PBO incompleta.");uint32_t n;std::memcpy(&n,&b[cursor],4);cursor+=4;return n;};
    for(;;){auto name=str();auto type=word();word();word();word();auto len=word();
        if(name.empty()){if(type==0x56657273){while(!str().empty())str();continue;}break;}
        if(name==std::string("plugin\\")+plugin.name()){require(!size && !type,"Payload PBO incompatible.");target=offset;size=len;}
        offset+=len;require(offset<=b.size(),"Longitud PBO incorrecta.");
    }
    require(size && cursor+offset<=b.size(),"Falta la DLL del branch en el PBO.");
    Bytes dll(b.begin()+cursor+target,b.begin()+cursor+target+size);
    require(digest(dll)==plugin.expected(),"La DLL del PBO no coincide con la version publicada.");return dll;
}
static bool previous(const std::string& value){for(auto hash:older)if(value==hash)return true;return false;}
static std::wstring reg(HKEY hive,REGSAM view,const wchar_t* key){
    HKEY h=nullptr;if(RegOpenKeyExW(hive,L"Software\\TeamSpeak 3 Client",0,KEY_READ|view,&h)!=ERROR_SUCCESS)return {};
    wchar_t buf[32768]={};DWORD bytes=sizeof(buf),type=0;
    auto result=RegQueryValueExW(h,key,nullptr,&type,reinterpret_cast<BYTE*>(buf),&bytes);RegCloseKey(h);
    return result==ERROR_SUCCESS && type==REG_SZ && bytes<sizeof(buf)?buf:L"";
}
using Targets=std::map<Path,Plugin>;
static bool supported(const Path& exe){
    DWORD unused=0,size=GetFileVersionInfoSizeW(exe.c_str(),&unused);
    if (!size)return false;
    Bytes data(size);void* ptr=nullptr;UINT length=0;
    if(!GetFileVersionInfoW(exe.c_str(),0,size,data.data()) || !VerQueryValueW(data.data(),L"\\",&ptr,&length) || length<sizeof(VS_FIXEDFILEINFO))return false;
    const auto* v=static_cast<const VS_FIXEDFILEINFO*>(ptr);
    int minor=LOWORD(v->dwFileVersionMS),patch=HIWORD(v->dwFileVersionLS);
    return HIWORD(v->dwFileVersionMS)==3 && ((minor==3 && patch>=1 && patch<=2) || (minor==5 && patch<=6) || (minor==6 && patch<=2));
}
static Targets locations(){
    PWSTR raw=nullptr;require(SUCCEEDED(SHGetKnownFolderPath(FOLDERID_RoamingAppData,0,nullptr,&raw)),"No se encontro AppData.");
    Path roaming=Path(raw)/L"TS3Client";CoTaskMemFree(raw);Targets result;
    for(auto hive:{HKEY_CURRENT_USER,HKEY_LOCAL_MACHINE})for(REGSAM view:{KEY_WOW64_64KEY,KEY_WOW64_32KEY}){
        auto install=reg(hive,view,nullptr);
        if(install.empty() || !Path(install).is_absolute())continue;
        auto config=reg(hive,view,L"ConfigLocation");
        Path root=config==L"0"?roaming:Path(install);
        for(bool x64:{false,true}){
            Plugin plugin{x64};Path exe=Path(install)/(x64?L"ts3client_win64.exe":L"ts3client_win32.exe");
            if(fs::exists(exe) && supported(exe))result.emplace(root/L"plugins"/plugin.name(),plugin);
        }
    }
    return result;
}
static bool clientOpen(){
    HANDLE s=CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS,0);require(s!=INVALID_HANDLE_VALUE,"No se pudo comprobar TeamSpeak.");
    PROCESSENTRY32W e{};e.dwSize=sizeof(e);bool open=false;
    if(Process32FirstW(s,&e))do{if(!_wcsicmp(e.szExeFile,L"ts3client_win64.exe") || !_wcsicmp(e.szExeFile,L"ts3client_win32.exe")){open=true;break;}}while(Process32NextW(s,&e));
    CloseHandle(s);return open;
}
static const char* inspect(const Path& dest,Plugin plugin){
    Path backup=dest.wstring()+L".mexfor-original";
    if(!fs::exists(dest))return "first";
    auto hash=digest(read(dest));if(hash==plugin.expected())return "current";
    require(hash==plugin.original() || previous(hash),"La DLL activa es desconocida. Se conservaron los archivos.");
    if(fs::exists(backup))require(digest(read(backup))==plugin.original(),"El respaldo original no coincide.");
    return hash==plugin.original()?"stock":"upgrade";
}
static void install(const Path& dest,Plugin plugin,const Bytes& dll){
    Path dir=dest.parent_path();
    const std::string state=inspect(dest,plugin);if(state=="current")return;
    fs::create_directories(dir);
    wchar_t temp[MAX_PATH]={};require(GetTempFileNameW(dir.c_str(),L"mxp",0,temp)!=0,"No se pudo crear un archivo temporal en plugins.");
    try{
        std::ofstream out(Path(temp),std::ios::binary|std::ios::trunc);out.write(reinterpret_cast<const char*>(dll.data()),dll.size());out.close();
        require(out.good() && digest(read(temp))==plugin.expected(),"Error al verificar la escritura.");
        Path backup=dest.wstring()+L".mexfor-original";
        bool ok=state=="first"?MoveFileExW(temp,dest.c_str(),MOVEFILE_WRITE_THROUGH):
            ReplaceFileW(dest.c_str(),temp,state=="stock" && !fs::exists(backup)?backup.c_str():nullptr,0,nullptr,nullptr);
        require(ok,"No se pudo reemplazar la DLL. Cierra TeamSpeak y revisa los permisos de plugins.");
        require(digest(read(dest))==plugin.expected(),"No se pudo verificar el archivo instalado.");
    }catch(...){DeleteFileW(temp);throw;}
}
static const char* run(){
    if(wcsstr(GetCommandLineW(),L"-skipAcrePluginCopy"))return "skipped";
    auto dirs=locations();require(!dirs.empty(),"No se encontro un cliente TeamSpeak 3 compatible en el registro de Windows (3.3.1 a 3.6.2, x86/x64).");
    std::wstring changed;for(const auto& d:dirs)if(std::string(inspect(d.first,d.second))!="current")changed+=d.first.wstring()+L"\n";
    if(changed.empty())return "current";
    wchar_t path[32768];DWORD n=GetModuleFileNameW(module,path,32768);require(n && n<32768,"No se encontro el directorio del mod.");
    auto pbo=Path(path).parent_path()/L"addons"/L"mexfor_acre2_boot.pbo";
    std::map<bool,Bytes> verified;for(const auto& d:dirs)if(!verified.count(d.second.x64))verified.emplace(d.second.x64,payload(pbo,d.second));
    while(clientOpen()){
        if(MessageBoxW(nullptr,L"Cierra TeamSpeak 3 para instalar la nueva versiÃ³n y pulsa Reintentar. Cancelar pospone la actualizaciÃ³n hasta el prÃ³ximo inicio de Arma 3.",title,MB_RETRYCANCEL|MB_ICONINFORMATION)==IDCANCEL)return "deferred";
    }
    for(const auto& d:dirs)install(d.first,d.second,verified.at(d.second.x64));
    auto msg=L"Se ha instalado MEXFOR Complements - ACRE2 (PA v7).\n\nEl plugin de TeamSpeak 3 se ha copiado o actualizado en:\n"+changed+L"\nAbre TeamSpeak 3 y comprueba que MEXFOR Complements - ACRE2 estÃ© habilitado en Complementos.";
    MessageBoxW(nullptr,msg.c_str(),title,MB_OK|MB_ICONINFORMATION);return "installed";
}
extern "C" __declspec(dllexport) void __stdcall RVExtensionVersion(char* out,int n){if(n>0)std::snprintf(out,n,"1.0");}
extern "C" __declspec(dllexport) void __stdcall RVExtension(char* out,int n,const char* cmd){
    if(n<1)return;const char* status="unsupported";
    if(!std::strcmp(cmd,"install"))try{status=run();}catch(const std::exception& err){MessageBoxA(nullptr,err.what(),"MEXFOR Complements - ACRE2",MB_OK|MB_ICONWARNING);status="error";}
    std::snprintf(out,n,"%s",status);
}
BOOL WINAPI DllMain(HINSTANCE h,DWORD reason,LPVOID){if(reason==DLL_PROCESS_ATTACH)module=h;return TRUE;}
