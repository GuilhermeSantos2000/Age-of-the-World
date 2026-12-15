//==============================================================================
/* aiCore.xs

   This file includes all other files in the core folder, and will be included
   by aiMain.xs.

   This file also contains functions and rules that don't belong to other files.

*/
//==============================================================================

//==============================================================================
// Function forward declarations.
//==============================================================================
// Used in loader file to override default values, called at start of main().
mutable void preInit() {}

// Used in loader file to override initialization decisions, called at end of main().
mutable void postInit() {}

// Buildings.
mutable bool selectBuildPlanPosition(int planID = -1, int puid = -1, int baseID = -1) { return (false); }
mutable bool addBuilderToPlan(int planID = -1, int puid = -1, int numberBuilders = 1) { return (false); }

// Military
mutable void endDefenseReflex() {}

// Chats.
mutable void sendStatement(int playerIDorRelation = -1, int commPromptID = -1, vector vec = cInvalidVector) {}
mutable void forceAge2Monitor() {}

// Setup.
mutable void deathMatchStartupBegin() {}
mutable void initCeylonNomadStart() {}
mutable void init() {}

// Core.
mutable void updateSettlersAndPopManager() {}
mutable void revoltedHandler(int techID = -1) {}

//==============================================================================
// Includes.
//==============================================================================
include "core\aiGlobals.xs";
include "core\aiUtilities.xs";
include "core\aiBuildingPlacements.xs";
include "core\aiBuildings.xs";
include "core\aiTechs.xs";
include "core\aiExploration.xs";
include "core\aiEconomicUnits.xs";
include "core\aiEconomy.xs";
include "core\aiMilitaryUnits.xs";
include "core\aiMilitaryAttacking.xs";
include "core\aiMilitaryDefending.xs";
include "core\aiMilitaryNavy.xs";
include "core\aiHCCards.xs";
include "core\aiChats.xs";
include "core\aiSetup.xs";

//==============================================================================
void gameOverHandler(int nothing = 0)
{
   debugCore("GG, Game Over!");
   bool iWon = kbHasPlayerLost(cMyID);
   
   for (pid = 1; < cNumberPlayers)
   {
      if (pid == cMyID)
      {
         continue;
      }
      
      string playerName = kbGetPlayerName(pid);
      debugCore("PlayerName: " + playerName);
      
      // Does a record exist?
      int playerHistoryID = aiPersonalityGetPlayerHistoryIndex(playerName);
      if (playerHistoryID == -1) // This should never fire since we checked for this during setup too.
      {
         debugCore("WARNING: We somehow don't have a player history at the end of the game???" +
            " What happened in the startup code?");
         // Let's make a new player history.
         playerHistoryID = aiPersonalityCreatePlayerHistory(playerName);
      }
      
      /* Store the following user vars:
            heBeatMeLastTime
            iBeatHimLastTime
            iCarriedHimLastTime
            heCarriedMeLastTime
            iWonLastGame
      */
      if (iWon == true)
      {
         aiPersonalitySetPlayerUserVar(playerHistoryID, "iWonLastGame", 1.0);
         if (kbIsPlayerEnemy(pid) == true)
         {
            aiPersonalitySetPlayerUserVar(playerHistoryID, "iBeatHimLastTime", 1.0);
            aiPersonalitySetPlayerUserVar(playerHistoryID, "heBeatMeLastTime", 0.0);
            debugCore("I won and this player was my enemy");
         }
      }
      else // We lost.
      {
         aiPersonalitySetPlayerUserVar(playerHistoryID, "iWonLastGame", 0.0);
         if (kbIsPlayerEnemy(pid) == true)
         {
            aiPersonalitySetPlayerUserVar(playerHistoryID, "iBeatHimLastTime", 0.0);
            aiPersonalitySetPlayerUserVar(playerHistoryID, "heBeatMeLastTime", 1.0);
            debugCore("I lost and this player was my enemy");
         }
      }
      
      if (kbIsPlayerAlly(pid) == true)
      {
         if (aiGetScore(cMyID) > (1.5 * aiGetScore(pid))) // I caried my ally.
         {
            aiPersonalitySetPlayerUserVar(playerHistoryID, "iCarriedHimLastTime", 1.0);
            debugCore("I carried this allied player");
         }
         else
         {
            aiPersonalitySetPlayerUserVar(playerHistoryID, "iCarriedHimLastTime", 0.0);
         }
         if (aiGetScore(pid) > (1.5 * aiGetScore(cMyID))) // My ally carried me.
         {
            debugCore("This allied player carried me");
            aiPersonalitySetPlayerUserVar(playerHistoryID, "heCarriedMeLastTime", 1.0);
         }
         else
         {
            aiPersonalitySetPlayerUserVar(playerHistoryID, "heCarriedMeLastTime", 0.0);
            debugCore("I neither carried this allied player nor did he carry me");
         }
      }
      else // We were enemies so we couldn't have carried each other.
      {
         aiPersonalitySetPlayerUserVar(playerHistoryID, "iCarriedHimLastTime", 0.0);
         aiPersonalitySetPlayerUserVar(playerHistoryID, "heCarriedMeLastTime", 0.0);
      }
   }
}

