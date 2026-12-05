if (!hasInterface || {uiNamespace getVariable ["mexforBootChecked",false]}) exitWith {};
uiNamespace setVariable ["mexforBootChecked",true];
if (getText (configFile >> "CfgPatches" >> "acre_main" >> "versionStr") != "2.14.0.1064") exitWith {
    diag_log "MEXFOR Complements - ACRE2: version incompatible. Se conserva el instalador de ACRE.";
    call compile preprocessFileLineNumbers "idi\acre\addons\sys_core\steam_boot.sqf";
};
private _result = "mexfor_acre2_boot" callExtension "install";
diag_log format ["MEXFOR Complements - ACRE2: instalador %1",_result];
if (_result == "") then {diag_log "MEXFOR: comprueba que mexfor_acre2_boot_x64.dll esta en la raiz del mod y que Arma puede cargarla."};
