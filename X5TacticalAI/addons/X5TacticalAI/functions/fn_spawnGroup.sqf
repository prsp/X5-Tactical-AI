/*
    Spawn a configurable infantry group.
    Params: [position, side, size]
    Returns: Group or grpNull
*/
params ["_pos", ["_side", east], ["_size", 6]];

if (!isServer) exitWith {grpNull};
if (_pos isEqualTo []) exitWith {grpNull};

private _grp = createGroup [_side, true];
private _classes = switch (_side) do {
    case east: {
        ["O_Soldier_F","O_Soldier_AR_F","O_Soldier_LAT_F","O_Soldier_GL_F","O_Soldier_M_F","O_medic_F"]
    };
    case west: {
        ["B_Soldier_F","B_Soldier_AR_F","B_Soldier_LAT_F","B_Soldier_GL_F","B_Soldier_M_F","B_medic_F"]
    };
    case resistance: {
        ["I_Soldier_F","I_Soldier_AR_F","I_Soldier_LAT_F","I_Soldier_GL_F","I_Soldier_M_F","I_medic_F"]
    };
    default { ["O_Soldier_F"] };
};

for "_i" from 1 to (_size max 1) do {
    private _class = selectRandom _classes;
    _grp createUnit [_class, _pos, [], 8, "FORM"];
};

_grp setBehaviourStrong "SAFE";
_grp setCombatMode "YELLOW";
_grp setFormation "WEDGE";
_grp setSpeedMode "LIMITED";
_grp setVariable ["X5_TAI", true, true];
_grp setVariable ["X5_TAI_state", "PATROL", true];
_grp setVariable ["X5_TAI_lastContact", -1, true];
_grp setVariable ["X5_TAI_lastReinforce", -1, true];
_grp setVariable ["X5_TAI_lastKnownPos", [], true];
_grp setVariable ["X5_TAI_searchCenter", [], true];
_grp setVariable ["X5_TAI_searchUntil", -1, true];
_grp setVariable ["X5_TAI_combatStart", -1, true];
_grp setVariable ["X5_TAI_reinforcementRequested", false, true];

X5_TAI_groups pushBackUnique _grp;
_grp
