// Adapt only this mission's stereo speaker feed. The listener keeps ACRE's normal voice and headset paths.
waitUntil {sleep 0.2; !isNil "acre_sys_core_speakingHandle" && {acre_sys_core_speakingHandle >= 0}};
private _source = preprocessFileLineNumbers "\idi\acre\addons\sys_core\fnc_speaking.sqf";
private _needle = "_speakingRadios pushBack _params";
private _index = _source find _needle;
if (_index < 0 || {((_source select [_index + count _needle]) find _needle) >= 0}) exitWith {
    ["PA V2 NO DISPONIBLE: version incompatible del procesamiento de ACRE. Se conserva V1."] call paLog;
};
paProjectVoice = {
    params ["_packet","_receiver","_knob","_master","_nativeAttenuation"];
    if (!(_packet#3) || {!(missionNamespace getVariable ["paProjection",false])} ||
        {toLower _receiver != toLower (missionNamespace getVariable ["paRx",""])} || {isNull paTruck}) exitWith {_packet};
    private _grille = paTruck modelToWorldVisualWorld (call paPoint);
    private _ears = acre_player modelToWorldVisualWorld (acre_player selectionPosition "pilot");
    private _ray = _grille vectorDiff _ears;
    private _distance = vectorMagnitude _ray;
    // At 30 real metres the native near-field speaker is rendered at 3 m.
    // Beyond the target zone let apparent distance rise at one metre per metre.
    private _apparent = (0.1 * (_distance min 30)) + ((_distance - 30) max 0);
    private _out = +_packet;
    if (missionNamespace getVariable ["paHornDSP",false]) then {_out set [2,7301]};
    _out set [4,_ears vectorAdd ((vectorNormalized _ray) vectorMultiply _apparent)];
    private _wall = [_grille,_ears,paTruck] call acre_sys_core_fnc_findOcclusion;
    private _shell = if (vehicle acre_player == acre_player) then {1} else {_nativeAttenuation};
    private _front = ((vectorDirVisual paTruck) vectorDotProduct (vectorNormalized (_ears vectorDiff _grille))) max 0;
    private _level = (2 * _knob) min 1.6;
    _out set [0,_level * _master * _shell * (_wall ^ 3) * (0.75 + 0.25 * _front)];
    _out
};
// Insert after ACRE has assembled one active receiver and before serialization.
private _insertion = "_params = [_params,_recRadio,_radioVolume,_volumeModifier,_attenuate] call paProjectVoice; ";
private _adapted = compile ((_source select [0,_index]) + _insertion + (_source select [_index]));
if (isNil "_adapted" || {str _adapted == "{}"}) exitWith {["PA V2: compilacion fallida, sigue V1."] call paLog};
private _old = acre_sys_core_speakingHandle;
acre_sys_core_speakingHandle = [_adapted,0.06,[]] call CBA_fnc_addPerFrameHandler;
[_old] call CBA_fnc_removePerFrameHandler;
paV2Ready = true;
["PA V2: proyeccion disponible en este cliente."] call paLog;