//==============================================================================
// ShouldIResign
//==============================================================================
rule ShouldIResign
minInterval 7
inactive
{
   // Don't resign during treaty since that looks dumb.
   // Don't resign too soon.
   // Don't resign if we have over 30 active pop slots.
   if ((aiTreatyActive() == true) || (kbGetPop() >= 30) || (xsGetTime() < 10 * 60 * 1000))
   {
      return;
   }
   
   bool humanAlly = false; // Set true if we have a surviving human ally.
   // Look for human allies.
   for (i = 1; <= cNumberPlayers)
   {
      if ((kbIsPlayerAlly(i) == true) && (kbHasPlayerLost(i) == false) && (kbIsPlayerHuman(i) == true))
      {
         humanAlly = true;    // Don't return just yet, let's see if we should chat.
      }
   }
   
   // Resign if the known enemy pop is > 10x mine.
   int enemyPopTotal = 0;
   int enemyCount = 0;
   int myPopTotal = 0;
   
   for (i = 1; < cNumberPlayers)
   {
      if (kbHasPlayerLost(i) == false)
      {
         if (i == cMyID)
         {
            myPopTotal += kbUnitCount(i, cUnitTypeUnit, cUnitStateAlive);
         }
         if (kbIsPlayerEnemy(i) == true)
         {
            enemyPopTotal += kbUnitCount(i, cUnitTypeUnit, cUnitStateAlive);
            enemyCount++;
         }
      }
   }
   
   if (enemyCount < 1)
   {
      enemyCount = 1; // Avoid div by 0.
   }
   
   float enemyRatio = (enemyPopTotal / enemyCount) / myPopTotal;
   
   // My pop is 1/3 the average known pop of enemies so I'm going to whine to my human ally.
   if ((enemyRatio > 3) && (humanAlly == true))
   {
      sendStatement(cPlayerRelationAllyExcludingSelf, cAICommPromptToAllyImReadyToQuit);
      xsEnableRule("resignRetry");
      xsDisableRule("ShouldIResign");
      return; // Never resign if we still have a human ally.
   }
   
   // My pop is 1/4 the average known pop of enemies.
   // I have no TC.
   // I have no human ally that I want to stay in the game for so try to resign.
   if ((enemyRatio > 4) && (kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateAlive) < 1) && (humanAlly == false))
   {
      debugCore("Attempting to resign since I'm heavily outnumbered and have no Town Center left");
      aiAttemptResign(cAICommPromptToEnemyMayIResign);
      xsDisableRule("ShouldIResign");
   }
}

rule resignRetry
inactive
minInterval 240
{
   xsEnableRule("ShouldIResign");
   xsDisableRule("resignRetry");
}

//==============================================================================
// resignHandler
// We've asked the enemy player if we could resign, here we handle his answer (result).
//==============================================================================
void resignHandler(int result = -1)
{
   if (result == 0)
   {
      debugCore("Enemy player rejected our resign request, we must play on");
      xsEnableRule("resignRetry");
   }
   else
   {
      debugCore("Enemy player accepted our resign request, we now kill ourselves");
      aiResign();
   }
   
}

