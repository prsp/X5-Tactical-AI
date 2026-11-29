/* Remove all waypoints from a group. */
params ["_grp"];
if (isNull _grp) exitWith {};
while {count waypoints _grp > 0} do {
    deleteWaypoint [_grp, 0];
};
