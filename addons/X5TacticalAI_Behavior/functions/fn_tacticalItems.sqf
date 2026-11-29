/*
    X5 Tactical AI - Tactical Items

    Controlled use of:
    - Hand grenades
    - Smoke grenades
    - Land mines
    - Self treatment

    The system only uses equipment already carried by the AI.
    It does not create ammunition, explosives, or medical items.

    All actions execute on the machine where the group/unit is local.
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
private _enableSelfHeal = missionNamespace getVariable ["X5_TAI_useSelfHeal", true];

private _now = diag_tickTime;

private _grenadeCooldown = missionNamespace getVariable ["X5_TAI_grenadeCooldown", 10];
private _smokeCooldown = missionNamespace getVariable ["X5_TAI_smokeCooldown", 20];
private _mineCooldown = missionNamespace getVariable ["X5_TAI_mineCooldown", 45];
private _healCooldown = missionNamespace getVariable ["X5_TAI_healCooldown", 20];

private _lastGrenade = _group getVariable ["X5_lastGrenadeTime", -1];
private _lastSmoke = _group getVariable ["X5_lastSmokeTime", -1];
private _lastMine = _group getVariable ["X5_lastMineTime", -1];
private _lastHeal = _group getVariable ["X5_lastHealTime", -1];
private _healedThisTick = false;

private _units = units _group select {alive _x && {local _x}};

if (_units isEqualTo []) exitWith {false};

// ------------------------------------------------------------
// SELF HEAL
// ------------------------------------------------------------

if (
    _enableSelfHeal &&
    {_now - _lastHeal >= _healCooldown}
) then
{
    {
        private _unit = _x;
        private _damage = damage _unit;
        private _suppression = getSuppression _unit;

        /*
            Do not stop and heal while actively sprinting or under very
            heavy suppression. Once the AI reaches relative safety,
            it can treat itself.
        */
        if (
            _damage >= 0.25 &&
            {_suppression < 0.60} &&
            {speed _unit < 1.5} &&
            {!_healedThisTick} &&
            {!isNull _unit}
        ) then
        {
            private _hasFAK = "FirstAidKit" in items _unit;
            private _hasMedKit = "Medikit" in items _unit;

            if (_hasFAK || _hasMedKit) then
            {
                /*
                    HealSoldierSelf is the native self-treatment action.
                    The FAK is the normal self-treatment item. Medikit is
                    also accepted here so medic-equipped AI can attempt
                    native self treatment rather than scripted setDamage.
                */
                _unit action ["HealSoldierSelf", _unit];

                _group setVariable ["X5_lastHealTime", _now];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Tactical] HEAL_SELF | group=%1 | unit=%2 | damage=%3 | FAK=%4 | MedKit=%5",
                        groupId _group,
                        name _unit,
                        round (_damage * 100),
                        _hasFAK,
                        _hasMedKit
                    ];
                };

                _healedThisTick = true;
            };
        };
    } forEach _units;
};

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
            private _grenadier = objNull;
            private _grenadeMuzzle = "";

            {
                private _unit = _x;

                private _throwables = throwables _unit;

                {
                    private _magazine = _x select 0;
                    private _muzzle = _x select 1;

                    if (
                        _muzzle != "" &&
                        {_magazine in ["HandGrenade", "MiniGrenade", "RGO"] || {toLower _magazine find "grenade" >= 0 && {toLower _magazine find "smoke" < 0 && {toLower _magazine find "chemlight" < 0}}}}
                    ) exitWith
                    {
                        _grenadier = _unit;
                        _grenadeMuzzle = _muzzle;
                    };
                } forEach _throwables;

                if (!isNull _grenadier) exitWith {};
            } forEach _units;

            if (!isNull _grenadier) then
            {
                /*
                    selectThrowable loads/selects the actual throwable.
                    BIS_fnc_fire is the supported way to fire a specific
                    muzzle, including Throw/HandGrenadeMuzzle.
                */
                _grenadier selectWeapon "Throw";
                _grenadier selectThrowable _grenadeMuzzle;
                _grenadier doWatch _target;

                [_grenadier, _grenadeMuzzle] call BIS_fnc_fire;

                _group setVariable ["X5_lastGrenadeTime", _now];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Tactical] GRENADE | group=%1 | unit=%2 | target=%3 | distance=%4m | muzzle=%5",
                        groupId _group,
                        name _grenadier,
                        typeOf _target,
                        round _distance,
                        _grenadeMuzzle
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

    {
        private _unit = _x;
        private _suppression = getSuppression _unit;
        private _wounded = damage _unit >= 0.25;

        if (
            (_suppression >= 0.4 || _wounded) &&
            {isNull _smokeUnit}
        ) then
        {
            private _throwables = throwables _unit;

            {
                private _magazine = _x select 0;
                private _muzzle = _x select 1;
                private _magazineLower = toLower _magazine;

                if (
                    _muzzle != "" &&
                    {_magazineLower find "smoke" >= 0} &&
                    {_magazineLower find "chemlight" < 0}
                ) exitWith
                {
                    _smokeUnit = _unit;
                    _smokeMuzzle = _muzzle;
                };
            } forEach _throwables;
        };
    } forEach _units;

    if (!isNull _smokeUnit) then
    {
        _smokeUnit selectWeapon "Throw";
        _smokeUnit selectThrowable _smokeMuzzle;
        _smokeUnit doWatch _target;

        [_smokeUnit, _smokeMuzzle] call BIS_fnc_fire;

        _group setVariable ["X5_lastSmokeTime", _now];

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Tactical] SMOKE | group=%1 | unit=%2 | target=%3 | damage=%4 | suppression=%5 | muzzle=%6",
                groupId _group,
                name _smokeUnit,
                typeOf _target,
                round ((damage _smokeUnit) * 100),
                round ((getSuppression _smokeUnit) * 100),
                _smokeMuzzle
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

    /*
        Defensive mine placement:
        target is far enough away, and the group is in a combat posture.
        MANEUVER is also accepted because Combat Movement may have just
        moved the group into cover.
    */
    if (
        _distance >= 80 &&
        {_distance <= 180} &&
        {(_group getVariable ["X5_state", "UNREGISTERED"]) in ["COMBAT", "MANEUVER"]}
    ) then
    {
        private _minePos = getPosATL _leader;

        private _nearbyMine = allMines findIf {
            !isNull _x &&
            {_x distance2D _minePos < 8}
        };

        if (_nearbyMine < 0) then
        {
            private _mineUnit = objNull;
            private _mineMuzzle = "";

            private _mineMuzzles = [
                "MineMuzzle",
                "ClassicMineRangeMuzzle",
                "BoundingMineRangeMuzzle",
                "DirectionalMineRangeMuzzle",
                "ClassicMineWireMuzzle"
            ];

            {
                private _unit = _x;

                if (speed _unit < 1) then
                {
                    {
                        private _candidateMuzzle = _x;
                        private _compatible = compatibleMagazines ["Put", _candidateMuzzle];
                        private _carried = magazines _unit;
                        private _found = _compatible findIf {_x in _carried};

                        if (_found >= 0) exitWith
                        {
                            _mineUnit = _unit;
                            _mineMuzzle = _candidateMuzzle;
                        };
                    } forEach _mineMuzzles;
                };

                if (!isNull _mineUnit) exitWith {};
            } forEach _units;

            if (!isNull _mineUnit) then
            {
                _mineUnit selectWeapon "Put";
                _mineUnit doWatch _target;

                [_mineUnit, _mineMuzzle] call BIS_fnc_fire;

                _group setVariable ["X5_lastMineTime", _now];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Tactical] MINE | group=%1 | unit=%2 | target=%3 | distance=%4m | muzzle=%5 | position=%6",
                        groupId _group,
                        name _mineUnit,
                        typeOf _target,
                        round _distance,
                        _mineMuzzle,
                        _minePos
                    ];
                };
            };
        };
    };
};

true