//==============================================================================
// abilityManager
// Use abilities when appropriate.
//==============================================================================
rule abilityManager
inactive
minInterval 12
{
   vector myBaseLocation = kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID));
   int closestBaseID = kbFindClosestBase(cPlayerRelationEnemy, myBaseLocation);
   vector targetLocation = cInvalidVector;
   
   // Inspiration.
   if (cMyCiv == cCivIndians)
   {
      // Check if we have a Tower of Victory.
      int towerOfVictoryID = getUnit(gTowerOfVictoryPUID, cMyID, cUnitStateAlive);
      
      if (towerOfVictoryID >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(towerOfVictoryID, cProtoPowerypPowerAttackBlessing) == true)
         {
            int firstAttackPlanID = aiPlanGetIDByTypeAndVariableType(cPlanCombat, cCombatPlanCombatType,
               cCombatPlanCombatTypeAttack);
            // Go through all the relevant plans and see if any of them are in combat.
            if ((aiPlanGetVariableBool(firstAttackPlanID, cCombatPlanInCombat, 0) == true) ||
               (aiPlanGetVariableBool(gLandDefendPlan0, cCombatPlanInCombat, 0) == true) ||
               (aiPlanGetVariableBool(gLandReservePlan, cCombatPlanInCombat, 0) == true))
            {
               aiTaskUnitSpecialPower(towerOfVictoryID, cProtoPowerypPowerAttackBlessing, -1, cInvalidVector);
            }
         }
      }
   }
   // Cease Fire.
   if (cMyCiv == cCivIndians)
   {
      // Check if we have a Taj Mahal.
      int tajMahalID = getUnit(gTajMahalPUID, cMyID, cUnitStateAlive);
      
      if (tajMahalID >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(tajMahalID, cProtoPowerypPowerCeaseFire) == true)
         {
            // Check if we're under attack.
            if (gDefenseReflexBaseID == kbBaseGetMainID(cMyID))
            {
               aiTaskUnitSpecialPower(tajMahalID, cProtoPowerypPowerCeaseFire, -1, cInvalidVector);
            }
         }
      }
   }
   // Transcendence.
   if (cMyCiv == cCivChinese)
   {
      // Check if we have a Temple of Heaven.
      int templeOfHeavenID = getUnit(gTempleOfHeavenPUID, cMyID, cUnitStateAlive);
      
      if (templeOfHeavenID >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(templeOfHeavenID, cProtoPowerypPowerGoodFortune) == true)
         {
            // Check if our land military is missing 50% of their HP or more.
            float armyMaxHP = getPlayerArmyHPs(cMyID, false);
            float armyCurrentHP = getPlayerArmyHPs(cMyID, true);
            float hpRatio = armyCurrentHP / armyMaxHP;
            if (hpRatio < 0.5)
            {
               aiTaskUnitSpecialPower(templeOfHeavenID, cProtoPowerypPowerGoodFortune, -1, cInvalidVector);
            }
         }
      }
   }
   // Informers.
   if (cMyCiv == cCivJapanese)
   {
      // Check if we have a Great Buddha.
      int greatBuddhaID = getUnit(gGreatBuddhaPUID, cMyID, cUnitStateAlive);
      
      if (greatBuddhaID >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(greatBuddhaID, cProtoPowerypPowerInformers) == true)
         {
            aiTaskUnitSpecialPower(greatBuddhaID, cProtoPowerypPowerInformers, -1, cInvalidVector);
         }
      }
   }
   // Spyglass.
   if (cMyCiv == cCivPortuguese)
   {
      int explorerIDSpyglass = getUnit(cUnitTypeExplorer, cMyID, cUnitStateAlive);
      
      if (explorerIDSpyglass >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(explorerIDSpyglass, cProtoPowerPowerLOS) == true)
         {
            if (closestBaseID == -1)
            { // If not yet visible, search for the enemy on the mirror position of my base.
                  targetLocation = guessEnemyLocation();
            }
            if ((targetLocation == cInvalidVector) ||
               (kbLocationVisible(targetLocation) == true) ||
               (closestBaseID != -1))
            { // Otherwise reveal the closest enemy base for new information.
               targetLocation = kbBaseGetLocation(kbBaseGetOwner(closestBaseID), closestBaseID);
            }
            if (targetLocation != cInvalidVector)
            {
               aiTaskUnitSpecialPower(explorerIDSpyglass, cProtoPowerPowerLOS, -1, targetLocation);
            }
         }
      }
   }
   // Hot Air Balloon.
   if (civIsEuropean() == true)
   {
      int explorerIDBalloon = getUnit(cUnitTypeExplorer, cMyID, cUnitStateAlive);
      
      if (explorerIDBalloon >= 0)
      {
         if (aiCanUseAbility(explorerIDBalloon, cProtoPowerPowerBalloon) == true)
         {
            if (closestBaseID == -1)
            { // If not yet visible, search for the enemy on the mirror position of my base.
               targetLocation = guessEnemyLocation();
            }
            if ((targetLocation == cInvalidVector) || (kbLocationVisible(targetLocation) == true) || (closestBaseID != -1))
            { // Otherwise reveal the closest enemy base for new information.
               targetLocation = kbBaseGetLocation(kbBaseGetOwner(closestBaseID), closestBaseID);
            }
            if (targetLocation != cInvalidVector)
            {
               aiTaskUnitSpecialPower(explorerIDBalloon, cProtoPowerPowerBalloon, -1, targetLocation);
               int balloonExplore = aiPlanCreate("Balloon Explore", cPlanExplore);
               aiPlanSetDesiredPriority(balloonExplore, 75);
               aiPlanAddUnitType(balloonExplore, cUnitTypeHotAirBalloon, 0, 1, 1);
               aiPlanSetBaseID(balloonExplore, kbBaseGetMainID(cMyID));
               aiPlanSetVariableBool(balloonExplore, cExplorePlanDoLoops, 0, false);
               aiPlanSetActive(balloonExplore);
            }
         }
      }
   }
   /* Combat plans can already use abilities and the bombard logic below is quite bad.
   // Long-range Bombardment Attack
   if (civIsNative() == false)
   {
      int monitorID = getUnit(gMonitorUnit, cMyID, cUnitStateAlive);
      if (monitorID >= 0)
      {
         // Check if the ability is off cooldown.
         if (aiCanUseAbility(monitorID, cProtoPowerPowerLongRange) == true)
         {
            vector monitorLocation = kbUnitGetPosition(monitorID);
            int targetIDmonitor = getUnitByLocation(
               cUnitTypeBuilding, cPlayerRelationEnemyNotGaia, cUnitStateAlive, monitorLocation, 100.0);
            if (targetIDmonitor != -1)
            {
               aiTaskUnitSpecialPower(monitorID, cProtoPowerPowerLongRange, targetIDmonitor, cInvalidVector);
            }
         }
      
   }
   */
   /* This upgrade is currently not being researched by the AI thus this logic below is unneeded.
   // Heal
   if ((cMyCiv == cCivXPIroquois) && (kbTechGetStatus(cTechBigFirepitSecretSociety) == cTechStatusActive))
   {
      int warchiefIDHeal = -1;
      warchiefIDHeal = getUnit(cUnitTypexpIroquoisWarChief, cMyID, cUnitStateAlive);
      if ((warchiefIDHeal >= 0) && aiCanUseAbility(warchiefIDHeal, cProtoPowerPowerHeal) == true &&
          (kbUnitGetHealth(warchiefIDHeal) < 0.8))
      {
         vector warchiefLocation = kbUnitGetPosition(warchiefIDHeal);
         aiTaskUnitSpecialPower(warchiefIDHeal, cProtoPowerPowerHeal, -1, warchiefLocation);
      }
   }
   */
   // Minor native Somali Lighthouse ability.
   if (isMinorNativePresent(cCivSomali) == true)
   {
      if (kbTechGetStatus(cTechDENatSomaliLighthouses) == cTechStatusActive)
      {
         int tradingPostID = checkAliveSuitableTradingPost(cCivSomali);
         if (tradingPostID > -1)
         { // Must target this ability on itself.
            aiTaskUnitSpecialPower(tradingPostID, cProtoPowerdeNatSomaliLighthouse, tradingPostID, cInvalidVector);
         }
      }
   }
}

