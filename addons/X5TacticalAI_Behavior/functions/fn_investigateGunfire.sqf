/*
    X5 Tactical AI - Investigate Gunfire

    If a group hears hostile gunfire but has no concrete enemy target,
    the Squad Leader moves toward the last heard firing position.

    This is an investigation/search action, not a teleport and not an
    artificial target reveal.
*/

params ["_group"];

if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};
if (!local _group) exitWith {false};

private _pos = _group getVariable ["X5_lastHeardGunfirePos", []];
private _time = _group getVariable ["X5_lastHeardGunfireTime", -1];

if (_pos isEqualTo [] || {_time < 0}) exitWith {false};

private _timeout = missionNamespace getVariable ["X5_TAI_gunfireInvestigateTimeout", 25];

if ((diag_tickTime - _time) > _timeout) exitWith
{
    _group setVariable ["X5_lastHeardGunfirePos", []];
    _group setVariable ["X5_lastHeardGunfireTime", -1];
    false
};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _cooldown = missionNamespace getVariable ["X5_TAI_gunfireInvestigateCooldown", 12];
private _lastInvestigation = _group getVariable ["X5_lastGunfireInvestigationTime", -1];

if ((diag_tickTime - _lastInvestigation) < _cooldown) exitWith {false};

private _distance = _leader distance2D _pos;

if (_distance < 15) exitWith
{
    _group setVariable ["X5_lastHeardGunfirePos", []];
    _group setVariable ["X5_lastHeardGunfireTime", -1];
    false
};

if (_distance > 350) exitWith {false};

// Do not constantly override an existing movement order.
if ((speed _leader) > 2 && {!(_leader unitReady)}) exitWith {false};

private _safePos = [_pos select 0, _pos select 1, 0];

_group setVariable ["X5_lastGunfireInvestigationTime", diag_tickTime];
_group setVariable ["X5_combatMovementActive", false];

[_group, "SEARCH"] call X5_fnc_setGroupState;

_group setBehaviour "AWARE";
_group setCombatMode "YELLOW";
_group setSpeedMode "FULL";

_leader doMove _safePos;

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI Sound] INVESTIGATE_GUNFIRE | group=%1 | leader=%2 | distance=%3m | position=%4",
        groupId _group,
        name _leader,
        round _distance,
        _safePos
    ];
};

true
