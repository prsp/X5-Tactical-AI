/* Enter a search state using the group's last known enemy position. */
params ["_grp", ["_pos", []]];
if (isNull _grp || {count units _grp isEqualTo 0}) exitWith {};
if (_pos isEqualTo []) then {
    _pos = _grp getVariable ["X5_TAI_lastKnownPos", []];
};
if (_pos isEqualTo []) exitWith {
    [_grp] call X5_fnc_setPatrolState;
};

[_grp] call X5_fnc_clearWaypoints;
_grp setVariable ["X5_TAI_state", "SEARCH", true];
_grp setVariable ["X5_TAI_searchCenter", _pos, true];
_grp setVariable ["X5_TAI_searchUntil", diag_tickTime + (["combatSearchDuration", 90] call X5_fnc_getSettings), true];
_grp setVariable ["X5_TAI_target", objNull, true];

_grp setBehaviourStrong "COMBAT";
_grp setCombatMode "RED";
_grp setSpeedMode "NORMAL";

private _radius = ["combatSearchRadius", 900] call X5_fnc_getSettings;
for "_i" from 1 to 5 do {
    private _wpPos = [_pos, 50, (_radius min 450), 6, 0, 0.5, 0, [], [_pos]] call BIS_fnc_findSafePos;
    if !(_wpPos isEqualTo []) then {
        private _wp = _grp addWaypoint [_wpPos, 0];
        _wp setWaypointType "MOVE";
        _wp setWaypointBehaviour "COMBAT";
        _wp setWaypointCombatMode "RED";
        _wp setWaypointSpeed "NORMAL";
        _wp setWaypointCompletionRadius 20;
    };
};
