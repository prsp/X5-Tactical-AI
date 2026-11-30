/*
    X5 Tactical AI - Group Behavior Update

    Phase 3:
    Detect known enemy targets, react to nearby hostile gunfire, and apply a combat posture.

    Important:
    - No waypoint manipulation.
    - Movement orders are limited to combat cover and gunfire investigation.
    - No target creation/reveal.
    - No forced attack order.
    - Existing mission/Zeus/EOS/DAC movement plans remain intact.

    The behavior layer only changes combat posture when X5 has a known
    enemy target, then restores the original posture after the threat
    expires.

    Locality:
    This function must execute on the machine that currently owns the group.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};
if (!local _group) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _range = missionNamespace getVariable ["X5_TAI_behaviorDetectionRange", 500];
private _lostTimeout = missionNamespace getVariable ["X5_TAI_behaviorLostTimeout", 15];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _combatMode = missionNamespace getVariable ["X5_TAI_behaviorCombatMode", "YELLOW"];

[_group] call X5_fnc_monitorGunfire;
[_group] call X5_fnc_staticWeaponAssembly;
if (missionNamespace getVariable ["X5_TAI_useStaticWeaponCrew", true]) then
{
    [_group] call X5_fnc_staticWeaponCrew;
};
if (missionNamespace getVariable ["X5_TAI_useHitReactions", true]) then
{
    [_group] call X5_fnc_monitorHitReactions;
};
[_group] call X5_fnc_uavSupport;
if (missionNamespace getVariable ["X5_TAI_useEngineerSupport", true]) then
{
    [_group] call X5_fnc_engineerSupport;
};

private _knownEnemies = _leader targets [true, _range];

private _bestTarget = objNull;
private _bestScore = -1;

{
    private _target = _x;

    if (
        !isNull _target &&
        {alive _target} &&
        {!(_target in (units _group))} &&
        {(side _group) getFriend (side _target) < 0.6}
    ) then
    {
        private _knowledge = _group knowsAbout _target;
        private _distance = _leader distance2D _target;

        // Prioritize knowledge first, then distance.
        private _score = (_knowledge * 1000) - _distance;

        if (_score > _bestScore) then
        {
            _bestScore = _score;
            _bestTarget = _target;
        };
    };
} forEach _knownEnemies;

if (!isNull _bestTarget) then
{
    _group setVariable ["X5_lastKnownEnemy", _bestTarget];

    if (missionNamespace getVariable ["X5_TAI_useSquadComms", true]) then
    {
        [_group, _bestTarget] call X5_fnc_shareTargetInfo;
    };
    _group setVariable ["X5_lastKnownEnemyTime", diag_tickTime];

    [_group, _bestTarget] call X5_fnc_vehicleSupport;
    [_group, _bestTarget] call X5_fnc_mortarSupport;
    [_group, _bestTarget] call X5_fnc_combatMovement;
    if (missionNamespace getVariable ["X5_TAI_useAdvancedCover", true]) then
    {
        [_group, _bestTarget] call X5_fnc_advancedCover;
    };
    if (missionNamespace getVariable ["X5_TAI_useTacticalPeek", true]) then
    {
        [_group, _bestTarget] call X5_fnc_tacticalPeek;
    };
    [_group, _bestTarget] call X5_fnc_tacticalItems;

    if !(_group getVariable ["X5_behaviorOverrideActive", false]) then
    {
        _group setVariable ["X5_prevCombatMode", combatMode _group];
        _group setVariable ["X5_prevCombatBehaviour", combatBehaviour _group];

        private _firstUnit = (units _group) select 0;
        if (!isNull _firstUnit) then
        {
            _group setVariable ["X5_prevBehaviour", behaviour _firstUnit];
        }
        else
        {
            _group setVariable ["X5_prevBehaviour", "AWARE"];
        };

        _group setVariable ["X5_behaviorOverrideActive", true];

        [_group, "COMBAT"] call X5_fnc_setGroupState;

        _group setCombatBehaviour "COMBAT";
        _group setCombatMode _combatMode;

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Behavior] COMBAT | role=%1 | %2 | target=%3 | knowledge=%4 | distance=%5m",
                if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
                groupId _group,
                typeOf _bestTarget,
                _group knowsAbout _bestTarget,
                round (_leader distance2D _bestTarget)
            ];
        };
    };

    true
}
else
{
    // No concrete enemy target: investigate hostile gunfire that was heard nearby.
    if ([_group] call X5_fnc_investigateGunfire) exitWith {true};

    // If the group has no current vehicle, allow it to use a nearby empty vehicle.
    [_group, objNull] call X5_fnc_vehicleSupport;

    private _lastEnemy = _group getVariable ["X5_lastKnownEnemy", objNull];
    private _lastEnemyTime = _group getVariable ["X5_lastKnownEnemyTime", -1];

    if (
        _group getVariable ["X5_behaviorOverrideActive", false] &&
        {_lastEnemyTime >= 0} &&
        {(diag_tickTime - _lastEnemyTime) >= _lostTimeout}
    ) then
    {
        [_group] call X5_fnc_restoreGroupBehavior;
    };

    true
};
