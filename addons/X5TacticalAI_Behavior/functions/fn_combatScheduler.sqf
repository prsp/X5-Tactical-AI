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

private _activeCursor = missionNamespace getVariable [
    "X5_TAI_schedulerActiveCursor",
    0
];

private _idleCursor = missionNamespace getVariable [
    "X5_TAI_schedulerIdleCursor",
    0
];

private _lastDebug = missionNamespace getVariable [
    "X5_TAI_schedulerLastDebugTime",
    -1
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

if (count _dueActive > 0) then
{
    private _activeCount = count _dueActive;
    private _start = _activeCursor mod _activeCount;

    for "_i" from 0 to (_budget - 1) do
    {
        if (_i >= _activeCount) exitWith {};

        private _index = (_start + _i) mod _activeCount;
        private _group = _dueActive select _index;

        [_group] call X5_fnc_updateGroupBehavior;

        _group setVariable [
            "X5_schedulerNextRun",
            _now + _activeInterval
        ];

        _processed = _processed + 1;
    };

    _activeCursor = (_start + _processed) mod _activeCount;
};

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
    private _start = _idleCursor mod _idleCount;
    private _idleProcessed = 0;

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
        _idleProcessed = _idleProcessed + 1;
    };

    _idleCursor = (_start + _idleProcessed) mod _idleCount;
};

missionNamespace setVariable ["X5_TAI_schedulerActiveCursor", _activeCursor];
missionNamespace setVariable ["X5_TAI_schedulerIdleCursor", _idleCursor];

if (
    missionNamespace getVariable ["X5_TAI_debug", true] &&
    {_lastDebug < 0 || {(_now - _lastDebug) >= 2}}
) then
{
    diag_log format [
        "[X5 TAI Scheduler] STATUS | groups=%1 | activeDue=%2 | idleDue=%3 | processed=%4 | budget=%5",
        count _groups,
        count _dueActive,
        count _dueIdle,
        _processed,
        _budget
    ];

    missionNamespace setVariable [
        "X5_TAI_schedulerLastDebugTime",
        _now
    ];
};

true
