class CfgPatches
{
    class X5TacticalAI
    {
        name = "X5 Tactical AI";
        author = "X5 Industries";
        requiredVersion = 1.96;
        requiredAddons[] = {"A3_Functions_F"};
        units[] = {};
        weapons[] = {};
    };
};

class CfgFunctions
{
    class X5
    {
        tag = "X5";

        class TacticalAI
        {
            file = "\\X5TacticalAI\\functions";

            class init { postInit = 1; };
            class scanGroups {};
            class isValidGroup {};
            class registerGroup {};
            class unregisterGroup {};
            class getGroupState {};
            class setGroupState {};
            class getRegisteredGroups {};
        };
    };
};
