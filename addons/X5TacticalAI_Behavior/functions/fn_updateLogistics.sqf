/*
    X5 Tactical AI - Advanced Logistics / Rearming

    Recovers compatible ammunition from:
    - dead infantry
    - nearby ammo boxes / supply containers
    - nearby vehicles with magazine cargo
    - backpacks carried by nearby friendly AI

    Design:
    - Never creates ammunition.
    - Transfers only an actual magazine that exists in the source.
    - Preserves the magazine's current ammo count where possible.
    - Uses direct inventory transfer; it does NOT teleport the AI or use
      "TakeMagazine" at distance.
    - A future movement layer can make the AI physically travel to a source.

    Medical recovery remains supported from dead infantry.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};
if (!local _group) exitWith {false};

private _range = missionNamespace getVariable ["X5_TAI_logisticsSearchRange", 40];
private _ammoThreshold = missionNamespace getVariable ["X5_TAI_logisticsAmmoThreshold", 1];
private _rearmCooldown = missionNamespace getVariable ["X5_TAI_logisticsRearmCooldown", 10];
private _medicalItems = missionNamespace getVariable [
    "X5_TAI_logisticsMedicalItems",
    ["FirstAidKit", "Medikit"]
];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _now = diag_tickTime;
private _lastGroupRearm = _group getVariable ["X5_lastLogisticsRearmTime", -1];

if ((_now - _lastGroupRearm) < 1) exitWith {false};

// ---------------------------------------------------------------------
// SOURCE COLLECTION
// ---------------------------------------------------------------------

// Dead infantry bodies.
private _corpses = allDeadMen select
{
    !isNull _x &&
    {_x distance2D _leader <= _range} &&
    {isNull objectParent _x}
};

// Nearby physical containers and vehicles carrying magazine cargo.
private _containers = nearestObjects [
    _leader,
    ["ReammoBox_F", "LandVehicle", "Air", "Ship"],
    _range
];

_containers = _containers select
{
    !isNull _x &&
    {alive _x || {_x isKindOf "ReammoBox_F"}} &&
    {count (magazinesAmmoCargo _x) > 0}
};

// Friendly AI backpacks in the same X5-managed group.
// We deliberately use the backpack container itself so we never pull
// a magazine that is currently loaded into the teammate's weapon.
private _friendlyBackpacks = [];

{
    private _buddy = _x;

    if (
        alive _buddy &&
        {_buddy != _leader} &&
        {isNull objectParent _buddy} &&
        {(_buddy distance2D _leader) <= _range}
    ) then
    {
        private _backpackContainer = backpackContainer _buddy;

        if (!isNull _backpackContainer) then
        {
            if (count (magazinesAmmoCargo _backpackContainer) > 0) then
            {
                _friendlyBackpacks pushBack _backpackContainer;
            };
        };
    };
} forEach (units _group);

private _changed = false;

// ---------------------------------------------------------------------
// AMMUNITION RECOVERY
// ---------------------------------------------------------------------

private _aliveUnits = units _group select {alive _x};

{
    private _ai = _x;

    private _lastUnitRearm = _ai getVariable ["X5_lastRearmTime", -1];

    if ((_now - _lastUnitRearm) >= _rearmCooldown) then
    {
        private _weapons = [
            primaryWeapon _ai,
            secondaryWeapon _ai,
            handgunWeapon _ai
        ];

        {
            private _weapon = _x;

            if (_weapon != "") then
            {
                private _compatible = compatibleMagazines _weapon;

                // Count reserve magazines only. The currently loaded
                // magazine is intentionally not counted as reserve ammo.
                private _reserveCount = {
                    private _entry = _x;
                    private _mag = _entry select 0;
                    private _location = _entry select 4;

                    (_mag in _compatible) &&
                    {_location != _weapon}
                } count (magazinesAmmoFull [_ai, true]);

                if (_reserveCount <= _ammoThreshold) then
                {
                    private _source = objNull;
                    private _magazine = "";
                    private _magazineAmmo = -1;
                    private _sourceKind = "";

                    // -------------------------------------------------
                    // Priority 1: friendly teammate backpack
                    // -------------------------------------------------
                    {
                        private _backpack = _x;

                        {
                            private _entry = _x;
                            private _mag = _entry select 0;
                            private _ammo = _entry select 1;

                            if (
                                _mag in _compatible &&
                                {_ammo > 0}
                            ) exitWith
                            {
                                _source = _backpack;
                                _magazine = _mag;
                                _magazineAmmo = _ammo;
                                _sourceKind = "FRIEND_BACKPACK";
                            };
                        } forEach (magazinesAmmoCargo _backpack);

                        if (!isNull _source) exitWith {};
                    } forEach _friendlyBackpacks;

                    // -------------------------------------------------
                    // Priority 2: nearby ammo boxes / vehicles
                    // -------------------------------------------------
                    if (isNull _source) then
                    {
                        {
                            private _container = _x;

                            {
                                private _entry = _x;
                                private _mag = _entry select 0;
                                private _ammo = _entry select 1;

                                if (
                                    _mag in _compatible &&
                                    {_ammo > 0}
                                ) exitWith
                                {
                                    _source = _container;
                                    _magazine = _mag;
                                    _magazineAmmo = _ammo;
                                    _sourceKind = "CONTAINER";
                                };
                            } forEach (magazinesAmmoCargo _container);

                            if (!isNull _source) exitWith {};
                        } forEach _containers;
                    };

                    // -------------------------------------------------
                    // Priority 3: nearby dead infantry
                    // -------------------------------------------------
                    if (isNull _source) then
                    {
                        {
                            private _corpse = _x;
                            private _corpseMags = magazinesAmmoFull [_corpse, true];

                            {
                                private _entry = _x;
                                private _mag = _entry select 0;
                                private _ammo = _entry select 1;
                                private _loaded = _entry select 2;

                                if (
                                    _mag in _compatible &&
                                    {_ammo > 0} &&
                                    {!_loaded}
                                ) exitWith
                                {
                                    _source = _corpse;
                                    _magazine = _mag;
                                    _magazineAmmo = _ammo;
                                    _sourceKind = "CORPSE";
                                };
                            } forEach _corpseMags;

                            if (!isNull _source) exitWith {};
                        } forEach _corpses;
                    };

                    // -------------------------------------------------
                    // Transfer
                    // -------------------------------------------------
                    if (
                        !isNull _source &&
                        {_magazine != ""} &&
                        {_ai canAdd _magazine}
                    ) then
                    {
                        private _transferOK = false;

                        if (_sourceKind == "CORPSE") then
                        {
                            // Corpse inventory is an actual unit inventory.
                            _source removeMagazine _magazine;
                            _ai addMagazine [_magazine, _magazineAmmo];
                            _transferOK = true;
                        }
                        else
                        {
                            // Cargo containers use magazine cargo commands.
                            // Remove one actual magazine from the source,
                            // then give the AI the same magazine/ammo state.
                            _source removeMagazineCargo [_magazine, 1];
                            _ai addMagazine [_magazine, _magazineAmmo];
                            _transferOK = true;
                        };

                        if (_transferOK) then
                        {
                            _ai setVariable ["X5_lastRearmTime", _now];
                            _group setVariable ["X5_lastLogisticsRearmTime", _now];
                            _changed = true;

                            if (_debug) then
                            {
                                diag_log format [
                                    "[X5 TAI Logistics] REARM | group=%1 | unit=%2 | weapon=%3 | magazine=%4 | ammo=%5 | source=%6 | sourceType=%7",
                                    groupId _group,
                                    name _ai,
                                    _weapon,
                                    _magazine,
                                    _magazineAmmo,
                                    if (_sourceKind == "CORPSE") then {typeOf _source} else {typeOf _source},
                                    _sourceKind
                                ];
                            };
                        };
                    };
                };
            };
        } forEach _weapons;
    };

    // -----------------------------------------------------------------
    // MEDICAL RECOVERY FROM CORPSES
    // -----------------------------------------------------------------

    private _hasMedical = false;

    {
        if (_x in (items _ai)) exitWith
        {
            _hasMedical = true;
        };
    } forEach _medicalItems;

    if (!_hasMedical) then
    {
        private _source = objNull;
        private _medicalItem = "";

        {
            private _corpse = _x;
            private _corpseItems = items _corpse;

            {
                private _item = _x;

                if (
                    _item in _medicalItems &&
                    {_ai canAdd _item}
                ) then
                {
                    _source = _corpse;
                    _medicalItem = _item;
                };

                if (!isNull _source) exitWith {};
            } forEach _corpseItems;

            if (!isNull _source) exitWith {};
        } forEach _corpses;

        if (!isNull _source && {_medicalItem != ""}) then
        {
            if (_ai canAdd _medicalItem) then
            {
                _source removeItem _medicalItem;
                _ai addItem _medicalItem;
                _changed = true;

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Logistics] MEDICAL | group=%1 | unit=%2 | item=%3 | source=%4",
                        groupId _group,
                        name _ai,
                        _medicalItem,
                        typeOf _source
                    ];
                };
            };
        };
    };
} forEach _aliveUnits;

_changed
