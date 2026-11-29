/*
    X5 Tactical AI - Restore the group's pre-X5 combat posture.

    Locality:
    This function must execute on the machine that currently owns the group.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};

if !(_group getVariable ["X5_behaviorOverrideActive", false]) exitWith {true};

private _prevCombatMode = _group getVariable ["X5_prevCombatMode", "YELLOW"];
private _prevCombatBehaviour = _group getVariable ["X5_prevCombatBehaviour", "AWARE"];
private _prevBehaviour = _group getVariable ["X5_prevBehaviour", "AWARE"];

_group setCombatMode _prevCombatMode;
_group setCombatBehaviour _prevCombatBehaviour;

{
    if (alive _x) then
    {
        _x setBehaviour _prevBehaviour;
    };
} forEach (units _group);

_group setVariable ["X5_behaviorOverrideActive", false];
_group setVariable ["X5_lastKnownEnemy", objNull];
_group setVariable ["X5_lastKnownEnemyTime", -1];

if (
    _group getVariable ["X5_registered", false] &&
    {_group getVariable ["X5_state", "UNREGISTERED"] == "COMBAT"}
) then
{
    [_group, "IDLE"] call X5_fnc_setGroupState;
};

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI Behavior] RESTORE | role=%1 | %2 | previous combatMode=%3 | previous combatBehaviour=%4",
        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
        groupId _group,
        _prevCombatMode,
        _prevCombatBehaviour
    ];
};

true
