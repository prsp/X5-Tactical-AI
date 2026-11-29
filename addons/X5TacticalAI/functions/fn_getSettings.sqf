/*
    X5 Tactical AI Framework
    Returns a setting from CfgX5TacticalAI, falling back to _default.
*/
params ["_name", "_default"];
private _cfg = configFile >> "CfgX5TacticalAI" >> _name;
if (isNumber _cfg) exitWith { getNumber _cfg };
if (isText _cfg) exitWith { getText _cfg };
if (isArray _cfg) exitWith { getArray _cfg };
_default
