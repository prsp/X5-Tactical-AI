/* Set a group into active combat against a target. */
params ["_grp", ["_target", objNull]];
if (isNull _grp || {count units _grp isEqualTo 0}) exitWith {};

[_grp] call X5_fnc_clearWaypoints;
_grp setVariable ["X5_TAI_state", "COMBAT", true];
_grp setBehaviourStrong "COMBAT";
_grp setCombatMode "RED";
_grp setSpeedMode "NORMAL";
_grp setVariable ["X5_TAI_reinforcementRequested", false, true];
_grp setVariable ["X5_TAI_combatStart", diag_tickTime, true];

if (!isNull _target && alive _target) then {
    private _pos = getPosATL _target;
    _grp setVariable ["X5_TAI_lastContact", diag_tickTime, true];
    _grp setVariable ["X5_TAI_lastKnownPos", _pos, true];
    _grp setVariable ["X5_TAI_target", _target, true];

    private _wp = _grp addWaypoint [_pos, 0];
    _wp setWaypointType "SAD";
    _wp setWaypointBehaviour "COMBAT";
    _wp setWaypointCombatMode "RED";
    _wp setWaypointSpeed "FULL";
};