//==============================================================================
// revoltedHandler
//==============================================================================
void revoltedHandler(int techID = -1)
{
   xsDisableRule("ageUpgradeMonitor"); // If we implement Mexican revolutions this needs to be changed.
   xsDisableRule("age5Monitor");
   debugCore("!!! We revolted with " + kbGetTechName(techID) + "!!!");
   
   if (cMyCiv == cCivOttomans)
   {
      debugCore("DISABLING Rule: 'toggleAutomaticSettlerSpawning' because we revolted so it no longer applies to us.");
      xsDisableRule("toggleAutomaticSettlerSpawning");
   }

   if (techID == cTechDERevolutionHaiti || techID == cTechDERevolutionUSA || techID == cTechDERevolutionBrazil ||
       techID == cTechDERevolutionIndonesia || techID == cTechDERevolutionColombia || techID == cTechDERevolutionHungaryGerman ||
       techID == cTechDERevolutionPrussia || techID == cTechDERevolutionArgentina || techID == cTechDERevolutionBarbaryStates ||
       techID == cTechDERevolutionHungaryMaltese || techID == cTechDERevolutionMXTexas || techID == cTechDERevolutionEgypt ||
       techID == cTechDERevolutionHungaryOttoman || techID == cTechDERevolutionRomania || techID == cTechDERevolutionPeru ||
       techID == cTechDERevolutionColombiaPortuguese || techID == cTechDERevolutionHungaryRussian || techID == cTechDERevolutionMexico ||
       techID == cTechDERevolutionChile)
   {
      gRevolutionType = cRevolutionMilitary;
      gRevoltedAndCantBuild = true;
      debugCore("We've revolted and now we can't build anymore!");

      // Set all Settler related stuff to 0 but leave the default array to potentially restore everything. If cards arrive
      // that re-enable economy we handle that in transportShipmentArrive.
      aiPlanSetVariableInt(gSettlerMaintainPlan, cTrainPlanNumberToMaintain, 0, 0);
      for (i = cAge1; <= cvMaxAge)
      {
         xsArraySetInt(gTargetSettlerCounts, i, 0);
      }
      
      int numPlans = aiPlanGetActiveCount();
      int planID = -1;
      
      // Destroy all gather plans when our settlers transformed into military units.
      // Make sure our build plans go away if they're not using a Wagon. Yes this can also remove plans using a hero, w/e...
      for (i = 0; < numPlans)
      {
         planID = aiPlanGetIDByActiveIndex(i);
         switch (aiPlanGetType(planID))
         {
            case cPlanBuild:
            {
               aiRemoveBuildPlansAfterMilitaryRevo(gEconUnit);
               break;
            }
            case cPlanGather:
            {
               aiPlanDestroy(planID);
               break;
            }
         }
      }

      // Military revolts can't train Fishing Boats so null out the maintain plan and disable the manager.
      // Enable it all again in transportShipmentArrive when appropriate.
      if (gFishingBoatMaintainPlan > 0)
      {
         xsDisableRule("fishManager");
         aiPlanSetVariableInt(gFishingBoatMaintainPlan, cTrainPlanNumberToMaintain, 0, 0);
      }

      // Check if we need to force end a DM start.
      if (xsIsRuleEnabled("deathMatchStartupMiddle") || xsIsRuleEnabled("deathMatchStartupEnd") ||
          xsIsRuleEnabled("deathMatchStartupFinale"))
      {
         xsDisableRule("deathMatchStartupMiddle");
         xsDisableRule("deathMatchStartupEnd");
         xsEnableRule("deathMatchStartupFinale");
         xsSetRuleMinInterval("deathMatchStartupFinale", 0);
         debugCore("Force ending a DM start.");
      }
   }
   else
   {
      gRevolutionType = cRevolutionEconomic;
      gRevoltedAndCantBuild = false;
      debugCore("We've revolted but retain our builders/gatherers!");

      // Delete the Trek Wagons we get from this revolution since we don't use them.
      if (techID == cTechDERevolutionSouthAfrica)
      {
         int trekWagonQueryID = createSimpleUnitQuery(cUnitTypedeREVStarTrekWagon, cMyID, cUnitStateAlive);
         int numberFound = kbUnitQueryExecute(trekWagonQueryID);
         for (i = 0; < numberFound)
         {
            aiTaskUnitDelete(kbUnitQueryGetResult(trekWagonQueryID, i));
         }
      }
   }
   
   updateSettlersAndPopManager();
}

