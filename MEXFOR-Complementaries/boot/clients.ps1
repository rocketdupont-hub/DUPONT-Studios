param([string]$Bits,[string]$Version,[string]$Tag)
$ErrorActionPreference='Stop'
$uri="https://files.teamspeak-services.com/releases/client/$Version/TeamSpeak3-Client-win$Bits-$Version.exe"
curl.exe -fLsS --connect-timeout 10 --max-time 65 $uri -o ts-installer.exe
if($LASTEXITCODE){throw "No se pudo obtener el cliente oficial $Version/$Bits"}
7z x -y -ots-client ts-installer.exe | Out-Null
$exe=Get-ChildItem ts-client -Recurse -Filter "ts3client_win$Bits.exe" | Select-Object -First 1
if(!$exe){throw 'No se pudo extraer TeamSpeak'}
$vi=$exe.VersionInfo
if("$($vi.FileMajorPart).$($vi.FileMinorPart).$($vi.FileBuildPart)" -ne $Version){throw 'Version incorrecta'}
gh release download $Tag -R $env:GITHUB_REPOSITORY -p mexfor_acre2_boot.pbo
if($LASTEXITCODE){throw 'No PBO'}
Copy-Item "runtime/$Bits/X3DAudio1_7.dll" $exe.DirectoryName -Force
$plugins=Join-Path $exe.DirectoryName plugins
New-Item $plugins -ItemType Directory -Force | Out-Null
$env:PA_PLUGIN=Join-Path $plugins "acre2_win$Bits.dll"
python "$PSScriptRoot/extract.py"
if($LASTEXITCODE){throw 'No plugin'}
$proc=Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName -ArgumentList '-localconfig','-nosingleinstance' -WindowStyle Hidden -PassThru
try{
 for($i=0;$i -lt 40;$i++){
  Start-Sleep -Seconds 1
  $logs=Get-ChildItem $exe.DirectoryName,(Join-Path $env:APPDATA TS3Client) -Recurse -File -Filter 'ts3client*.log' -ErrorAction SilentlyContinue
  if($logs -and ($logs|Select-String -Pattern 'MEXFOR Complements - ACRE2 initialized' -Quiet)){Write-Host "Verified genuine TeamSpeak $Version Windows $Bits initialized branch";return}
  if($proc.HasExited){break}
 }
 if($logs){$logs|ForEach-Object {Get-Content $_.FullName -Tail 30}}
 throw 'El cliente real no confirmó ts3plugin_init'
}finally{if(!$proc.HasExited){$proc.Kill()}}