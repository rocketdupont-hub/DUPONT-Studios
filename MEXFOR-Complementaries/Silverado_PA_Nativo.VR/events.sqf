paExpected = "";
paSpeaking = "";
paHeld = -1;
paLog = {params ["_line"]; systemChat _line; diag_log text format ["[PA SOLO] %1 %2",diag_tickTime,_line]};
["acre_startedSpeaking",{
 params ["_unit","_onRadio","_id"];
 if (_unit != player) exitWith {};
 if (_onRadio) then {paSpeaking = _id};
 [format ["acre_startedSpeaking | %1 | ID %2 | esperado %3 | %4",if (_onRadio) then {"RADIO"} else {"voz directa"},_id,paExpected,if (_onRadio && {_id == paExpected} && {_id != ""}) then {"ID correcto"} else {"sin coincidencia de radio"}]] call paLog;
}] call CBA_fnc_addEventHandler;
["acre_stoppedSpeaking",{
 params ["_unit","_onRadio"]; if (_unit != player) exitWith {};
 [format ["acre_stoppedSpeaking | radio %1 | ID correlacionado al inicio: %2",_onRadio,if (_onRadio) then {paSpeaking} else {"-"}]] call paLog;
 if (_onRadio) then {paSpeaking = ""};
}] call CBA_fnc_addEventHandler;
paRefreshBindings = { paBindings = [];
{
 private _e = ["ACRE2",_x] call CBA_fnc_getKeybind;
 if (!isNil "_e") then {{if ((_x select 0)>0) then {paBindings pushBackUnique _x}} forEach (_e select 8)};
} forEach ["DefaultPTTKey","AltPTTKey1","AltPTTKey2","AltPTTKey3"];
}; call paRefreshBindings;
(findDisplay 46) displayAddEventHandler ["KeyDown",{
 params ["","_key","_shift","_ctrl","_alt"];
 if (paHeld < 0 && {[_key,[_shift,_ctrl,_alt]] in paBindings}) then {paHeld = _key; ["Tecla PTT pulsada (entrada local)"] call paLog}; false
}];
(findDisplay 46) displayAddEventHandler ["KeyUp",{
 params ["","_key"]; if (_key == paHeld) then {paHeld = -1; ["Tecla PTT soltada (entrada local)"] call paLog}; false
}];

