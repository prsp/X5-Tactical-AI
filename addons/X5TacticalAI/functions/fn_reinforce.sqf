/* Spawn a reinforcement group near the requesting group */
params ["_grp", ["_target", objNull]];
if (!isServer || {isNull _grp}) exitWith {grpNull};

private _leader = leader _grp;
if (isNull _leader) exitWith {grpNull};

private _dist = ["reinforcementDistance",1200] call X5_fnc_getSettings;
private _pos = [_leader,200,_dist,8,0,0.5,0,[],[getPosATL _leader,getPosATL _leader]] call BIS_fnc_findSafePos;
if (_pos isEqualTo []) exitWith {grpNull};

private _size = ["reinforcementGroupSize",6] call X5_fnc_getSettings;
private _side = side _grp;
private _reinforce = [_pos,_side,_size] call X5_fnc_spawnGroup;
if (isNull _reinforce) exitWith {grpNull};

_reinforce setVariable ["X5_TAI_state", "REINFORCING", true];
_reinforce setVariable ["X5_TAI_parentGroup", _grp, true];

if (!isNull _target && alive _target) then {
    private _wp = _reinforce addWaypoint [getPosATL _target,0];
    _wp setWaypointType "SAD";
    _wp setWaypointBehaviour "COMBAT";
    _wp setWaypointCombatMode "RED";
};

_reinforce
