/*
    X5 Tactical AI state machine.

    PATROL      -> detects player -> COMBAT
    COMBAT      -> loses contact -> SEARCH
    SEARCH      -> reacquires player -> COMBAT
    SEARCH      -> timeout -> PATROL
    REINFORCING  is handled by the reinforcement group and can transition to COMBAT/SEARCH.
*/
if (!isServer) exitWith {};

private _threshold = ["combatKnowledgeThreshold",1.5] call X5_fnc_getSettings;
private _radius = ["combatSearchRadius",900] call X5_fnc_getSettings;
private _searchDuration = ["combatSearchDuration",90] call X5_fnc_getSettings;

{
    private _grp = _x;
    if (isNull _grp) then { continue };

    private _unitsAlive = units _grp select {alive _x};
    if (_unitsAlive isEqualTo []) then { continue };

    private _leader = leader _grp;
    if (isNull _leader || {!alive _leader}) then { continue };

    private _state = _grp getVariable ["X5_TAI_state", "PATROL"];
    private _target = _grp getVariable ["X5_TAI_target", objNull];
    private _lastKnown = _grp getVariable ["X5_TAI_lastKnownPos", []];

    private _found = objNull;
    private _players = allPlayers select {
        isPlayer _x && alive _x && {_x distance2D _leader <= _radius}
    };

    /* Prefer the current target, then scan nearby players by knowledge. */
    if (!isNull _target && alive _target && {_target distance2D _leader <= _radius}) then {
        if ((_leader knowsAbout _target) >= _threshold) then {
            _found = _target;
        };
    };

    if (isNull _found) then {
        {
            if ((_leader knowsAbout _x) >= _threshold) exitWith {
                _found = _x;
            };
        } forEach _players;
    };

    switch _state do {
        case "PATROL": {
            if (!isNull _found) then {
                [_grp, _found] call X5_fnc_setCombatState;
            };
        };

        case "COMBAT": {
            if (!isNull _found) then {
                /* Refresh the last known position while contact is maintained. */
                _grp setVariable ["X5_TAI_lastContact", diag_tickTime, true];
                _grp setVariable ["X5_TAI_lastKnownPos", getPosATL _found, true];
                _grp setVariable ["X5_TAI_target", _found, true];

                /* Keep the group's SAD objective current without stacking waypoints. */
                if (count waypoints _grp isEqualTo 0) then {
                    [_grp, _found] call X5_fnc_setCombatState;
                };

                if ((["reinforcementOnCombat",1] call X5_fnc_getSettings) > 0 &&
                    {!(_grp getVariable ["X5_TAI_reinforcementRequested", false])}) then {
                    private _combatStart = _grp getVariable ["X5_TAI_combatStart", diag_tickTime];
                    _grp setVariable ["X5_TAI_combatStart", _combatStart, true];

                    if (diag_tickTime - _combatStart >= (["reinforcementTriggerDelay",20] call X5_fnc_getSettings)) then {
                        _grp setVariable ["X5_TAI_reinforcementRequested", true, true];
                        [_grp, _found] call X5_fnc_requestReinforcement;
                    };
                };
            } else {
                private _lastContact = _grp getVariable ["X5_TAI_lastContact", -1];
                if (!_lastKnown isEqualTo [] && {_lastContact >= 0} && {diag_tickTime - _lastContact <= _searchDuration}) then {
                    [_grp, _lastKnown] call X5_fnc_setSearchState;
                } else {
                    [_grp] call X5_fnc_setPatrolState;
                };
            };
        };

        case "SEARCH": {
            if (!isNull _found) then {
                [_grp, _found] call X5_fnc_setCombatState;
            } else {
                private _until = _grp getVariable ["X5_TAI_searchUntil", -1];
                if (_until > 0 && {diag_tickTime >= _until}) then {
                    [_grp] call X5_fnc_setPatrolState;
                };
            };
        };

        case "REINFORCING": {
            if (!isNull _found) then {
                [_grp, _found] call X5_fnc_setCombatState;
            };
        };
    };
} forEach (+X5_TAI_groups);