//==============================================================================
// ageTransitionManager
// Run military and building manager early to update resources we need.
//==============================================================================
rule ageTransitionManager
inactive
minInterval 1
{
   static int counter = 0;
   
   switch (counter)
   {
      case 0:
      {
         if (xsIsRuleEnabled("artilleryMaintainMonitor") == false)
         {
            xsEnableRule("artilleryMaintainMonitor");
            artilleryMaintainMonitor();// Call instantly to get started.
         }
         if (xsIsRuleEnabled("militaryMaintainMonitor") == false)
         {
            xsEnableRule("militaryMaintainMonitor");
            militaryMaintainMonitor(); // Call instantly to get started.
         }
         break;
      }
      case 1:
      {
         militaryBuildingMonitor();
         break;
      }
      case 2:
      {
         updateResourceDistribution(true);
         break;
      }
   }
   
   counter++;
   if (counter >= 3)
   {
      xsDisableRule("ageTransitionManager");
      counter = 0;
   }
}

//==============================================================================
// age5Monitor
// Watch for us reaching age 5.
//==============================================================================
rule age5Monitor
inactive
minInterval 10
{
   if (kbGetAge() >= cAge5)
   {
      debugCore("");
      debugCore("*** We're in age 5!!!");
      gAgeUpTime = xsGetTime();
      
      updateSettlersAndPopManager();
      updateWantedTowers();
      
      if (civIsEuropean() == true)
      {
         xsEnableRule("capitolConstructionMonitor");
      }
      
      if (civIsAfrican() == true)
      {
         updateChosenAfricanAlliances();
      }
      else
      {
         xsEnableRule("bigNativeUpgradeMonitor");
      }

      xsDisableRule("age5Monitor");
      debugCore("*** End of age5Monitor rule");
      debugCore("");
   }
}

//==============================================================================
// age4Monitor
// Watch for us reaching age 4.
//==============================================================================
rule age4Monitor
inactive
minInterval 10
{
   if (kbGetAge() >= cAge4)
   {
      debugCore("");
      debugCore("*** We're in age 4!!!");
      gAgeUpTime = xsGetTime();
      
      aiPopulatePoliticianList(); // Update the list of possible age-up choices we have now.
      updateSettlersAndPopManager();
      updateWantedTowers();
      
      if (cMyCiv == cCivIndians || cMyCiv == cCivSPCIndians)
      {
         xsEnableRule("sacredFieldConstructionMonitor");
         xsEnableRule("sacredFieldUpgradeMonitor");
      }
      if (civIsNative() == true)
      {
         xsEnableRule("gunRunningUpgradeMonitor");
      }
      else
      {
         xsEnableRule("outlawUpgradeMonitor");
      }
      xsEnableRule("balloonMonitor");
      if (cMyCiv == cCivDEInca)
      {
         xsEnableRule("tamboUpgradeMonitor");
      }
      if (cMyCiv == cCivDEMaltese && cDifficultyCurrent >= cDifficultyHard)
      {
         xsEnableRule("fixedGunConstructionMonitor");
      }
      if (cDifficultyCurrent >= cDifficultyModerate &&
          (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy))
      {
         xsEnableRule("shrineUpgradeMonitor");
      }
      
      if (civIsAfrican() == true)
      {
         updateChosenAfricanAlliances();
      }

      if (civIsEuropean() == true && aiGetGameMode() == cGameModeIndependence)
      {
         xsEnableRule("factoryTacticMonitor");
         xsEnableRule("factoryConstructionMonitor");
      }
      
      xsDisableRule("age4Monitor");
      debugCore("*** End of age4Monitor rule");
      debugCore("");

      xsEnableRule("age5Monitor");
      age5Monitor(); // Check if we're already in a later age instantly.
   }
}

