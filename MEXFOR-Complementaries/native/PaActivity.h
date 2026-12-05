#pragma once
#include <windows.h>
#include <cmath>
namespace pa_activity {
struct Levels { volatile LONG armed; volatile LONG voiced; };
class Link {
    HANDLE handle;
public:
    Levels* state;
    Link():handle(CreateFileMappingW(INVALID_HANDLE_VALUE,nullptr,PAGE_READWRITE,0,sizeof(Levels),L"Local\\DUPONT_Silverado_PA_Activity_1")),state(handle?static_cast<Levels*>(MapViewOfFile(handle,FILE_MAP_ALL_ACCESS,0,0,sizeof(Levels))):nullptr) {}
    ~Link(){ if(state)UnmapViewOfFile(state); if(handle)CloseHandle(handle); }
};
inline void capture(const short* pcm,int frames,int channels){
    static Link link;
    if(!link.state || frames<=0 || channels<=0)return;
    DWORD now=GetTickCount();
    DWORD armed=static_cast<DWORD>(InterlockedCompareExchange(&link.state->armed,0,0));
    if(!armed || now-armed>250)return;
    double energy=0;
    const int count=frames*channels;
    for(int i=0;i<count;++i){double x=pcm[i];energy+=x*x;}
    if(energy/count>360.0*360.0)InterlockedExchange(&link.state->voiced,static_cast<LONG>(now));
}
}
