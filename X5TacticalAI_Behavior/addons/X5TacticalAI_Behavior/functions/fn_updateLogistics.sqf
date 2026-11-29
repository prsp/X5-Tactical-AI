/*
    X5 Tactical AI - Logistics Update

    Phase 1:
    - Recover compatible ammunition from nearby dead infantry.
    - Recover configured medical items when the AI has none.
    - Never create supplies.
    - Remove the exact item from the corpse only after the receiving AI
      confirms it has inventory capacity.

    Ammo logic:
    - Check primary / secondary / handgun weapons.
    - If the AI has no reserve magazine compatible with that weapon,
      search nearby corpses for a compatible magazine with ammo.
    - Loaded magazines are not counted as reserve magazines.

    Medical logic:
    - If the AI has none of the configured medical items, search nearby
      corpses for one.

    Locality:
    Inventory operations are performed only on the machine that owns
    the AI group.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_registered", false]) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};
if (!local _group) exitWith {false};

private _range = missionNamespace getVariable ["X5_TAI_logisticsSearchRange", 40];
private _ammoThreshold = missionNamespace getVariable ["X5_TAI_logisticsAmmoThreshold", 0];
private _medicalItems = missionNamespace getVariable [
    "X5_TAI_logisticsMedicalItems",
    ["FirstAidKit", "Medikit"]
];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

// Only dead infantry bodies that are actually near the group.
// Dead units inside vehicles are ignored for this first implementation.
private _corpses = allDeadMen select
{
    !isNull _x &&
    {_x distance2D _leader <= _range} &&
    {isNull objectParent _x}
};

if (_corpses isEqualTo []) exitWith {false};

private _changed = false;

// ---------------------------------------------------------------------
// AMMUNITION RECOVERY
// ---------------------------------------------------------------------

private _aliveUnits = units _group select {alive _x};

{
    private _ai = _x;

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

            // Count only reserve magazines, not the magazine currently
            // loaded into a weapon.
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
                private _magazineAmmo = 0;

                {
                    private _corpse = _x;
                    private _corpseMags = magazinesAmmoFull [_corpse, true];

                    {
                        private _entry = _x;
                        private _mag = _entry select 0;
                        private _ammo = _entry select 1;
                        private _loaded = _entry select 2;

                        if (
                            {_mag in _compatible} &&
                            {_ammo > 0} &&
                            {!_loaded}
                        ) then
                        {
                            _source = _corpse;
                            _magazine = _mag;
                            _magazineAmmo = _ammo;
                        };

                        if (!isNull _source) exitWith {};
                    } forEach _corpseMags;

                    if (!isNull _source) exitWith {};
                } forEach _corpses;

                if (!isNull _source && {_magazine != ""}) then
                {
                    // Re-check capacity immediately before transfer.
                    if (_ai canAdd _magazine) then
                    {
                        _source removeMagazine _magazine;
                        _ai addMagazine [_magazine, _magazineAmmo];
                        _changed = true;

                        if (_debug) then
                        {
                            diag_log format [
                                "[X5 TAI Logistics] REARM | role=%1 | group=%2 | unit=%3 | weapon=%4 | magazine=%5 | source=%6",
                                if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
                                groupId _group,
                                name _ai,
                                _weapon,
                                _magazine,
                                typeOf _source
                            ];
                        };
                    };
                };
            };
        };
    } forEach _weapons;

    // -----------------------------------------------------------------
    // MEDICAL RECOVERY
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
                    {_item in _medicalItems} &&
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
            // Re-check capacity immediately before transfer.
            if (_ai canAdd _medicalItem) then
            {
                _source removeItem _medicalItem;
                _ai addItem _medicalItem;
                _changed = true;

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Logistics] MEDICAL | role=%1 | group=%2 | unit=%3 | item=%4 | source=%5",
                        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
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
