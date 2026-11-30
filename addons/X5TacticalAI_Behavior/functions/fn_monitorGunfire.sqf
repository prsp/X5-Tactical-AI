/*
    X5 Tactical AI - Gunfire Monitor

    Attaches FiredNear handlers to units so a squad can react to nearby
    gunfire even when no enemy object is currently known to the group.

    FiredNear is used only as an acoustic/contact cue. It does not create
    an enemy target or reveal the shooter.
*/

params ["_group"];

if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

{
    private _unit = _x;

    if (
        alive _unit &&
        {local _unit} &&
        {!(_unit getVariable ["X5_TAI_gunfireMonitorAttached", false])}
    ) then
    {
        _unit setVariable ["X5_TAI_gunfireMonitorAttached", true];

        _unit addEventHandler ["FiredNear",
        {
            params [
                "_unit",
                "_firer",
                "_distance",
                "_weapon",
                "_muzzle",
                "_mode",
                "_ammo",
                "_magazine",
                "_projectile",
                "_gunner"
            ];

            if (isNull _unit || {!alive _unit}) exitWith {};
            if (isNull _firer || {!alive _firer}) exitWith {};

            private _group = group _unit;
            if (isNull _group) exitWith {};
            if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {};

            private _friend = (side _group) getFriend (side _firer);

            // Ignore friendly fire and shots from our own group.
            if (_firer in (units _group)) exitWith {};
            if (_friend >= 0.6) exitWith {};

            _group setVariable ["X5_lastHeardGunfirePos", getPosATL _firer];
            _group setVariable ["X5_lastHeardGunfireTime", diag_tickTime];
            _group setVariable ["X5_lastHeardGunfireDistance", _distance];

            if (missionNamespace getVariable ["X5_TAI_useSuppression", true]) then
            {
                [
                    _unit,
                    _firer,
                    _distance,
                    _ammo,
                    "NEAR_MISS"
                ] call X5_fnc_suppressionReaction;
            };

            if (missionNamespace getVariable ["X5_TAI_debug", true]) then
            {
                diag_log format [
                    "[X5 TAI Sound] GUNFIRE_HEARD | group=%1 | listener=%2 | source=%3 | distance=%4m | position=%5",
                    groupId _group,
                    name _unit,
                    name _firer,
                    round _distance,
                    getPosATL _firer
                ];
            };
        }];
    };
} forEach (units _group);

true
