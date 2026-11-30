/*
    X5 Tactical AI - Mortar Support

    Purpose:
    - Detect local mortar/artillery crew in the group.
    - Use the mortar against a known hostile target.
    - If no direct target is available, use the last hostile gunfire position.
    - Only use artillery ammunition already loaded/carried by the mortar.
    - Prevent repeated fire missions with a cooldown.

    Locality:
    This function must execute on the machine that owns the mortar.
*/

params ["_group", ["_target", objNull]];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _now = diag_tickTime;

private _cooldown = missionNamespace getVariable ["X5_TAI_mortarCooldown", 30];
private _lastFire = _group getVariable ["X5_lastMortarFireTime", -1];

if ((_now - _lastFire) < _cooldown) exitWith {false};

// ------------------------------------------------------------
// STATIC WEAPON BACKPACK ASSEMBLY
//
// Assembly is handled by fn_staticWeaponAssembly so it can support
// all vanilla deployable static weapons (mortar, HMG, GMG, etc.)
// through their CfgVehicles > assembleInfo configuration.
// ------------------------------------------------------------

[_group] call X5_fnc_staticWeaponAssembly;

// Find a mortar/artillery piece actually operated by this group.
// Static Mk6 mortars and other artillery vehicles are detected from their
// available artillery magazines rather than relying only on a vehicle classname.
private _mortar = objNull;
private _artilleryAmmo = [];

{
    private _unit = _x;

    if (alive _unit && {local _unit}) then
    {
        private _vehicle = vehicle _unit;

        if (!isNull _vehicle && {_vehicle != _unit}) then
        {
            private _ammo = getArtilleryAmmo [_vehicle];

            if !(_ammo isEqualTo []) then
            {
                _mortar = _vehicle;
                _artilleryAmmo = _ammo;
            };
        };
    };

    if (!isNull _mortar) exitWith {};
} forEach (units _group);

// Also support a static artillery piece that is directly attached/assigned
// to the group but is currently empty of crew only if a group member is the gunner.
// Normally vehicle _unit above is sufficient for deployed mortars.
if (isNull _mortar) exitWith {false};

// Prefer standard HE shell magazines. Do not accidentally select smoke,
// flare, guided, laser-guided or mine ammunition.
private _preferredAmmo = _artilleryAmmo select {
    private _name = toLower _x;

    (_name find "_mo_shells" >= 0) &&
    {_name find "_smoke" < 0} &&
    {_name find "_flare" < 0} &&
    {_name find "_guided" < 0} &&
    {_name find "_lg" < 0} &&
    {_name find "_mine" < 0} &&
    {_name find "_cluster" < 0}
};

if (_preferredAmmo isEqualTo []) then
{
    _preferredAmmo = _artilleryAmmo select {
        private _name = toLower _x;
        (_name find "mo_shell" >= 0) &&
        {_name find "smoke" < 0} &&
        {_name find "flare" < 0} &&
        {_name find "guided" < 0} &&
        {_name find "mine" < 0}
    };
};

if (_preferredAmmo isEqualTo []) exitWith
{
    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Mortar] NO_HE_AMMO | group=%1 | mortar=%2 | ammo=%3",
            groupId _group,
            typeOf _mortar,
            _artilleryAmmo
        ];
    };
    false
};

private _magazine = _preferredAmmo select 0;

// Determine target position.
// Direct enemy target has priority. Otherwise use the last hostile gunfire position.
private _targetPos = [];
private _targetLabel = "";

if (!isNull _target && {alive _target}) then
{
    _targetPos = getPosASL _target;
    _targetLabel = format ["TARGET:%1", typeOf _target];
}
else
{
    private _heardPos = _group getVariable ["X5_lastHeardGunfirePos", []];
    private _heardTime = _group getVariable ["X5_lastHeardGunfireTime", -1];
    private _timeout = missionNamespace getVariable ["X5_TAI_gunfireInvestigateTimeout", 25];

    if (
        !(_heardPos isEqualTo []) &&
        {_heardTime >= 0} &&
        {(_now - _heardTime) <= _timeout}
    ) then
    {
        _targetPos = ASLToAGL _heardPos;
        _targetLabel = "GUNFIRE";
    };
};

if (_targetPos isEqualTo []) exitWith {false};

// Check whether the mortar can actually reach the target with this ammunition.
if !(_targetPos inRangeOfArtillery [[_mortar], _magazine]) exitWith
{
    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Mortar] OUT_OF_RANGE | group=%1 | mortar=%2 | target=%3 | magazine=%4 | position=%5",
            groupId _group,
            typeOf _mortar,
            _targetLabel,
            _magazine,
            _targetPos
        ];
    };
    false
};

// Do not fire if the mortar is not ready.
if (!unitReady _mortar) exitWith {false};

private _rounds = missionNamespace getVariable ["X5_TAI_mortarRounds", 3];
_rounds = (_rounds max 1) min 4;

// Fire a short HE mission. doArtilleryFire is local and is intended for AI
// artillery units, so this runs on the machine owning the mortar.
_mortar doArtilleryFire [_targetPos, _magazine, _rounds];

_group setVariable ["X5_lastMortarFireTime", _now];
_group setVariable ["X5_lastMortarTargetPos", _targetPos];
_group setVariable ["X5_lastMortarTargetLabel", _targetLabel];

if (_debug) then
{
    diag_log format [
        "[X5 TAI Mortar] FIRE | group=%1 | mortar=%2 | target=%3 | position=%4 | magazine=%5 | rounds=%6",
        groupId _group,
        typeOf _mortar,
        _targetLabel,
        _targetPos,
        _magazine,
        _rounds
    ];
};

true
