/*
    X5 Tactical AI - Combat Movement

    Phase 2:
    Squad-level combat movement.

    Responsibilities:
      - Find nearby cover when the squad is exposed.
      - Move the Squad Leader toward the selected cover.
      - Keep the squad together through normal group formation behavior.
      - Reposition after a cooldown instead of spamming movement orders.

    This is intentionally conservative:
      - no teleporting
      - no forced unit-by-unit movement
      - no waypoint replacement
      - no movement if the leader is already moving
*/

params ["_group", "_target"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group || {isNull _target} || {!alive _target}) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_combatMoveCooldown", 15];
private _lastMove = _group getVariable ["X5_lastCombatMoveTime", -1];

if ((_now - _lastMove) < _cooldown) exitWith {false};

// Do not replace an active movement order every behavior tick.
if ((speed _leader) > 1) exitWith {false};
if !(_leader unitReady) exitWith {false};

private _distance = _leader distance2D _target;
if (_distance < 35) exitWith {false};

private _cover = [_group, _target] call X5_fnc_findCover;

if (_cover isEqualTo []) exitWith
{
    // If no cover exists, do not invent a movement order.
    false
};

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

if (!_currentlyExposed) exitWith
{
    // Already behind something. Let the squad engage from its current cover.
    false
};

_group setVariable ["X5_lastCombatMoveTime", _now];
_group setVariable ["X5_lastCombatCover", _coverPos];
_group setVariable ["X5_lastCombatCoverScore", _coverScore];
_group setVariable ["X5_combatMovementActive", true];

[_group, "MANEUVER"] call X5_fnc_setGroupState;

// Move the Squad Leader. Normal group formation behavior keeps the rest
// of the squad attached to the leader.
_leader doMove _coverPos;

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

if (_debug) then
{
    diag_log format [
        "[X5 TAI Movement] MOVE_TO_COVER | group=%1 | leader=%2 | target=%3 | distance=%4m | cover=%5 | score=%6",
        groupId _group,
        name _leader,
        typeOf _target,
        round _distance,
        _coverPos,
        round _coverScore
    ];
};

true
