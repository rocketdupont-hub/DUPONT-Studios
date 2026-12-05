#include "PaActivity.h"
#include <cstring>
extern "C" __declspec(dllexport) void __stdcall RVExtensionVersion(char* out,int n){if(n>1){out[0]='1';out[1]=0;}}
extern "C" __declspec(dllexport) void __stdcall RVExtension(char* out,int n,const char* command){
    static pa_activity::Link link;
    if(n<2)return;
    out[0]='0';out[1]=0;
    if(!link.state)return;
    if(std::strcmp(command,"off")==0){InterlockedExchange(&link.state->armed,0);InterlockedExchange(&link.state->voiced,0);return;}
    if(std::strcmp(command,"poll")!=0)return;
    DWORD now=GetTickCount();
    InterlockedExchange(&link.state->armed,static_cast<LONG>(now));
    DWORD voiced=static_cast<DWORD>(InterlockedCompareExchange(&link.state->voiced,0,0));
    if(voiced && now-voiced<150)out[0]='1';
}
