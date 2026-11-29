/* Main server manager with independent patrol/combat scan timers. */
if (!isServer) exitWith {};

private _serverInterval = ["serverLoopInterval",5] call X5_fnc_getSettings;
private _patrolInterval = ["patrolScanInterval",15] call X5_fnc_getSettings;
private _combatInterval = ["combatScanInterval",2] call X5_fnc_getSettings;
private _nextPatrol = diag_tickTime;
private _nextCombat = diag_tickTime;

while {missionNamespace getVariable ["X5_TAI_initialized",false]} do {
    private _now = diag_tickTime;
    private _players = allPlayers select {isPlayer _x && alive _x};

    if !(_players isEqualTo []) then {
        if (_now >= _nextPatrol) then {
            [] call X5_fnc_patrolLoop;
            _nextPatrol = _now + _patrolInterval;
        };

        if (_now >= _nextCombat) then {
            [] call X5_fnc_combatLoop;
            _nextCombat = _now + _combatInterval;
        };
    };

    /* Remove dead/empty group references and fully delete empty groups. */
    private _kept = [];
    {
        private _grp = _x;
        if (!isNull _grp) then {
            private _aliveUnits = units _grp select {alive _x};
            if !(_aliveUnits isEqualTo []) then {
                _kept pushBack _grp;
            } else {
                deleteGroup _grp;
            };
        };
    } forEach (+X5_TAI_groups);
    X5_TAI_groups = _kept;

    sleep _serverInterval;
};
