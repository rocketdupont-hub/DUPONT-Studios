$ErrorActionPreference='Stop'
$src=(Resolve-Path 'MEXFOR-Complementaries/boot').Path
# Preserve official stock DLLs for the atomic-upgrade tests.
# CI downloads signed-off ACRE2 archives if the checkout has no release binaries.
$archive=Join-Path $env:RUNNER_TEMP 'DXSDK_Jun10.exe'
curl.exe --fail --retry 3 -L -o $archive 'https://download.microsoft.com/download/a/e/7/ae743f1f-632b-4809-87a9-aa1bb3458e31/DXSDK_Jun10.exe'
if($LASTEXITCODE){throw 'DirectX SDK'}
$dx=Join-Path $env:RUNNER_TEMP 'dxsdk'
7z x $archive "-o$dx" -y | Out-Null
$x3d=Get-ChildItem $dx -Recurse -Filter x3daudio.lib | Where-Object {$_.Directory.Name -eq 'x64'} | Select-Object -First 1
$env:DXSDK_DIR=$x3d.Directory.Parent.Parent.FullName
$tags=gh api --paginate "repos/$env:GITHUB_REPOSITORY/releases?per_page=100" --jq '.[].tag_name'
if ($LASTEXITCODE){throw 'Previous builds'}
$hashes=foreach($tag in $tags){
 if ($tag -notmatch '^pa-test-\d+$'){continue}
 $dir=Join-Path $env:RUNNER_TEMP $tag
 gh release download $tag -R $env:GITHUB_REPOSITORY -D $dir -p MEXFOR-PA-Setup.exe -p SHA256.txt
 if($LASTEXITCODE){throw $tag}
 $exe=Join-Path $dir MEXFOR-PA-Setup.exe
 if ((Get-FileHash $exe).Hash -ne (Get-Content (Join-Path $dir SHA256.txt) -Raw).Trim()){throw 'Previous installer hash'}
 $asm=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes($exe))
 $stream=$asm.GetManifestResourceStream('silverado.dll')
 if($tag -eq 'pa-test-7'){$f=[IO.File]::Create((Join-Path $pwd previous64.dll));try{$stream.CopyTo($f)}finally{$f.Dispose()};$stream.Position=0}
 try{(Get-FileHash -InputStream $stream).Hash}finally{$stream.Dispose()}
}
$hashes | Sort-Object -Unique | Set-Content previous.txt -Encoding ascii
Push-Location upstream
git apply ../MEXFOR-Complementaries/patches/Silverado_PA.patch
if($LASTEXITCODE){throw 'DSP patch'}
git apply ../MEXFOR-Complementaries/patches/TS_Diagnostico.patch
if($LASTEXITCODE){throw 'Diagnostics patch'}
Pop-Location
$cb='upstream/extensions/src/ACRE2TS/TSCallbacks_init.cpp'
$s=[IO.File]::ReadAllText((Resolve-Path $cb)).Replace('return ACRE_NAME;', 'return "MEXFOR Complements - ACRE2";').Replace('    // if PluginID was already loaded.', '    ts3Functions.logMessage("MEXFOR Complements - ACRE2 initialized", LogLevel_INFO, "MEXFOR", 0);' + [Environment]::NewLine + '    // if PluginID was already loaded.')
[IO.File]::WriteAllText((Resolve-Path $cb),$s)
foreach($bits in 32,64){
 $platform=if($bits -eq 64){'x64'}else{'Win32'}
 cmake -S upstream/extensions -B "build$bits" -G "Visual Studio 17 2022" -A $platform -DCMAKE_POLICY_VERSION_MINIMUM=3.5
 if($LASTEXITCODE){throw 'cmake configure'}
 cmake --build "build$bits" --config RelWithDebInfo --target ACRE2TS --parallel 3
 if($LASTEXITCODE){throw 'cmake build'}
}
python "$src/build.py"
if($LASTEXITCODE){throw 'PBO'}
$vs=& "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
$vc=Join-Path $vs 'VC\Auxiliary\Build\vcvarsall.bat'
$mod=(Resolve-Path 'dist/@MEXFOR_Complements_ACRE2').Path
foreach($bits in 32,64){
 $arch=if($bits -eq 64){'x64'}else{'x86'}
 $dll=if($bits -eq 64){'mexfor_acre2_boot_x64.dll'}else{'mexfor_acre2_boot.dll'}
 cmd /d /c "call `"$vc`" $arch >nul && cl /nologo /std:c++17 /EHsc /utf-8 /MT /O2 /LD `"$src\bootstrap.cpp`" /link /OUT:`"$mod\$dll`" uuid.lib shell32.lib ole32.lib advapi32.lib version.lib user32.lib"
 if($LASTEXITCODE){throw 'Arma extension'}
 cmd /d /c "call `"$vc`" $arch >nul && cl /nologo /std:c++17 /EHsc /utf-8 /MT /O2 `"$src\test.cpp`" /link /OUT:probeInstall.exe uuid.lib shell32.lib ole32.lib advapi32.lib version.lib user32.lib"
 if($LASTEXITCODE){throw 'Test harness'}
 # The hosted runner lacks the DirectX legacy runtime supplied with Arma.
 $cab=Get-ChildItem $dx -Recurse -Filter "*X3DAudio_${arch}.cab" | Where-Object Name -match 'Feb2010' | Select-Object -First 1
 if(!$cab){throw "Falta el redistribuible X3DAudio 1.7 $arch"}
 $rt=New-Item -Force -ItemType Directory "runtime/$bits"
 & expand.exe '-F:X3DAudio1_7.dll' $cab.FullName $rt.FullName
 if($LASTEXITCODE){throw "DirectX runtime $arch"}
 Copy-Item (Join-Path $rt.FullName 'X3DAudio1_7.dll') ./X3DAudio1_7.dll -Force
 $original="stock$bits.dll"
 & .\probeInstall.exe $bits "test$bits" "$mod/addons/mexfor_acre2_boot.pbo" $original;if($LASTEXITCODE){throw 'Install test'}
 foreach($ver in '3.3.1','3.3.2','3.5.0','3.5.1','3.5.2','3.5.3','3.5.4','3.5.5','3.5.6','3.6.0','3.6.1','3.6.2'){
  $api=if($ver -like '3.6.*'){26}elseif($ver -like '3.5.*'){24}else{23}
  (Get-Content "$src/probe.cs" -Raw).Replace('VERSION',"$ver.0") | Set-Content host.cs
  & "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo "/platform:$arch" /out:host.exe host.cs
  if($LASTEXITCODE){throw 'Compile SDK probe'}
  & .\host.exe (Resolve-Path "upstream/plugin/acre2_win$bits.dll").Path $api
  if($LASTEXITCODE){throw "Plugin ABI $ver / $arch"}
 }
}
Copy-Item "$src/README.txt" "$mod/LEEME.txt"
Copy-Item MEXFOR-Complementaries/LICENSE "$mod/LICENSE.txt"
Get-ChildItem $mod -File | Where-Object Extension -in '.exp','.lib' | Remove-Item
Compress-Archive -Path $mod -DestinationPath MEXFOR-Complements-ACRE2.zip
