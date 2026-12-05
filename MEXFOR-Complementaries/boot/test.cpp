#include "bootstrap.cpp"
#include <iostream>
int wmain(int argc,wchar_t** argv){
    if(argc!=5)return 1;
    Plugin plugin{std::wstring(argv[1])==L"64"};
    Path dir=argv[2],pbo=argv[3],original=argv[4],dest=dir/plugin.name();
    fs::create_directories(dir);
    auto dll=payload(pbo,plugin);
    require(std::string(inspect(dest,plugin))=="first","first");
    install(dest,plugin,dll);require(std::string(inspect(dest,plugin))=="current","current");
    auto time=fs::last_write_time(dest);install(dest,plugin,dll);require(fs::last_write_time(dest)==time,"idempotence");
    if(fs::exists(original)){
    fs::copy_file(original,dest,fs::copy_options::overwrite_existing);
    install(dest,plugin,dll);
    require(digest(read(dest.wstring()+L".mexfor-original"))==plugin.original(),"backup");
    }
    if(plugin.x64){
        Path old=L"previous64.dll";require(previous(digest(read(old))),"unknown previous");
        fs::copy_file(old,dest,fs::copy_options::overwrite_existing);install(dest,plugin,dll);
        require(std::string(inspect(dest,plugin))=="current","upgrade");
    }
    {std::ofstream unknown(dest,std::ios::binary);unknown<<"other";}
    bool refused=false;try{install(dest,plugin,dll);}catch(...){refused=true;}
    require(refused && read(dest)==Bytes({'o','t','h','e','r'}),"unexpected overwrite");
    std::cout<<"PASS first install, existing, stock backup, upgrade eligibility, unrelated file\n";
}