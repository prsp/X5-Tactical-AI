/* [_group] call X5_fnc_getGroupState */
params ["_group"];

if (isNull _group) exitWith {"UNREGISTERED"};
_group getVariable ["X5_state", "UNREGISTERED"]