//==============================================================================
// age3Monitor
// Watch for us reaching age 3.
//==============================================================================
rule age3Monitor
inactive
minInterval 10
{
   if (kbGetAge() >= cAge3)
   {
      debugCore("");
      debugCore("*** We're in age 3!!!");
      gAgeUpTime = xsGetTime();

      aiPopulatePoliticianList(); // Update the list of possible age-up choices we have now.
      updateSettlersAndPopManager();
      updateWantedTowers();
      
      // Switch the MM tactic to 50% Influence/Coin.
      if (cMyCiv == cCivDEEthiopians)
      {
         xsEnableRule("setMountainMonasteryTactic");
      }
      
      // Enable the baseline Church upgrade monitor for everybody, so many mechanics give access to a Church...
      xsEnableRule("churchUpgradeMonitor");
   

      if (cMyCiv == cCivOttomans)
      {
         // It only makes sense to keep this spawning tracker enabled if we're not allowed to reach the build limit of our
         // gEconUnit.
         int comparisonDifficulty = gSPC == true ? cDifficultyExpert : cDifficultyHard;
         if ((cDifficultyCurrent >= comparisonDifficulty) && (cvMaxCivPop == -1))
         {
            debugCore("DISABLING Rule: 'toggleAutomaticSettlerSpawning' because we're allowed to reach " +
               "the build limit of gEconUnit");
            xsDisableRule("toggleAutomaticSettlerSpawning");
         }
      }
      xsEnableRule("militaryLineUpgradeManager");
      xsEnableRule("nativeLineUpgradeManager");
      // Enable the Tower upgrade monitor for everybody apart from Lakota, they only use the War Hut monitor.
      if (cMyCiv != cCivXPSioux)
      {
         xsEnableRule("towerUpgradeMonitor");
      }

      xsEnableRule("outlawMercenaryMaintainMonitor");
      xsEnableRule("saloonConstructionMonitor");
      xsEnableRule("churchConstructionMonitor");
      
      // Enable the rule to upgrade the War Huts, this is done separately from the other Towers.
      if ((cMyCiv == cCivXPSioux) || (cMyCiv == cCivXPAztec))
      {
         xsEnableRule("warHutUpgradeMonitor");
      }
      
      // Switch from war hut to nobles hut.
      if (cMyCiv == cCivXPAztec)
      {
         gTowerUnit = cUnitTypeNoblesHut;
      }
      
      if (cMyCiv == cCivDEInca)
      {
         // The Stronghold can be considered as both a Tower and a Fort, if we're allowed to make one enable it.
         xsEnableRule("strongholdConstructionMonitor");
         xsEnableRule("strongholdUpgradeMonitor");
         if (cDifficultyCurrent >= cDifficultyEasy)
         {
            // Enable this one later as we only want to get these starting from Fortress.
            xsEnableRule("bigButtonIncaMonitor");
         }
      }
      
      if (cMyCiv == cCivMuisca)
      {
         xsEnableRule("cercadoConstructionMonitor");
         xsEnableRule("cercadoUpgradeMonitor");
      }
      
      // Enable Arsenal upgrades for Europeans
      if (civIsEuropean() == true)
      {
         xsEnableRule("arsenalUpgradeMonitor");
         xsEnableRule("arsenalConstructionMonitor");
         if (cMyCiv == cCivDESwedish)
         {
            xsEnableRule("advancedArsenalUpgradeMonitor");
         }
         xsEnableRule("forwardBaseManager");
      }
      
      if (civIsNative() == true)
      {
         xsEnableRule("danceMonitor");
         xsEnableRule("communityPlazaConstructionMonitor");
      }
      
      // Enable navy upgrades
      if (gNavyMap == true)
      {
         xsEnableRule("navyUpgradeMonitor");
      }
      
      if (civIsAfrican() == true)
      {
         updateChosenAfricanAlliances();
         xsEnableRule("africanLivestockUpgradeMonitor");
         xsEnableRule("livestockMaintainMonitor");
         xsEnableRule("livestockMarketMonitor");
         xsEnableRule("africanArtilleryUnlock");
      }
      
      if (civIsAsian() == true)
      {
         xsEnableRule("consulateConstructionMonitor");
         xsEnableRule("consulateMonitor");
         xsEnableRule("consulateArmyMaintainMonitor");
         xsEnableRule("monasteryUpgradeMonitor");
      }
      
      xsDisableRule("age3Monitor");
      debugCore("*** End of age3Monitor rule");
      debugCore("");

      xsEnableRule("age4Monitor");
      age4Monitor(); // Check if we're already in a later age instantly.
   }
}

