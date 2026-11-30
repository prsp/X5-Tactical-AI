class CfgPatches
{
    class X5TacticalAI_Behavior
    {
        name = "X5 Tactical AI - Behavior";
        author = "X5 Industries";
        requiredVersion = 1.96;
        requiredAddons[] = {"X5TacticalAI"};
        units[] = {};
        weapons[] = {};
    };
};

class CfgFunctions
{
    class X5
    {
        tag = "X5";

        class TacticalAIBehavior
        {
            file = "\X5TacticalAI_Behavior\functions";

            class behaviorInit { postInit = 1; };
            class behaviorLoop {};
            class combatScheduler {};
            class updateGroupBehavior {};
            class restoreGroupBehavior {};
            class logisticsInit { postInit = 1; };
            class logisticsLoop {};
            class updateLogistics {};
            class tacticalItems {};
            class findCover {};
            class combatMovement {};
            class monitorGunfire {};
            class investigateGunfire {};
            class mortarSupport {};
            class vehicleSupport {};
            class uavSupport {};
            class shareTargetInfo {};
            class hitReaction {};
            class monitorHitReactions {};
            class suppressionReaction {};
            class engineerSupport {};
            class advancedCover {};
            class staticWeaponAssembly {};
            class staticWeaponCrew {};
            class tacticalPeek {};
        };
    };
};
