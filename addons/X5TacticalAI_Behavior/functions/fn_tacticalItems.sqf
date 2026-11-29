/*
    X5 Tactical AI - Tactical Items

    Adds controlled use of:
    - Hand grenades
    - Smoke grenades
    - Land mines

    The system only uses items already carried by the AI.
    It never creates ammunition or explosives.

    Locality:
    - Must run where the AI unit is local.
*/

params ["_group", ["_target", objNull]];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _enableGrenades = missionNamespace getVariable ["X5_TAI_useGrenades", true];
private _enableSmoke = missionNamespace getVariable ["X5_TAI_useSmoke", true];
private _enableMines = missionNamespace getVariable ["X5_TAI_useMines", true];

private _now = diag_tickTime;

private _grenadeCooldown = missionNamespace getVariable ["X5_TAI_grenadeCooldown", 10];
private _smokeCooldown = missionNamespace getVariable ["X5_TAI_smokeCooldown", 20];
private _mineCooldown = missionNamespace getVariable ["X5_TAI_mineCooldown", 45];

private _lastGrenade = _group getVariable ["X5_lastGrenadeTime", -1];
private _lastSmoke = _group getVariable ["X5_lastSmokeTime", -1];
private _lastMine = _group getVariable ["X5_lastMineTime", -1];

private _units = units _group select {alive _x && {local _x}};

if (_units isEqualTo []) exitWith {false};

// ------------------------------------------------------------
// HAND GRENADE
// ------------------------------------------------------------

if (
    _enableGrenades &&
    {!isNull _target} &&
    {alive _target} &&
    {_now - _lastGrenade >= _grenadeCooldown}
) then
{
    private _distance = (leader _group) distance2D _target;

    if (_distance >= 15 && {_distance <= 60}) then
    {
        private _friendlyNearTarget = ({
            alive _x &&
            {side _x == side _group} &&
            {_x distance2D _target < 10}
        } count allUnits) > 0;

        if (!_friendlyNearTarget) then
        {
            private _grenadeMuzzles = [
                "HandGrenadeMuzzle",
                "MiniGrenadeMuzzle"
            ];

            private _grenadier = objNull;
            private _muzzle = "";
            private _magazine = "";

            {
                private _unit = _x;

                {
                    private _candidateMuzzle = _x;
                    private _compatible = compatibleMagazines ["Throw", _candidateMuzzle];
                    private _carried = magazines _unit;
                    private _found = _compatible findIf {_x in _carried};

                    if (_found >= 0) exitWith
                    {
                        _grenadier = _unit;
                        _muzzle = _candidateMuzzle;
                        _magazine = _compatible select _found;
                    };
                } forEach _grenadeMuzzles;

                if (!isNull _grenadier) exitWith {};
            } forEach _units;

            if (!isNull _grenadier) then
            {
                _grenadier doWatch _target;
                _grenadier selectWeapon "Throw";
                _grenadier fire [_muzzle, _muzzle, _magazine];

                _group setVariable ["X5_lastGrenadeTime", _now];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Tactical] GRENADE | group=%1 | unit=%2 | target=%3 | distance=%4m | magazine=%5",
                        groupId _group,
                        name _grenadier,
                        typeOf _target,
                        round _distance,
                        _magazine
                    ];
                };
            };
        };
    };
};

// ------------------------------------------------------------
// SMOKE
// ------------------------------------------------------------