//==============================================================================
// age2Monitor
// Watch for us reaching age 2.
//==============================================================================
rule age2Monitor
inactive
group tcComplete
minInterval 5
{
   int age = kbGetAge();
   if (age >= cAge2) // We're in age 2
   {
      debugCore("");
      debugCore("*** We're in age 2!!!");
      gAgeUpTime = xsGetTime();
      
      // These numbers belonged to the now deprecated eco system
      // They're just used by other eco plans not being the main gathering.
      kbSetTargetSelectorFactor(cTSFactorDistance, -40.0);
      kbSetTargetSelectorFactor(cTSFactorPoint, 10.0);
      kbSetTargetSelectorFactor(cTSFactorTimeToDone, 0.0);
      kbSetTargetSelectorFactor(cTSFactorBase, 100.0);
      kbSetTargetSelectorFactor(cTSFactorDanger, -40.0);
      
      aiPopulatePoliticianList(); // Update the list of possible age-up choices we have now.
      updateSettlersAndPopManager();
      updateWantedTowers();
	  
	  xsEnableRule("AotWTechsMonitor");
      
      // Enable the native upgrades we scanned for at game start.
      if (gNativeTribeCiv1 != -1)
      {
         xsEnableRule("nativeTribeUpgradeMonitor1");
      }
      if (gNativeTribeCiv2 != -1)
      {
         xsEnableRule("nativeTribeUpgradeMonitor2");
      }
      if (gNativeTribeCiv3 != -1)
      {
         xsEnableRule("nativeTribeUpgradeMonitor3");
      }
      if (gNativeTribeCiv1 == cCivBerbers || gNativeTribeCiv2 == cCivBerbers || gNativeTribeCiv3 == cCivBerbers)
      {
         xsEnableRule("maintainBerberNomads");
      }
      if (gNativeTribeCiv1 == cCivCree || gNativeTribeCiv2 == cCivCree || gNativeTribeCiv3 == cCivCree)
      {
         xsEnableRule("maintainCreeCoureurs");
      }

      xsEnableRule("dockConstructionMonitor");
      xsEnableRule("militaryBuildingMonitor");
      if (cMyCiv == cCivDutch)
      {
         xsEnableRule("bankConstructionMonitor");
      }
      if (cMyCiv == cCivOttomans || cMyCiv == cCivDEItalians)
      {
         xsEnableRule("churchConstructionMonitor");
      }
      xsEnableRule("nativeEmbassyConstructionMonitor");
      if (xsIsRuleEnabled("militaryMaintainMonitor") == false)
      {
         xsEnableRule("militaryMaintainMonitor");
         militaryMaintainMonitor(); // Call instantly to get started.
      }
      if (cMyCiv == cCivDEHausa)
      {
         xsEnableRule("maigadiMaintainMonitor");
      }
      xsEnableRule("nativeMaintainMonitor");
      if (xsIsRuleEnabled("artilleryMaintainMonitor") == false)
      {
         xsEnableRule("artilleryMaintainMonitor");
         artilleryMaintainMonitor(); // Call instantly to get started.
      }
      xsEnableRule("navyManager");
      xsEnableRule("repairNavyManager");
      xsEnableRule("AotWTechsMonitor");
    
      if ((cDifficultyCurrent == cDifficultyEasy) &&
         (gDelayAttacks == true))
      {
         debugMilitaryAttacking("Starting delayed attacks instead.");
         xsEnableRule("delayAttackMonitor"); // Wait until I am attacked or we've reached Age4, then let slip the hounds of war.
      }
      else if (cDifficultyCurrent != cDifficultySandbox) // We never attack on Easy.
      {
         xsEnableRule("mostHatedEnemy");
         mostHatedEnemy(); // Instantly get a target so our managers have something to work with.
         debugMilitaryAttacking("Enabling attack manager.");
         xsEnableRule("attackManager");
         if (gNavyMap == true)
         {
            xsEnableRule("waterAttackManager");
         }
      }
   
      xsEnableRule("allyDefendMonitor");
      
      if (gNavyMap == true)
      {
         xsEnableRule("waterDefend");
      }
      
      if (gIslandMap == true && gSPC == false)
      {
         xsEnableRule("transportMonitor");
      }

      if (civIsEuropean() == true)
      {
         xsEnableRule("ransomExplorer");
      }
      
      if (civIsNative() == true)
      {
         if (cMyCiv != cCivXPSioux)
         {
            xsEnableRule("useWarParties");
         }
         else if (cDifficultyCurrent >= cDifficultyModerate)
         {
            xsEnableRule("useWarPartiesLakota");
         }
      }
      
      if (gNumberTradeRoutes > 0)
      {
         xsEnableRule("tradeRouteUpgradeMonitor");
         xsEnableRule("tradeRouteTacticMonitor");
      }
      
      if ((cMyCiv == cCivXPAztec) && (cDifficultyCurrent >= cDifficultyEasy))
      {
         xsEnableRule("bigButtonAztecMonitor");
      }
      
      if ((cMyCiv == cCivXPSioux) && (cDifficultyCurrent >= cDifficultyEasy))
      {
         xsEnableRule("bigButtonLakotaMonitor");
      }
      
      if ((cMyCiv == cCivXPIroquois) && (cDifficultyCurrent >= cDifficultyEasy))
      {
         xsEnableRule("bigButtonHaudenosauneeMonitor");
      }
      
      xsEnableRule("settlerUpgradeMonitor");
      
      // African age ups.
      if (civIsAfrican() == true)
      {
         if (cMyCiv == cCivDEEthiopians)
         {
            xsEnableRule("mountainMonasteryConstructionMonitor");
            xsEnableRule("abunMaintainMonitor");
         }
         else if (cMyCiv == cCivDEHausa)
         {
            xsEnableRule("universityConstructionMonitor");
         }
         xsEnableRule("palaceConstructionMonitor");
         xsEnableRule("livestockMarketConstructionMonitor");
         xsEnableRule("allianceUpgradeMonitor");
         updateChosenAfricanAlliances();
         xsSetRuleMinInterval("herdMonitor", 20); // Restore the interval.
         xsSetRuleMinInterval("econUpgradeMonitor", 30); // Restore the interval.
      }
      
      // Allow Abuns to gather from Mountain Monasteries.
      if (cMyCiv == cCivDEEthiopians)
      {
         aiAddGathererType(cUnitTypedeAbun);
      }
      
      if (gLastAttackMissionTime < 0)
      {
         // Pretend they all fired 3 minutes ago, even if that's a negative number.
         gLastAttackMissionTime = xsGetTime() - 180000;
      }
      if (gLastDefendMissionTime < 0)
      {
         // Actually, start defense ratings at 100% charge, i.e. 5 minutes since last one.
         gLastDefendMissionTime = xsGetTime() - 300000;
      }
      
      updateResourceDistribution(true);
      
      xsEnableRule("towerManager");
      if (cMyCiv == cCivDEDanish)
      {
         xsEnableRule("roundChurchConstructionMonitor");
      }

      if ((gIslandMap == true) && (gSPC == false))
      {
         xsEnableRule("islandExploreMonitor");
      }
      // These civs scout with dedicated scouts.
      if (cMyCiv != cCivDutch && civIsNative() == false)
      {
         xsEnableRule("exploreMonitor");
         exploreMonitor();
      }
      if (cMyCiv == cCivDEInca)
      {
         xsEnableRule("chasquiMonitor");
      }
      if (civIsNative() == true)
      {
         xsEnableRule("nativeScoutMonitor");
      }

      if (cMyCiv == cCivDEDanish)
      {
         xsEnableRule("customsHouseUpgradeMonitor");
         xsEnableRule("customsHouseConstructionMonitor");
      }
      if (cMyCiv == cCivDEPolish)
      {
         xsEnableRule("folwarkConstructionMonitor");
         xsEnableRule("sejmConstructionMonitor");
         xsEnableRule("sejmTacticMonitor");
      }
      
      xsEnableRule("rescueExplorer");
      xsEnableRule("settlerUpgradeMonitor");
      xsEnableRule("healerMonitor");
      
      if (cRandomMapName == "euitalianwars")
      {
         xsEnableRule("cityStateMonitor");
         xsEnableRule("cityTowerUpgradeMonitor");
      }
      else if (cRandomMapName == "eudeluge")
      {
         xsEnableRule("delugeTowerMonitor");
      }
      else if (cRandomMapName == "eugreatturkishwar")
      {
         xsEnableRule("turkishWarDistrictMonitor");
      }
      
      xsDisableRule("age2Monitor");
      debugCore("*** End of age2Monitor rule");
      debugCore("");

      xsEnableRule("age3Monitor");
      age3Monitor(); // Check if we're already in a later age instantly.
   }
}

