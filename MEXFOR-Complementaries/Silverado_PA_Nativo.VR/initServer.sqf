waitUntil {sleep 0.2; count allPlayers > 0};
paTruck=createVehicle ["MCT_Silverado_2019_MEXFOR_Empty",[4000,4000,0],[],0,"CAN_COLLIDE"];
if (isNull paTruck) exitWith {diag_log "PA ERROR falta Silverado MCT"};
paTruck setDir 0;
publicVariable "paTruck";
private _ok=[paTruck,["ACRE_VRC110","PA receptora","PARX",false,["driver"],[],"ACRE_PRC152",[],[]],true,{true}] call acre_api_fnc_addRackToVehicle;
diag_log format ["PA solicitud de rack %1",_ok];
