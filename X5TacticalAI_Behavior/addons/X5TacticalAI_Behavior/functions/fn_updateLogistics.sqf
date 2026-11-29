/*
    X5 Tactical AI - Logistics Update

    An AI can recover:
    1. Compatible ammunition for its currently carried weapons.
    2. Configured medical items when it has none.

    Recovery source:
    - Nearby dead infantry bodies only.

    The function never creates supplies. It removes an item from the
    corpse and adds that exact item to the AI.
*/

params ["_group"];

if (!isServer) exitWith {false};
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

private _corpses = (allDeadMen select {
    alive _x isEqualTo false &&
    {_x distance2D (leader _group) <= _range} &&
    {isNull (objectParent _x)}
});

if (_corpses isEqualTo []) exitWith {false};

private _changed = false;

{
    private _unit = _x;

    if (!alive _unit) then
    {
        // Medical recovery: only when this AI has none of the configured
        // medical items. One item is enough to satisfy the requirement.
        private _hasMedical = false;

        {
            if (_unit getVariable ["X5_dummy", false]) then {};
            if (_x in (items _unit)) exitWith {_hasMedical = true};
        } forEach _medicalItems;

        if (!_hasMedical) then
        {
            private _medicalSource = objNull;
            private _medicalItem = "";

            {
                if ((_x in (items _unit)) && {!isNull _medicalSource}) then {};
            } forEach [];

            {
                private _item = _x;
                if (
                    {_item in (items _unit)} &&
                    {false}
                ) then {};
            } forEach [];

            {
                private _item = _x;
                private _count = {_item == _x} count (items _unit);
                if (_count > 0) exitWith
                {
                    _medicalSource = _unit;
                    _medicalItem = _item;
                };
            } forEach _medicalItems;
        };
    };
} forEach [];

private _aliveUnits = units _group select {alive _x};

{
    private _ai = _x;

    // ---------- AMMUNITION ----------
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
            private _reserve = magazines _ai select {
                _x in _compatible
            };

            if ((count _reserve) <= _ammoThreshold) then
            {
                private _source = objNull;
                private _magazine = "";

                {
                    private _corpse = _x;
                    private _corpseMags = magazinesAmmoFull _corpse;

                    {
                        private _entry = _x;
                        private _mag = _entry select 0;

                        if (
                            {_mag in _compatible} &&
                            {(_entry select 1) > 0}
                        ) exitWith
                        {
                            _source = _corpse;
                            _magazine = _mag;
                        };
                    } forEach _corpseMags;

                    if (!isNull _source) exitWith {};
                } forEach _corpses;

                if (!isNull _source && {_magazine != ""}) then
                {
                    _source removeMagazine _magazine;
                    _ai addMagazine _magazine;
                    _changed = true;

                    if (_debug) then
                    {
                        diag_log format [
                            "[X5 TAI Logistics] REARM | %1 | weapon=%2 | magazine=%3 | source=%4",
                            groupId _group,
                            _weapon,
                            _magazine,
                            typeOf _source
                        ];
                    };
                };
            };
        };
    } forEach _weapons;

    // ---------- MEDICAL ----------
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

                if (_item in _medicalItems) exitWith
                {
                    _source = _corpse;
                    _medicalItem = _item;
                };
            } forEach _corpseItems;

            if (!isNull _source) exitWith {};
        } forEach _corpses;

        if (!isNull _source && {_medicalItem != ""}) then
        {
            _source removeItem _medicalItem;
            _ai addItem _medicalItem;
            _changed = true;

            if (_debug) then
            {
                diag_log format [
                    "[X5 TAI Logistics] MEDICAL | %1 | item=%2 | source=%3",
                    groupId _group,
                    _medicalItem,
                    typeOf _source
                ];
            };
        };
    };
} forEach _aliveUnits;

_changed
