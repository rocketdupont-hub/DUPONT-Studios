using System;
using System.Runtime.InteropServices;
using System.Reflection;
[assembly:AssemblyFileVersion("VERSION")]
class Probe {
 [DllImport("kernel32",CharSet=CharSet.Unicode,SetLastError=true)]static extern IntPtr LoadLibrary(string path);
 [DllImport("kernel32",CharSet=CharSet.Ansi,ExactSpelling=true)]static extern IntPtr GetProcAddress(IntPtr h,string name);
 [UnmanagedFunctionPointer(CallingConvention.Cdecl)]delegate int Api();
 static int Main(string[] args){
  var h=LoadLibrary(args[0]);if(h==IntPtr.Zero){Console.WriteLine("LoadLibrary Win32 error "+Marshal.GetLastWin32Error());return 1;}
  var f=GetProcAddress(h,"ts3plugin_apiVersion");if(f==IntPtr.Zero){Console.WriteLine("ts3plugin_apiVersion missing");return 2;}
  int value=((Api)Marshal.GetDelegateForFunctionPointer(f,typeof(Api)))();
  Console.WriteLine("TeamSpeak VERSION API "+value);
  return value==int.Parse(args[1])?0:3;
 }
}