//==============================================================================
// forceAge2Monitor
// Force an instant run of age2Monitor to check for higher starting ages.
//==============================================================================
void forceAge2Monitor()
{
   age2Monitor();
}

//==============================================================================
// regicideMonitor
//==============================================================================
rule regicideMonitor
inactive
minInterval 10
{
   debugCore("--- Running rule regicideMonitor ---");

   int kingID = getUnit(cUnitTypedeRegent);
   int puid = cUnitTypedeRegent;
   if (kingID == -1)
   {
      kingID = getUnit(cUnitTypedeSPCHMLord);
      puid = cUnitTypedeSPCHMLord;
      if (kingID == -1)
      {
         aiEchoWarning("We can't find our king but also haven't lost yet???");
         return;
      }
   }

   static int hidingBuildingID = -1;
   if (hidingBuildingID != -1 && kbUnitGetPlayerID(hidingBuildingID) == -1)
   {
      hidingBuildingID = -1;
      debugCore("The building we were hiding our King next to has died.");
   }
   if (hidingBuildingID == -1)
   {
      hidingBuildingID = getUnit(cUnitTypeAbstractFindFort);
      if (hidingBuildingID == -1)
      {
         hidingBuildingID = getUnit(cUnitTypeAgeUpBuilding);
         if (hidingBuildingID == -1)
         {
            debugCore("We couldn't find a building for our King to stand next to, panic!");
            return;
         }
      }
   }

   int planID = kbUnitGetPlanID(kingID);
   if (aiPlanGetIsIDValid(planID) == false || aiPlanGetType(planID) != cPlanReserve)
   {
      planID = aiPlanCreate("King control plan", cPlanReserve);
      aiPlanSetDesiredPriority(planID, 100);
      aiPlanAddUnitType(planID, puid, 1, 1, 1);
      aiPlanAddUnit(planID, kingID);
   }

   vector positionToGoTo = kbUnitGetPosition(hidingBuildingID);
   vector kingPosition = kbUnitGetPosition(kingID);
   if (distance(positionToGoTo, kingPosition) > 25.0)
   {
      aiTaskUnitMove(kingID, positionToGoTo);
   }
}

/* Old regicide
//==============================================================================
// regicideMonitor
// Pop the regent in the castle.
//==============================================================================
rule regicideMonitor
inactive
minInterval 10
{
   // If the castle is up, put the guy in it
   
   if (kbUnitCount(cMyID, cUnitTypeypCastleRegicide, cUnitStateAlive) > 0)
   {
      // Gotta find the castle.
      static int castleQueryID = -1;
      // If we don't have the query yet, create one.
      if (castleQueryID < 0)
      {
         castleQueryID = kbUnitQueryCreate("castleGetUnitQuery");
         kbUnitQuerySetIgnoreKnockedOutUnits(castleQueryID, true);
      }
      // Define a query to get all matching units.
      if (castleQueryID != -1)
      {
         kbUnitQuerySetPlayerRelation(castleQueryID, -1);
         kbUnitQuerySetPlayerID(castleQueryID, cMyID);
         kbUnitQuerySetUnitType(castleQueryID, cUnitTypeypCastleRegicide);
         kbUnitQuerySetState(castleQueryID, cUnitStateAlive);
      }
      else
      {
         return;
      }
      
      // Gotta find the regent.
      static int regentQueryID = -1;
      if (regentQueryID < 0) // First run.
      {
         regentQueryID = kbUnitQueryCreate("regentGetUnitQuery");
         kbUnitQuerySetIgnoreKnockedOutUnits(regentQueryID, true);
      }
      // Define a query to get all matching units.
      if (regentQueryID != -1)
      {
         kbUnitQuerySetPlayerRelation(regentQueryID, -1);
         kbUnitQuerySetPlayerID(regentQueryID, cMyID);
         kbUnitQuerySetUnitType(regentQueryID, cUnitTypeypDaimyoRegicide);
         kbUnitQuerySetState(regentQueryID, cUnitStateAlive);
      }
      else
      {
         return;
      }
      
      kbUnitQueryResetResults(castleQueryID);
      kbUnitQueryResetResults(regentQueryID);
      
      kbUnitQueryExecute(castleQueryID);
      kbUnitQueryExecute(regentQueryID);
      
      aiTaskUnitWork(kbUnitQueryGetResult(regentQueryID, 0), kbUnitQueryGetResult(castleQueryID, 0));
   }
   else
   {
      xsDisableRule("regicideMonitor");
   }
}
*/