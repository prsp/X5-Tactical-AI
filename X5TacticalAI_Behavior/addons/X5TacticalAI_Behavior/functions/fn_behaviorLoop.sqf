/*
    X5 Tactical AI - Behavior Loop

    Processes the groups already registered by X5 AI Core.
    Behavior is intentionally source-agnostic: Eden, Zeus, EOS, DAC,
    or mission scripts are all treated identically after registration.

    Only the current locality owner processes a group.
*/

if (!isServer && {hasInterface}) exitWith {};

private _groups = call X5_fnc_getRegisteredGroups;

{
    private _group = _x;

    if (
        !isNull _group &&
        {local _group} &&
        {_group getVariable ["X5_registered", false]} &&
        {_group getVariable ["X5_behaviorEnabled", true]}
    ) then
    {
        [_group] call X5_fnc_updateGroupBehavior;
    };
} forEach _groups;
