class CfgPatches {
    class mexfor_acre2_boot {
        name = "MEXFOR Complements - ACRE2";
        author = "DUPONT Studios";
        requiredVersion = 2.22;
        requiredAddons[] = {"acre_sys_core"};
        units[] = {};
        weapons[] = {};
    };
};
// ACRE uses this global expression before rendering the fullscreen menu.
tooltipDelay = "call compile preprocessFileLineNumbers 'mexfor_acre2_boot\boot.sqf'; 0;";
