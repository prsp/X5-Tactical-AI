/* Spawn one patrol around a player */
params ["_player"];
if (!isServer || {isNull _player} || {!alive _player}) exitWith {grpNull};

private _pos = [
    getPosATL _player,
    ["patrolSpawnDistanceMin",700] call X5_fnc_getSettings,
    ["patrolSpawnDistanceMax",1200] call X5_fnc_getSettings
] call X5_fnc_findSpawnPos;

if (_pos isEqualTo []) exitWith {grpNull};

private _min = ["patrolGroupSizeMin",4] call X5_fnc_getSettings;
private _max = ["patrolGroupSizeMax",8] call X5_fnc_getSettings;
private _size = _min + floor random ((_max - _min + 1) max 1);
private _side = switch (["side",0] call X5_fnc_getSettings) do {
    case 1: {west};
    case 2: {resistance};
    default {east};
};

private _grp = [_pos,_side,_size] call X5_fnc_spawnGroup;
if (isNull _grp) exitWith {grpNull};

_grp setVariable ["X5_TAI_ownerPlayer", _player, true];
_grp setVariable ["X5_TAI_patrolCenter", getPosATL _player, true];

[_grp, getPosATL _player] spawn {
    params ["_grp","_center"];
    if (isNull _grp) exitWith {};

    private _radius = ["patrolAreaRadius",500] call X5_fnc_getSettings;
    private _count = 0;

    while {!isNull _grp && {count units _grp > 0} && {_count < 8}} do {
        private _wpPos = [_center,50,_radius,6,0,0.5,0,[],[_center]] call BIS_fnc_findSafePos;
        private _wp = _grp addWaypoint [_wpPos,0];
        _wp setWaypointType "MOVE";
        _wp setWaypointBehaviour "SAFE";
        _wp setWaypointCombatMode "YELLOW";
        _wp setWaypointSpeed "LIMITED";
        _wp setWaypointCompletionRadius 25;
        _count = _count + 1;
    };

    [_grp] spawn X5_fnc_patrolLoop;
};

_grp
