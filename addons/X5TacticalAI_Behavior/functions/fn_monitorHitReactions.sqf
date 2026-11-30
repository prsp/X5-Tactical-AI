/*
    X5 Tactical AI - Hit Reaction Monitor

    Installs one HitPart event handler per local AI unit in the group.
    The EH forwards the hit to fn_hitReaction.

    This function is intentionally cheap and only installs the EH once.
*/

params ["_group"];

if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

{
    private _unit = _x;

    if (
        alive _unit &&
        {local _unit} &&
        {!isPlayer _unit} &&
        {!(_unit getVariable ["X5_hitReactionEHInstalled", false])}
    ) then
    {
        _unit setVariable ["X5_hitReactionEHInstalled", true];
        _unit setVariable ["X5_lastHitDamage", damage _unit];

        _unit addEventHandler [
            "HitPart",
            {
                /*
                    HitPart (Entity) returns an ARRAY OF ARRAYS.
                    Each inner array represents one hit component.

                    The previous implementation treated the outer _this array
                    as if it were the unit object, which caused:
                    "Type Array, expected Object"
                    in fn_hitReaction.sqf.
                */
                {
                    _x params [
                        "_unit",
                        "_shooter",
                        "_bullet",
                        "_position",
                        "_velocity",
                        "_selection",
                        "_ammo",
                        "_direction",
                        "_radius",
                        "_surfaceType",
                        "_isDirectHit",
                        "_instigator"
                    ];

                    [
                        _unit,
                        _shooter,
                        _bullet,
                        _selection,
                        _ammo
                    ] call X5_fnc_hitReaction;
                } forEach _this;
            }
        ];
    };
} forEach (units _group);

true
