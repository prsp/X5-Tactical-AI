/*
    X5 Tactical AI - Combat Movement

    Phase 2:
    Squad-level combat movement with fire-and-maneuver.

    Responsibilities:
      - Find nearby cover when the squad is exposed.
      - Use short suppressive fire before the maneuver.
      - Move the Squad Leader toward the selected cover.
      - Keep the squad together through normal group formation behavior.
      - Reposition after a cooldown instead of spamming movement orders.

    Adapted from the useful VCOM cover-movement concepts:
      - suppress before moving
      - move to a position behind/around cover
      - wait until the leader reaches the maneuver position
      - keep AI targeting/weapon aiming enabled

    Deliberately does NOT:
      - use VCOM dependencies
      - force CombatMode BLUE
      - disable TARGET or WEAPONAIM
      - use forceSpeed
      - teleport units
      - replace waypoints
*/

params ["_group", "_target"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group || {isNull _target} || {!alive _target}) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

if (_group getVariable ["X5_combatMovementActive", false]) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_combatMoveCooldown", 15];
private _lastMove = _group getVariable ["X5_lastCombatMoveTime", -1];

if ((_now - _lastMove) < _cooldown) exitWith {false};

if ((speed _leader) > 1) exitWith {false};
if !(_leader unitReady) exitWith {false};

private _distance = _leader distance2D _target;
if (_distance < 35) exitWith {false};

private _cover = [_group, _target] call X5_fnc_findCover;
if (_cover isEqualTo []) exitWith {false};

private _coverPos = _cover select 0;
private _coverScore = _cover select 1;

if (_coverScore < 35) exitWith {false};

private _currentPos = getPosATL _leader;
private _currentASL = ATLToASL [
    _currentPos select 0,
    _currentPos select 1,
    1.2
];

private _targetEye = eyePos _target;

private _currentlyExposed = (
    lineIntersectsSurfaces [
        _currentASL,
        _targetEye,
        _leader,
        _target,
        true,
        1,
        "VIEW",
        "FIRE"
    ]
) isEqualTo [];

if (!_currentlyExposed) exitWith {false};

_group setVariable ["X5_lastCombatMoveTime", _now];
_group setVariable ["X5_lastCombatCover", _coverPos];
_group setVariable ["X5_lastCombatCoverScore", _coverScore];
_group setVariable ["X5_combatMovementActive", true];

[_group, "MANEUVER"] call X5_fnc_setGroupState;

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

if (_debug) then
{
    diag_log format [
        "[X5 TAI Movement] FIRE_AND_MANEUVER | group=%1 | leader=%2 | target=%3 | distance=%4m | cover=%5 | score=%6",
        groupId _group,
        name _leader,
        typeOf _target,
        round _distance,
        _coverPos,
        round _coverScore
    ];
};

[_group, _leader, _target, _coverPos] spawn
{
    params ["_group", "_leader", "_target", "_coverPos"];

    private _failed = false;

    if (
        alive _leader &&
        alive _target &&
        {local _group}
    ) then
    {
        _leader doSuppressiveFire _target;

        private _minSuppress = missionNamespace getVariable [
            "X5_TAI_combatSuppressMin",
            5
        ];
        private _maxSuppress = missionNamespace getVariable [
            "X5_TAI_combatSuppressMax",
            10
        ];

        private _suppressTime = _minSuppress + (
            random ((_maxSuppress - _minSuppress) max 0)
        );

        sleep _suppressTime;
    };

    if (
        !alive _leader ||
        {!alive _target} ||
        {!local _group}
    ) then
    {
        _failed = true;
    }
    else
    {
        _leader doMove _coverPos;

        private _timeout = time + 20;
        private _arrived = false;

        waitUntil
        {
            sleep 0.1;

            if (
                !alive _leader ||
                {!local _group} ||
                {time > _timeout}
            ) exitWith {true};

            if ((_leader distance2D _coverPos) < 3) then
            {
                _arrived = true;
                true
            }
            else
            {
                false
            };
        };

        if (!_arrived) then
        {
            _failed = true;
        };
    };

    _group setVariable ["X5_combatMovementActive", false];

    if (_failed) then
    {
        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI Movement] MANEUVER_FAILED | group=%1 | leader=%2",
                groupId _group,
                if (isNull _leader) then {"<null>"} else {name _leader}
            ];
        };
    }
    else
    {
        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI Movement] IN_COVER | group=%1 | leader=%2 | position=%3",
                groupId _group,
                name _leader,
                getPosATL _leader
            ];
        };
    };
};

true
