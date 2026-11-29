params ["_grp"];
if (isNull _grp) exitWith {};
{ if (!alive _x) then {deleteVehicle _x}; } forEach units _grp;
if ((count units _grp) isEqualTo 0) then {deleteGroup _grp};
X5_TAI_groups = X5_TAI_groups - [_grp];
