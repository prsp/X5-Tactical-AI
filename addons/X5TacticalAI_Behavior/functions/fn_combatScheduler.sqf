/*
    X5 Tactical AI - Combat Scheduler

    Central scheduler for the X5 behavior layer.

    Goals:
      - Do not run every registered group every scheduler tick.
      - Keep combat groups responsive.
      - Give idle groups periodic inspection so they can enter combat.
      - Stagger work instead of creating one permanent loop per group.
      - Keep all existing behavior functions unchanged.

    Scheduling model:
      - Scheduler wakes every ~0.1s by default.
      - A small budget of groups is processed per tick.
      - Active groups are eligible about every 0.5s.
      - Idle groups are inspected about every 2s.
      - A round-robin cursor prevents the same idle groups from starving.

    This is group-level scheduling. Event-driven systems such as HitPart
    and FiredNear remain independent and can react immediately.
*/

if (!isServer && {hasInterface}) exitWith {};

private _groups = call X5_fnc_getRegisteredGroups;
if (_groups isEqualTo []) exitWith {false};

private _now = diag_tickTime;

private _budget = missionNamespace getVariable [
    "X5_TAI_schedulerBudget",
    2
];

private _activeInterval = missionNamespace getVariable [
    "X5_TAI_schedulerActiveInterval",
    0.5
];

private _idleInterval = missionNamespace getVariable [
    "X5_TAI_schedulerIdleInterval",
    2
];

private _cursor = missionNamespace getVariable [
    "X5_TAI_schedulerCursor",
    0
];

private _dueActive = [];
private _dueIdle = [];

// ------------------------------------------------------------
// Build a lightweight priority list.
//
// Active groups are those already involved in a known/recent threat
// or an X5 tactical action. Everything else is considered idle.
// ------------------------------------------------------------

{
    private _group = _x;

    if (
        !isNull _group &&
        {local _group} &&
        {_group getVariable ["X5_behaviorEnabled", true]}
    ) then
    {
        private _nextRun = _group getVariable [
            "X5_schedulerNextRun",
            0
        ];

        if (_now >= _nextRun) then
        {
            private _lastEnemy = _group getVariable [
                "X5_lastKnownEnemy",
                objNull
            ];

            private _lastEnemyTime = _group getVariable [
                "X5_lastKnownEnemyTime",
                -1
            ];

            private _lostTimeout = missionNamespace getVariable [
                "X5_TAI_behaviorLostTimeout",
                15
            ];

            private _hasRecentEnemy = (
                !isNull _lastEnemy &&
                {alive _lastEnemy} &&
                {_lastEnemyTime >= 0} &&
                {(_now - _lastEnemyTime) < _lostTimeout}
            );

            private _hasCombatState =
                _group getVariable ["X5_behaviorOverrideActive", false] ||
                _group getVariable ["X5_combatMovementActive", false] ||
                _group getVariable ["X5_tacticalPeekActive", false] ||
                _group getVariable ["X5_advancedCoverActive", false];

            private _gunfireTime = _group getVariable [
                "X5_lastHeardGunfireTime",
                -1
            ];

            private _hasRecentGunfire = (
                _gunfireTime >= 0 &&
                {(_now - _gunfireTime) < 25}
            );

            if (_hasRecentEnemy || _hasCombatState || _hasRecentGunfire) then
            {
                _dueActive pushBack _group;
            }
            else
            {
                _dueIdle pushBack _group;
            };
        };
    };
} forEach _groups;

// ------------------------------------------------------------
// Active groups get priority.
// Within the active set, process only a small budget.
// ------------------------------------------------------------

private _processed = 0;

{
    if (_processed >= _budget) exitWith {};

    [_x] call X5_fnc_updateGroupBehavior;

    _x setVariable [
        "X5_schedulerNextRun",
        _now + _activeInterval
    ];

    _processed = _processed + 1;
} forEach _dueActive;

// ------------------------------------------------------------
// Use remaining budget for idle groups in round-robin order.
//
// This is important: if 100 groups exist but only 2 are fighting,
// the other 98 are not evaluated every tick.
// ------------------------------------------------------------

private _remaining = _budget - _processed;

if (_remaining > 0 && {count _dueIdle > 0}) then
{
    private _idleCount = count _dueIdle;
    private _start = _cursor mod _idleCount;

    for "_i" from 0 to (_remaining - 1) do
    {
        if (_i >= _idleCount) exitWith {};

        private _index = (_start + _i) mod _idleCount;
        private _group = _dueIdle select _index;

        [_group] call X5_fnc_updateGroupBehavior;

        _group setVariable [
            "X5_schedulerNextRun",
            _now + _idleInterval
        ];

        _processed = _processed + 1;
    };

    _cursor = (_start + _remaining) mod _idleCount;
};

missionNamespace setVariable ["X5_TAI_schedulerCursor", _cursor];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI Scheduler] TICK | groups=%1 | activeDue=%2 | idleDue=%3 | processed=%4 | budget=%5",
        count _groups,
        count _dueActive,
        count _dueIdle,
        _processed,
        _budget
    ];
};

true
