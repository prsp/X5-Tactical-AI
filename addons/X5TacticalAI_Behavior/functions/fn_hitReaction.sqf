/*
    X5 Tactical AI - Advanced Hit Reaction

    [_unit, _shooter, _projectile, _selection, _ammo] call X5_fnc_hitReaction

    Triggered by the unit HitPart event handler.

    Design goals:
    - react proportionally to damage
    - increase suppression immediately
    - leave static weapons when badly wounded
    - seek nearby cover when hit and exposed
    - allow existing self-heal logic to handle treatment once safe
    - never teleport the unit
    - never spawn equipment
*/

params [
    "_unit",
    ["_shooter", objNull],
    ["_projectile", objNull],
    ["_selection", ""],
    ["_ammo", ""]
];

if (isNull _unit || {!alive _unit} || {!local _unit}) exitWith {false};
if (isPlayer _unit) exitWith {false};

private _group = group _unit;
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _now = diag_tickTime;
private _lastReaction = _unit getVariable ["X5_lastHitReactionTime", -1];
private _cooldown = missionNamespace getVariable ["X5_TAI_hitReactionCooldown", 1.5];

if ((_now - _lastReaction) < _cooldown) exitWith {false};

_unit setVariable ["X5_lastHitReactionTime", _now];

private _beforeDamage = _unit getVariable ["X5_lastHitDamage", damage _unit];
private _currentDamage = damage _unit;
private _damageDelta = (_currentDamage - _beforeDamage) max 0;
_unit setVariable ["X5_lastHitDamage", _currentDamage];

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _severity = if (_damageDelta >= 0.35) then {
    "SEVERE"
} else {
    if (_damageDelta >= 0.15) then {"HEAVY"} else {"LIGHT"}
};

private _shooterValid =
    !isNull _shooter &&
    {alive _shooter} &&
    {(side _group) getFriend (side _shooter) < 0.6};

if (_shooterValid) then
{
    _group setVariable ["X5_lastKnownEnemy", _shooter];
    _group setVariable ["X5_lastKnownEnemyTime", _now];
};

// ------------------------------------------------------------
// IMMEDIATE SUPPRESSION RESPONSE
// ------------------------------------------------------------

private _suppression = if (_severity == "SEVERE") then {
    1
} else {
    if (_severity == "HEAVY") then {0.85} else {0.65}
};

_unit setSuppression _suppression;

if (missionNamespace getVariable ["X5_TAI_useSuppression", true]) then
{
    [
        _unit,
        _shooter,
        0,
        _ammo,
        "HIT"
    ] call X5_fnc_suppressionReaction;
};

// ------------------------------------------------------------
// STATIC WEAPON / VEHICLE CREW RESPONSE
// A badly hit crewman should not remain locked into a weapon.
// ------------------------------------------------------------

if (
    _severity in ["HEAVY", "SEVERE"] &&
    {vehicle _unit != _unit}
) then
{
    private _currentVehicle = vehicle _unit;

    if (_currentVehicle isKindOf "StaticWeapon") then
    {
        unassignVehicle _unit;
        _unit action ["GetOut", _currentVehicle];

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Hit] EXIT_STATIC | unit=%1 | damageDelta=%2 | damage=%3 | weapon=%4",
                name _unit,
                round (_damageDelta * 100),
                round (_currentDamage * 100),
                typeOf _currentVehicle
            ];
        };
    };
};

// ------------------------------------------------------------
// FALL / DROP RESPONSE
//
// We deliberately use DOWN rather than forcing an animation state.
// This is robust across vanilla and modded units and does not require
// ACE or a custom animation.
// ------------------------------------------------------------

if (_severity == "SEVERE" && {_currentDamage < 0.85}) then
{
    private _previousPos = unitPos _unit;
    _unit setUnitPos "DOWN";

    [_unit, _previousPos] spawn
    {
        params ["_unit", "_previousPos"];

        sleep 1.5;

        if (alive _unit) then
        {
            _unit setUnitPos _previousPos;
        };
    };
};

// ------------------------------------------------------------
// MOVE TO COVER
//
// Only attempt this when:
// - the unit is badly hit
// - there is a valid hostile shooter/known enemy
// - the unit is on foot
// - it is not already performing an X5 maneuver
// ------------------------------------------------------------

if (
    _severity in ["HEAVY", "SEVERE"] &&
    {vehicle _unit == _unit} &&
    {!(_group getVariable ["X5_combatMovementActive", false])}
) then
{
    private _enemy = if (_shooterValid) then {
        _shooter
    } else {
        _group getVariable ["X5_lastKnownEnemy", objNull]
    };

    if (!isNull _enemy && {alive _enemy}) then
    {
        private _cover = [_unit, _enemy] call X5_fnc_findCover;

        if !(_cover isEqualTo []) then
        {
            private _coverPos = _cover select 0;
            private _coverScore = _cover select 1;

            if (_coverScore >= 30) then
            {
                _unit setVariable ["X5_hitReactionCoverActive", true];

                [_unit, _coverPos, _coverScore, _enemy] spawn
                {
                    params ["_unit", "_coverPos", "_coverScore", "_enemy"];

                    if (!alive _unit) exitWith {};

                    _unit setUnitPos "MIDDLE";
                    _unit doMove _coverPos;

                    private _timeout = diag_tickTime + 12;

                    waitUntil
                    {
                        sleep 0.25;

                        !alive _unit ||
                        {_unit distance2D _coverPos <= 2.5} ||
                        {diag_tickTime >= _timeout}
                    };

                    if (alive _unit) then
                    {
                        _unit setUnitPos "MIDDLE";

                        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
                        {
                            diag_log format [
                                "[X5 TAI Hit] TO_COVER | unit=%1 | enemy=%2 | cover=%3 | score=%4",
                                name _unit,
                                typeOf _enemy,
                                _coverPos,
                                round _coverScore
                            ];
                        };
                    };

                    _unit setVariable ["X5_hitReactionCoverActive", false];
                };
            };
        };
    };
};

// ------------------------------------------------------------
// LOG
// ------------------------------------------------------------

if (_debug) then
{
    diag_log format [
        "[X5 TAI Hit] HIT | unit=%1 | severity=%2 | delta=%3 | damage=%4 | shooter=%5 | ammo=%6 | selection=%7",
        name _unit,
        _severity,
        round (_damageDelta * 100),
        round (_currentDamage * 100),
        if (_shooterValid) then {typeOf _shooter} else {"UNKNOWN"},
        _ammo,
        _selection
    ];
};

true
