if (!hasInterface) exitWith {};
waitUntil {!isNull player && {!isNull findDisplay 46} && {!isNil "paTruck"}};
call compile preprocessFileLineNumbers "events.sqf";
removeAllWeapons player;removeAllItems player;removeAllAssignedItems player;
paPoint={
 private _l=paTruck selectionPosition ["mct180_low_l_pos","Memory"];
 private _r=paTruck selectionPosition ["mct180_low_r_pos","Memory"];
 ((_l vectorAdd _r) vectorMultiply 0.5) vectorAdd [0,0.08,0]
};
[] execVM "projection.sqf";
paStation={
 params ["_dist"];
 if (vehicle player!=player) then {moveOut player};
 private _p=paTruck modelToWorld ((call paPoint) vectorAdd [0,_dist,0]);
 player setPosATL [_p#0,_p#1,0]; player setDir (player getDir paTruck);player switchCamera "INTERNAL";
 [format ["Oyente %1 m de referencia; inventario ACRE %2; TS conectado %3",_dist,[] call acre_api_fnc_getCurrentRadioList,[] call acre_api_fnc_isVOIPConnected]] call paLog;
};
paNotice={
 params ["_msg"];hint _msg;[_msg] call paLog;
};
"paTake" addPublicVariableEventHandler {[_this#1] call paNotice};
paSetSpeaker={
 params ["_profile"];
 private _on=_profile>0;
 if (driver paTruck!=player) exitWith {};
 if (paSpeaking!="") exitWith {["Suelta el PTT antes de cambiar el control."] call paLog};
 private _txs=(items player) select {toUpper _x find "ACRE_PRC152_ID_"==0};
 private _rxs=[];
 {private _id=[_x] call acre_api_fnc_getMountedRackRadio;if (!isNil "_id" && {toUpper _id find "ACRE_PRC152_ID_"==0}) then {_rxs pushBackUnique _id}} forEach ([paTruck] call acre_api_fnc_getVehicleRacks);
 if (count _txs!=1 || {count _rxs!=1} || {_txs#0==_rxs#0}) exitWith {["Espera IDs de dos PRC-152 y vuelve a seleccionar la toma."] call paLog};
 private _tx=_txs#0;private _rx=_rxs#0;
 {[_x,16] call acre_api_fnc_setRadioChannel} forEach [_tx,_rx];
 [_tx] call acre_api_fnc_setCurrentRadio; [_rx,_on] call acre_api_fnc_setRadioSpeaker;
 sleep 0.5;
 private _txData=[_tx,"getCurrentChannelData"] call acre_sys_data_fnc_dataEvent;
 private _rxData=[_rx,"getCurrentChannelData"] call acre_sys_data_fnc_dataEvent;
 private _freq=_txData getVariable ["frequencyTX",-1];
 if (_freq<=0 || {_freq!=(_rxData getVariable ["frequencyRX",-2])} || {([_rx] call acre_api_fnc_isRadioSpeaker)!=_on} || {([] call acre_api_fnc_getCurrentRadio)!=_tx} || {([_tx] call acre_api_fnc_getRadioChannel)!=16} || {([_rx] call acre_api_fnc_getRadioChannel)!=16}) exitWith {["FALLO: revisar seleccion, canal, frecuencia o altavoz. No grabar."] call paLog};
 paExpected=_tx;paRx=_rx;publicVariable "paRx"; paHornDSP=_profile==3; publicVariable "paHornDSP"; paProjection=_profile>=2; publicVariable "paProjection";
 private _bind=["ACRE2","DefaultPTTKey"] call CBA_fnc_getKeybind;
 private _keys=[];
 if (!isNil "_bind") then {{_x params ["_dik","_mods"];if (_dik>0) then {private _parts=[];{if (_x) then {_parts pushBack (["Mayus","Ctrl","Alt"]#_forEachIndex)}} forEach _mods;_parts pushBack (keyName _dik);_keys pushBack (_parts joinString "+")}} forEach (_bind#8)};
 private _key=if (_keys isEqualTo []) then {"asignar PTT de radio activa en CBA/ACRE2"} else {_keys joinString " / "};
 paTake=format ["PA %1. Oyente: confirma tu marca y que no llevas radio. Conductor: PRC-152 personal, canal 16, manten %2. Di: Prueba de altavoz policial, uno, dos, tres.",["APAGADO","RADIO V1","PROYECCION V2","PA NATIVO"] select _profile,_key]; publicVariable "paTake";[paTake] call paNotice;
 [format ["TX=%1 RX=%2 MHz=%3",_tx,_rx,_freq]] call paLog;
};
if (player==missionNamespace getVariable ["paDriver",objNull]) then {
 player moveInDriver paTruck;player addItem "ACRE_PRC152";
 {player addAction [_x,{[_this#3] spawn paSetSpeaker},_forEachIndex,5,false,true,"","driver paTruck == _this"]} forEach ["Toma A - apagar altavoz RX","Toma B - radio V1","Toma C - proyeccion V2","Toma D - timbre PA nativo"];
 ["Espera al oyente. Empieza por Toma A. Usa el PTT normal indicado en pantalla."] call paLog;
} else {
 [15] call paStation;
 {player addAction [format ["Oyente: %1 m (%2)",abs _x,["frente","detras"] select (_x<0)],{[_this#3] call paStation},_x]} forEach [3,5,15,25,30,50,-15];
 player addAction ["Oyente: copiloto",{player moveInCargo paTruck;player switchCamera "INTERNAL"}];
 player addAction ["Oyente: marca de pasada",{
 if (vehicle player!=player) then {moveOut player}; player setPosATL [4000,3985,0];player setDir 0;player switchCamera "INTERNAL";
 }];
 player addAction ["Verificar receptor y ausencia de radio",{
 private _radios=[] call acre_api_fnc_getCurrentRadioList;
 private _hw=(items player+assignedItems player) select {toUpper _x find "ACRE_"==0 || {_x=="ItemRadio"}};
 private _info=if (isNil "paRx") then {"esperando receptor"} else {format ["RX altavoz=%1 posicion nativa ASL=%2 | proyeccion instalada=%3 seleccionada=%4", [paRx] call acre_api_fnc_isRadioSpeaker,[paRx,"getExternalAudioPosition"] call acre_sys_data_fnc_physicalEvent,missionNamespace getVariable ["paV2Ready",false],missionNamespace getVariable ["paProjection",false]]};
 [format ["Inventario %1; radios accesibles %2; TS=%3; %4",_hw,_radios,[] call acre_api_fnc_isVOIPConnected,_info]] call paNotice;
 }];
};