if (
    _enableSmoke &&
    {!isNull _target} &&
    {alive _target} &&
    {_now - _lastSmoke >= _smokeCooldown}
) then
{
    private _smokeUnit = objNull;
    private _smokeMuzzle = "";
    private _smokeMagazine = "";

    {
        private _unit = _x;
        private _suppression = getSuppression _unit;
        private _wounded = damage _unit >= 0.35;

        if (
            (_suppression >= 0.4 || _wounded) &&
            {isNull _smokeUnit}
        ) then
        {
            private _smokeMuzzles = [
                "SmokeShellMuzzle",
                "SmokeShellRedMuzzle",
                "SmokeShellGreenMuzzle",
                "SmokeShellBlueMuzzle",
                "SmokeShellYellowMuzzle",
                "SmokeShellOrangeMuzzle",
                "SmokeShellPurpleMuzzle"
            ];

            {
                private _candidateMuzzle = _x;
                private _compatible = compatibleMagazines ["Throw", _candidateMuzzle];
                private _carried = magazines _unit;
                private _found = _compatible findIf {_x in _carried};

                if (_found >= 0) exitWith
                {
                    _smokeUnit = _unit;
                    _smokeMuzzle = _candidateMuzzle;
                    _smokeMagazine = _compatible select _found;
                };
            } forEach _smokeMuzzles;
        };
    } forEach _units;

    if (!isNull _smokeUnit) then
    {
        // Screen the direction of the known threat.
        _smokeUnit doWatch _target;
        _smokeUnit selectWeapon "Throw";
        _smokeUnit fire [_smokeMuzzle, _smokeMuzzle, _smokeMagazine];

        _group setVariable ["X5_lastSmokeTime", _now];

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Tactical] SMOKE | group=%1 | unit=%2 | target=%3 | damage=%4 | suppression=%5 | magazine=%6",
                groupId _group,
                name _smokeUnit,
                typeOf _target,
                damage _smokeUnit,
                getSuppression _smokeUnit,
                _smokeMagazine
            ];
        };
    };
};

// ------------------------------------------------------------
// LAND MINE
// ------------------------------------------------------------

if (
    _enableMines &&
    {!isNull _target} &&
    {alive _target} &&
    {_now - _lastMine >= _mineCooldown}
) then
{
    private _leader = leader _group;
    private _distance = _leader distance2D _target;

    // Defensive mine placement only:
    // target must be far enough away and the group must be in a combat posture.
    if (
        _distance >= 80 &&
        {_distance <= 180} &&
        {(_group getVariable ["X5_state", "UNREGISTERED"]) == "COMBAT"}
    ) then
    {
        private _minePos = _leader getPos [
            15,
            _leader getDir _target
        ];

        private _nearbyMine = allMines findIf {
            !isNull _x &&
            {_x distance2D _minePos < 8}
        };

        if (_nearbyMine < 0) then
        {
            private _mineUnit = objNull;
            private _mineMuzzle = "";
            private _mineMagazine = "";

            private _mineMuzzles = [
                "MineMuzzle",
                "ClassicMineRangeMuzzle",
                "BoundingMineRangeMuzzle",
                "DirectionalMineRangeMuzzle",
                "ClassicMineWireMuzzle"
            ];

            {
                private _unit = _x;

                {
                    private _candidateMuzzle = _x;
                    if (speed _unit < 1) then
                    {
                    private _compatible = compatibleMagazines ["Put", _candidateMuzzle];
                    private _carried = magazines _unit;
                    private _found = _compatible findIf {_x in _carried};

                    if (_found >= 0) exitWith
                    {
                        _mineUnit = _unit;
                        _mineMuzzle = _candidateMuzzle;
                        _mineMagazine = _compatible select _found;
                    };
                    };
                } forEach _mineMuzzles;

                if (!isNull _mineUnit) exitWith {};
            } forEach _units;

            if (!isNull _mineUnit) then
            {
                _mineUnit selectWeapon "Put";
                _mineUnit doWatch _target;
                _mineUnit fire [_mineMuzzle, _mineMuzzle, _mineMagazine];

                _group setVariable ["X5_lastMineTime", _now];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Tactical] MINE | group=%1 | unit=%2 | target=%3 | distance=%4m | magazine=%5 | position=%6",
                        groupId _group,
                        name _mineUnit,
                        typeOf _target,
                        round _distance,
                        _mineMagazine,
                        _minePos
                    ];
                };
            };
        };
    };
};

true
