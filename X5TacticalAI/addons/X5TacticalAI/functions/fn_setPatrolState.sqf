/* Return a group to patrol behavior around its stored patrol center. */
params ["_grp"];
if (isNull _grp || {count units _grp isEqualTo 0}) exitWith {};

[_grp] call X5_fnc_clearWaypoints;
_grp setVariable ["X5_TAI_state", "PATROL", true];
_grp setVariable ["X5_TAI_target", objNull, true];
_grp setVariable ["X5_TAI_lastContact", -1, true];
_grp setVariable ["X5_TAI_searchUntil", -1, true];

_grp setBehaviourStrong "SAFE";
_grp setCombatMode "YELLOW";
_grp setSpeedMode "LIMITED";

private _center = _grp getVariable ["X5_TAI_patrolCenter", getPosATL (leader _grp)];
private _radius = ["patrolAreaRadius", 500] call X5_fnc_getSettings;

for "_i" from 1 to 4 do {
    private _wpPos = [_center, 50, _radius, 6, 0, 0.5, 0, [], [_center]] call BIS_fnc_findSafePos;
    if !(_wpPos isEqualTo []) then {
        private _wp = _grp addWaypoint [_wpPos, 0];
        _wp setWaypointType "MOVE";
        _wp setWaypointBehaviour "SAFE";
        _wp setWaypointCombatMode "YELLOW";
        _wp setWaypointSpeed "LIMITED";
        _wp setWaypointCompletionRadius 25;
    };
};
