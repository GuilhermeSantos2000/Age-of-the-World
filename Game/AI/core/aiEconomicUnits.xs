//==============================================================================
/* aiEconomicUnits.xs

   This file is intended for economic unit related stuffs.

*/
//==============================================================================


//==============================================================================
// updateSettlerCounts
// Set the Settler maintain plan using the gTargetSettlerCounts array.
//==============================================================================
void updateSettlerCounts()
{
   int age = kbGetAge();
   
   // Go through all ages later than we are currently at, update our settler count to that age if the first player is already 5 minutes in.
   for (i = age + 1; i <= cAge5; i++)
   {
      if (xsArrayGetInt(gFirstAgeTime, i) + 5 * 60 * 1000 >= xsGetTime())
      {
         break;
      }
      age += 1;
      debugEconomicUnits("Updating settler count to limit at age " + age + " because we are behind for too long");
   }
   
   bool autoSpawningSettlers = ((cMyCiv == cCivOttomans) && (gRevolutionType == 0)) ||
      (kbTechGetStatus(cTechDEHCFedGoldRush) == cTechStatusActive);
   int wantedSettlersThisAge = xsArrayGetInt(gTargetSettlerCounts, age);
   
   // If we're capped at the current age train our full complement of Settlers.
   // This is only here for if cvMaxAge is set to the Commerce Age basically.
   if (age == cvMaxAge)
   {
      wantedSettlersThisAge = xsArrayGetInt(gTargetSettlerCounts, cAge5);
   }

   if (cvMaxCivPop != -1)
   {
      debugEconomicUnits("We have a cvMaxCivPop of " + cvMaxCivPop + ", maybe we need to lower our Settler amount because of it.");
      if (cvMaxCivPop < wantedSettlersThisAge)
      {
         debugEconomicUnits("Limiting wanted Settlers this age because of cvMaxCivPop.");
         wantedSettlersThisAge = cvMaxCivPop;
      }
   }
   
   if (autoSpawningSettlers == true)
   {
      debugEconomicUnits("Economy" + kbGetProtoUnitName(gEconUnit) + "Maintain plan is set to 0 since we're automatically spawning");
      debugEconomicUnits("We will stop spawning at " + wantedSettlersThisAge + " " + kbGetProtoUnitName(gEconUnit));
      // We need to null out the settler maintain plan for auto spawning civs.
      aiPlanSetVariableInt(gSettlerMaintainPlan, cTrainPlanNumberToMaintain, 0, 0);
   }
   else
   {
      debugEconomicUnits("Adjusting Economy" + kbGetProtoUnitName(gEconUnit) + "Maintain plan to: " +
         wantedSettlersThisAge + " " + kbGetProtoUnitName(gEconUnit));
      aiPlanSetVariableInt(gSettlerMaintainPlan, cTrainPlanNumberToMaintain, 0, wantedSettlersThisAge);
   }
   aiSetEconomyPop(wantedSettlersThisAge);
   
   if (kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) >= (wantedSettlersThisAge * 0.8))
   {
      aiPlanSetDesiredResourcePriority(gSettlerMaintainPlan, 50);
   }
   else
   {
      aiPlanSetDesiredResourcePriority(gSettlerMaintainPlan, 70);
   }
}

//==============================================================================
// setMilPopLimit
// Calculates how many military population we want in the current age.
//==============================================================================
void setMilPopLimit(int age1Limit = 10, int age2Limit = 30, int age3Limit = 80,
   int age4Limit = 120, int age5Limit = 130)
{
   if (cvMaxArmyPop > -1)
   {
      aiSetMilitaryPop(cvMaxArmyPop);
      debugEconomicUnits("CV override decided that: " + cvMaxArmyPop + " should be our military population for now.");
      return;
   }

   // We start making army in treaty 10 minutes before the treaty ends.
   if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      aiSetMilitaryPop(0);
      debugEconomicUnits("Treaty is not yet 10 minutes away from being over so our military population is set to 0.");
      return;
   }

   if (gExcessResources == true)
   {
      debugEconomicUnits("We have excess resources, we unlock our military population now to reach gMaxPop.");
      int newMaxMilitaryPop = gMaxPop - (aiGetEconomyPop() - aiGetAvailableEconomyPop());
      debugEconomicUnits("We've used gMaxPop and current economy pop to decide that: " + newMaxMilitaryPop +
         " should be our military population for now.");
      aiSetMilitaryPop(newMaxMilitaryPop);
      return;
   }
   
   int militaryPopLimit = -1;
   int age = kbGetAge();
   if (age == cvMaxAge)
   {
      age = cAge5; // If we're at the highest allowed age, go for our full mil pop.
   }               // This is done so if we're capped at an age we can at least go full out.
      switch (age)
   {
      case cAge1:
      {
         militaryPopLimit = age1Limit;
         break;
      }
      case cAge2:
      {
         militaryPopLimit = age2Limit;
         break;
      }
      case cAge3:
      {
         militaryPopLimit = age3Limit;
         break;
      }
      case cAge4:
      {
         militaryPopLimit = age4Limit;
         break;
      }
      case cAge5:
      {
         militaryPopLimit = age5Limit;
         break;
      }
   }
   
   debugEconomicUnits("Default logic has decided that: " + militaryPopLimit + " should be our military population for now.");
   aiSetMilitaryPop(militaryPopLimit);
}

//==============================================================================
// popManager
// Set population limits based on age, difficulty and control variable settings.
//==============================================================================
void popManager(bool revoltedMilitary = false, bool revoltedEconomic = false)
{
   int age = kbGetAge();
   int maxMil = -1;
   
   debugEconomicUnits("gMaxPop: " + gMaxPop);
   // Easy, Typically 20 econ, 20 mil
   // Standard, Typically 35 econ, 35 mil.
   // Moderate, Typically 60 econ, 60 mil.
   // Hard / Hardest / Extreme Typically 99 econ, 101 mil.
   if (revoltedMilitary == true)
   {
      maxMil = gMaxPop;
      debugEconomicUnits("We've revolted with a military revolt, use our full gMaxPop for military now");
   }
   else if (revoltedEconomic == true)
   { // We assume that all revolts are done in Industrial so we take cAge5.
     // If we let MX revolt we need to look at this again.
      maxMil = gMaxPop - xsArrayGetInt(gTargetSettlerCounts, cAge5);
      debugEconomicUnits("We've revolted with an Economic revolt, using gTargetSettlerCounts cAge5 to determine our maxMil: " +
         xsArrayGetInt(gTargetSettlerCounts, cAge5));
   }
   else if (age == cvMaxAge)
   { // Make sure everybody gets their full military potential in the last age using their real wanted Settler counts.
         maxMil = gMaxPop - xsArrayGetInt(gTargetSettlerCounts, cAge5);
      debugEconomicUnits("We're in the maximum age, using gTargetSettlerCounts cAge5 to determine our maxMil: " +
         xsArrayGetInt(gTargetSettlerCounts, cAge5));
   }
   else
   {
      maxMil = gMaxPop - xsArrayGetInt(gTargetSettlerCountsDefault, age);
      debugEconomicUnits("We're not in the maximum age, using gTargetSettlerCountsDefault at index 'current age' to determine " +
         "our maxMil: " + xsArrayGetInt(gTargetSettlerCountsDefault, age));
   }
   
   debugEconomicUnits("Maximum potential Military: " + maxMil + ", this may be reduced because of Age restrictions");
   
   // Limit the amount of military units we train if we haven't reached the minimum age we want.
   // If the max age was set below Industrial the function setMilPopLimit will take care of it and assign us the our full
   // military potential anyway.
   if (btRushBoom <= -0.5) // Fast Industrial which means lower army pop in Commerce / Fortress.
   {
      setMilPopLimit(maxMil / 6, maxMil / 6, maxMil / 6, maxMil, maxMil);
   }
   else if (btRushBoom < 0.0) // Fast Fortress which means lower army pop in Commerce.
   {
      setMilPopLimit(maxMil / 6, maxMil / 6, maxMil / 2, maxMil, maxMil);
   }
   else // Stay longer in Commerce so higher army pop there.
   {
      setMilPopLimit(maxMil / 6, maxMil / 2, maxMil / 2, maxMil, maxMil);
   }
   
   gGoodArmyPop = aiGetMilitaryPop() / 3; // Used inside of the defense reflex system.
}

//==============================================================================
// updateSettlersAndPopManager
// Something happened in the game that forces us to update our Settler logic, like age ups.
// In this func we analyse the state of the game and based on that decide how to update everything.
//==============================================================================
void updateSettlersAndPopManager()
{
   // Handle the revolutions first then regular play.
   if ((gRevolutionType & cRevolutionMilitary) != 0)
   {
      // Tell the pop manager we don't need Settlers anymore and go full military.
      // Our Settler maintain plan is already nulled out at this point.
      popManager(true); 
      return;
   }
   else if ((gRevolutionType & cRevolutionEconomic) != 0)
   {
      popManager(false, true); 
      return;
   }
   
   // On easy we never increase the amount of Settlers we want so don't need to update it either.
   if (cDifficultyCurrent != cDifficultySandbox)
   {
      updateSettlerCounts();
   }
   popManager();
}

//==============================================================================
// updateSettlersRepeat
//==============================================================================
rule updateSettlersRepeat
inactive
group tcComplete
minInterval 30
{
   updateSettlersAndPopManager();
}

//==============================================================================
// toggleSpawning
// Used in toggleAutomaticSettlerSpawning to actually toggle the spawning.
//==============================================================================
void toggleSpawning(bool shouldSpawn = false)
{
   int queryID = createSimpleUnitQuery(cUnitTypeAgeUpBuilding);
   int numberResults = kbUnitQueryExecute(queryID);
   int townCenterID = -1;
   int numActions = -1;
   if (numberResults < 0)
   {
      return;
   }
   
   for (i = 0; < numberResults)
   {
      townCenterID = kbUnitQueryGetResult(queryID, i);
      numActions = kbUnitGetNumberActions(townCenterID);
      for (j = 0; < numActions)
      {
         if (kbUnitGetActionTypeByIndex(townCenterID, j) == cActionTypeMaintain)
         {
            if (kbUnitGetActionPausedByIndex(townCenterID, j) == true) // Paused.
            {
               // We want to spawn and this Town Center is not spawning so toggle it.
               if (shouldSpawn == true)
               {
                  aiTaskUnitCancel(townCenterID, kbUnitGetActionIDByIndex(townCenterID, j));
               }
            }
            else // Unpaused.
            {
               if (shouldSpawn == false)
               {
                  // We don't want to spawn and this Town Center is spawning so toggle it.
                  aiTaskUnitCancel(townCenterID, kbUnitGetActionIDByIndex(townCenterID, j));
               }
            }
         }
      }
   }
}

//==============================================================================
/* toggleAutomaticSettlerSpawning
   The mechanic where Town Centers automatically spawn Settlers completely ignores aiSetEconomyPop().
   Thus Ottomans and USA with Gold Rush card completely ignore the Settler limits sets for them and just keep spawning.
   This rule keeps checking if we're at our maximum allowed Settlers and
   depending on the result turns the spawning off / on.
*/
//==============================================================================
rule toggleAutomaticSettlerSpawning
inactive
minInterval 30
{
   debugEconomicUnits("--- Running rule toggleAutomaticSettlerSpawning ---");
   int wantedExtraSettlers = getSettlerShortfall();
   // We want more economic units than we have now, turn spawning on.
   if (wantedExtraSettlers > 0)
   {
      debugEconomicUnits("We want more economic units than we have, turn spawning on");
      toggleSpawning(true);
   }
   // We want as much or less economic units than we have now, turn spawning off.
   else if (wantedExtraSettlers <= 0)
   {
      debugEconomicUnits("We want as much or less economic units than we have, turn spawning off");
      toggleSpawning(false);
   }
}

//==============================================================================
// maintainCreeCoureurs
//==============================================================================
rule maintainCreeCoureurs
inactive
minInterval 30
{
   debugEconomicUnits("--- Running rule maintainCreeCoureurs ---");
   static int creePlan = -1;

   // Check build limit.
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypeCoureurCree);
   
   if (checkAliveSuitableTradingPost(cCivCree) < 1)
   {
      buildLimit = 0;
   }
   
   debugEconomicUnits("Setting wanted num Cree Coureur to: " + buildLimit + ".");
   if (aiPlanGetIsIDValid(creePlan) == false)
   {
      creePlan = createSimpleMaintainPlan(cUnitTypeCoureurCree, buildLimit, true, kbBaseGetMainID(cMyID), 1);
   }
   aiPlanSetVariableInt(creePlan, cTrainPlanNumberToMaintain, 0, buildLimit);
}

//==============================================================================
// maintainBerberNomads
//==============================================================================
rule maintainBerberNomads
inactive
minInterval 30
{
   debugEconomicUnits("--- Running rule maintainBerberNomads ---");
   static int nomadPlan = -1;
   int buildLimit = 0;
   
   // Berber Nomads are bad at anything but natural resources, so don't bother with them if we've ran out of those.
   if ((gTimeForPlantations == true) && (gTimeToFarm == true))
   {
      if (nomadPlan > 0)
      {
         aiPlanDestroy(nomadPlan);
      }
      debugEconomicUnits("Disabling rule because we've already started farming/estates.");
      xsDisableRule("maintainBerberNomads");
      return;
   }
   
   // Check build limit.
   buildLimit = kbGetBuildLimit(cMyID, cUnitTypedeNatNomad);
   
   if (checkAliveSuitableTradingPost(cCivBerbers) < 1 &&
       (kbTechGetStatus(cTechDEAllegianceBerberUnlockShadow) != cTechStatusActive))
   {
      buildLimit = 0;
   }
   
   debugEconomicUnits("Setting wanted num Berber Nomads to: " + buildLimit + ".");
   if (aiPlanGetIsIDValid(nomadPlan) == false)
   {
      nomadPlan = createSimpleMaintainPlan(cUnitTypedeNatNomad, buildLimit, true, kbBaseGetMainID(cMyID), 1);
   }
   aiPlanSetVariableInt(nomadPlan, cTrainPlanNumberToMaintain, 0, buildLimit);
}

//==============================================================================
// danceMonitor
// Manage the number of natives dancing, and the 'tactic' they're dancing for.
//==============================================================================
rule danceMonitor
inactive
minInterval 20
{
   debugEconomicUnits("--- Running rule danceMonitor ---");

   static int strongWarriorPUID = -1;
   static int danceTactics = -1;
   int time = xsGetTime();
   int age = kbGetAge();
   
   if (danceTactics < 0) // First run.
   {
      // Setup dance tactics we want to use.
      switch (cMyCiv)
      {
	     case cCivFinnish:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            xsArraySetInt(danceTactics, 0, cTacticSamiVillagerDance);
            xsArraySetInt(danceTactics, 1, cTacticSamiReindeerDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticHealingDance);
            break;
         }
		 case cCivPirates:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticPirateChartographyMaps);
            xsArraySetInt(danceTactics, 1, cTacticPirateCitrusFruit);
            xsArraySetInt(danceTactics, 2, cTacticPirateSpawnMedics);
			
            xsArraySetInt(danceTactics, 3, cTacticPirateFasterMilitaryTrain);			
            xsArraySetInt(danceTactics, 4, cTacticPirateSpawnPrivateers);
            xsArraySetInt(danceTactics, 5, cTacticPirateGoldTrickle);
			xsArraySetInt(danceTactics, 6, cTacticPirateDamageIncrease);
			xsArraySetInt(danceTactics, 7, cTacticPirateGatherRateBonus);
            break;
         }
		 case cCivJesuits:
         {
            danceTactics = xsArrayCreateInt(6, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticWarDance);
            xsArraySetInt(danceTactics, 3, cTacticHealingDance);
   
            xsArraySetInt(danceTactics, 4, cTacticJesuitGoldDance);
            xsArraySetInt(danceTactics, 5, cTacticJesuitExplorerDance);
            break;
         }
         case cCivCaribsMain:
         {
            danceTactics = xsArrayCreateInt(9, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticHolyDanceRainforest);
            xsArraySetInt(danceTactics, 6, cTacticWaterDance);
			xsArraySetInt(danceTactics, 7, cTacticCaribSpeedDance);
			xsArraySetInt(danceTactics, 8, cTacticWarChiefDanceCarib);
            break;
         }
         case cCivMayans:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticMayanFortitudeDance);
			xsArraySetInt(danceTactics, 6, cTacticCityDance);
			xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceMayan);
            break;
         }
         case cCivCherokeeMain:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHolyDance);
            xsArraySetInt(danceTactics, 5, cTacticHealingDance);
            xsArraySetInt(danceTactics, 6, cTacticCherokeeFoodDance);
            xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceCherokee);
            break;
         }
         case cCivTupiMain:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticHolyDanceRainforest);
            xsArraySetInt(danceTactics, 6, cTacticTupiTreeDance);
			xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceTupi);
            break;
         }
         case cCivInuitsMain:
         {
            danceTactics = xsArrayCreateInt(7, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticInuitFishCratesDance);
			xsArraySetInt(danceTactics, 6, cTacticWarChiefDanceInuit);
            break;
         }
		 case cCivCharrua:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticHolyDanceLatin);
			xsArraySetInt(danceTactics, 6, cTacticCharruaHuntableDance);
			xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceCharrua);
            break;
         }
		 case cCivCalusa:
         {
            danceTactics = xsArrayCreateInt(8, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticCalusaShellShamanDance);
			xsArraySetInt(danceTactics, 6, cTacticCalusaFishingShipDamageDance);
			xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceCalusa);
            break;
         }
		 case cCivMuisca:
         {
            danceTactics = xsArrayCreateInt(9, -1, "Dance tactics");
   
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticFertilityDance);
            xsArraySetInt(danceTactics, 1, cTacticGiftDance);
            xsArraySetInt(danceTactics, 2, cTacticAlarmDance);
            xsArraySetInt(danceTactics, 3, cTacticWarDance);
   
            xsArraySetInt(danceTactics, 4, cTacticHealingDance);
            xsArraySetInt(danceTactics, 5, cTacticHolyDanceMuisca);
			xsArraySetInt(danceTactics, 6, cTacticMuiscaTempleGuardDance);
			xsArraySetInt(danceTactics, 7, cTacticWarChiefDanceMuisca);
			xsArraySetInt(danceTactics, 8, cTacticMuiscaSunDance);
            break;
         }
         case cCivXPAztec:
         {
            danceTactics = xsArrayCreateInt(7, -1, "Dance tactics");
            
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticGiftDance); // Trickle XP.
            xsArraySetInt(danceTactics, 1, cTacticAlarmDance); // Spawn "minuteman".
            xsArraySetInt(danceTactics, 2, cTacticWarDance); // Damage increase.
            xsArraySetInt(danceTactics, 3, cTacticFertilityDance); // Speed up unit production.
            
            xsArraySetInt(danceTactics, 4, cTacticWarChiefDanceAztec); // Bring back warchief.
            xsArraySetInt(danceTactics, 5, cTacticHolyDanceAztec); // Spawn medicine man.
            xsArraySetInt(danceTactics, 6, cTacticGarlandWarDance); // Spawn skull knights.
            strongWarriorPUID = cUnitTypexpSkullKnight;
            // cTacticHealingDance -> heals all idle units.
            break;
         }
         case cCivXPIroquois:
         {
            danceTactics = xsArrayCreateInt(4, -1, "Dance tactics");
            
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticAlarmDance); // Spawn "minuteman".
            xsArraySetInt(danceTactics, 1, cTacticWarDance); // Damage increase.
            xsArraySetInt(danceTactics, 2, cTacticFertilityDance); // Speed up unit production.
            
            xsArraySetInt(danceTactics, 3, cTacticWarChiefDance); // Bring back warchief.
            // cTacticGiftDance -> Trickle XP.
            // cTacticEarthMotherDance -> increase pop.
            // cTacticFounderDance -> Spawn Travois.
            // cTacticHolyDance -> Spawn medicine man.
            break;
         }
         case cCivXPSioux:
         {
            danceTactics = xsArrayCreateInt(5, -1, "Dance tactics");
            
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticAlarmDance); // Spawn "minuteman".
            xsArraySetInt(danceTactics, 1, cTacticWarDance); // Damage increase.
            xsArraySetInt(danceTactics, 2, cTacticFertilityDance); // Speed up unit production.
            
            xsArraySetInt(danceTactics, 3, cTacticWarChiefDanceSioux); // Bring back warchief.
            xsArraySetInt(danceTactics, 4, cTacticWarDanceSong); // Spawns Tokala Soldiers.
            strongWarriorPUID = cUnitTypexpDogSoldier;
            // cTacticGiftDance -> Trickle XP.
            // cTacticFireDance -> increase unit damage vs buildings/ships.
            // cTacticHolyDanceLakota -> Spawn medicine man.
            break;
         }
         case cCivDEInca:
         {
            danceTactics = xsArrayCreateInt(6, -1, "Dance tactics");
            
            // Shared
            xsArraySetInt(danceTactics, 0, cTacticAlarmDance); // Spawn "minuteman".
            xsArraySetInt(danceTactics, 1, cTacticWarDance); // Damage increase.
            xsArraySetInt(danceTactics, 2, cTacticFertilityDance); // Speed up unit production.
            
            xsArraySetInt(danceTactics, 3, cTacticdeSupayWarDance); // Spawn Maceman.
            xsArraySetInt(danceTactics, 4, cTacticdeWarChiefDanceInca); // Bring back warchief.
            xsArraySetInt(danceTactics, 5, cTacticdeMoonDance); // Trickle wood.
            strongWarriorPUID = cUnitTypedeMaceman;
            // cTacticGiftDance -> Trickle XP.
            // cTacticdeHolyDanceInca -> Spawn Priestesses.
            break;
         }
      }
   }
   
   if (aiPlanGetIsIDValid(gNativeDancePlan) == false)
   {
      gNativeDancePlan = aiPlanCreate("Dancing", cPlanNativeResearch);
      aiPlanSetActive(gNativeDancePlan);
   }

   int communityPlazaID = getUnit(cUnitTypeCommunityPlaza);
   if (communityPlazaID == -1)
   {
      debugEconomicUnits("We have no Community Plaza alive, can't djens.");
      aiPlanDestroy(gNativeDancePlan);
      gNativeDancePlan = -1;
      return;
   }
   // Update this.
   aiPlanSetVariableInt(gNativeDancePlan, cNativeResearchPlanBuildingID, 0, communityPlazaID);

   int numMedicineManAztec = kbUnitCount(cMyID, cUnitTypexpMedicineManAztec, cUnitStateAlive);
   int numMedicineMan = kbUnitCount(cMyID, cUnitTypexpMedicineMan, cUnitStateAlive);
   int numPriestesses = kbUnitCount(cMyID, cUnitTypedePriestess, cUnitStateAlive);
   int numLlamas = kbUnitCount(cMyID, cUnitTypeLlama, cUnitStateAlive);
   int numJesuitPriests = kbUnitCount(cMyID, cUnitTypeJesuitPriest, cUnitStateAlive);
   int numInuitDogVillagers = kbUnitCount(cMyID, cUnitTypeInuitDogVillager, cUnitStateAlive);
   int numHerdableBisons = kbUnitCount(cMyID, cUnitTypeHerdableBison, cUnitStateAlive);
   int numSamiVillagers = kbUnitCount(cMyID, cUnitTypeSamiVillager, cUnitStateAlive);
   int numReindeerHerdables = kbUnitCount(cMyID, cUnitTypeReindeerHerdable, cUnitStateAlive);
   int numShellShamans = kbUnitCount(cMyID, cUnitTypeCalusaShellShaman, cUnitStateAlive);
   debugEconomicUnits("We have this amount of 'special' dancers -> numMedicineManAztec: " + numMedicineManAztec + ", numMedicineMan: " +
      numMedicineMan + ", numPriestesses: " + numPriestesses + ", numJesuitPriests: " + numJesuitPriests + ", numInuitDogVillagers: " + numInuitDogVillagers + ", numHerdableBisons: " + numHerdableBisons + ", numSamiVillagers: " + numSamiVillagers + ", numReindeerHerdables: " + numReindeerHerdables + ", numShellShamans: " + numShellShamans + ", numLlamas (only for Inca): " + numLlamas + ".");
   int limitMedicineManAztec = kbGetBuildLimit(cMyID, cUnitTypexpMedicineManAztec);
   
   const int maxDancers = 25;
   int totalBonusDancers = 0;
   int freeBonusDancers = maxDancers;
   int toAdd = 0;

   // Medicine man Aztec.
   toAdd = numMedicineManAztec;
   toAdd = minInteger(toAdd, freeBonusDancers);
   freeBonusDancers -= toAdd;
   // Always put max Medicine Man Aztec in the plan though, so when they're spawned they move instantly (we don't use them for anything else).
   aiPlanAddUnitType(gNativeDancePlan, cUnitTypexpMedicineManAztec, limitMedicineManAztec, limitMedicineManAztec, limitMedicineManAztec);

   // Medicine man.
   if (freeBonusDancers > 0)
   {
      toAdd = numMedicineMan;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypexpMedicineMan, toAdd, toAdd, toAdd);
   }

   // Priestesses.
   if (freeBonusDancers > 0)
   {
      toAdd = numPriestesses;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypedePriestess, toAdd, toAdd, toAdd);
   }
   
   // Llamas.
   if (freeBonusDancers > 0 && cMyCiv == cCivDEInca)
   {
      toAdd = numLlamas;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeLlama, toAdd, toAdd, toAdd);
   }
   
   // Jesuit Priests.
   if (freeBonusDancers > 0 && cMyCiv == cCivJesuits)
   {
      toAdd = numJesuitPriests;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeJesuitPriest, toAdd, toAdd, toAdd);
   }
   
   // Huskies.
   if (freeBonusDancers > 0 && cMyCiv == cCivInuitsMain)
   {
      toAdd = numInuitDogVillagers;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeInuitDogVillager, toAdd, toAdd, toAdd);
   }
   
   // Bisons.
   if (freeBonusDancers > 0 && cMyCiv == cCivCherokeeMain)
   {
      toAdd = numHerdableBisons;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeHerdableBison, toAdd, toAdd, toAdd);
   }
   
   // Sámi Villagers.
   if (freeBonusDancers > 0 && cMyCiv == cCivFinnish)
   {
      toAdd = numSamiVillagers;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeSamiVillager, toAdd, toAdd, toAdd);	  
   }
   
   // Reindeers.
   if (freeBonusDancers > 0 && cMyCiv == cCivFinnish)
   {
      toAdd = numReindeerHerdables;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeReindeerHerdable, toAdd, toAdd, toAdd);
   }
   
   // Shell Shamans.
   if (freeBonusDancers > 0 && cMyCiv == cCivCalusa)
   {
      toAdd = numShellShamans;
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, cUnitTypeCalusaShellShaman, toAdd, toAdd, toAdd);
   }

   float maxEcoPop = aiGetEconomyPop();
   if (freeBonusDancers > 0 && maxEcoPop > 0.0 && age >= cAge3)
   {
      float currentEcoPop = aiGetCurrentEconomyPop();
      int numPer10 = 1;
      if (currentEcoPop / maxEcoPop > 0.5)
      {
         debugEconomicUnits("Our economy is strong, we can dance with 2 per 10 villagers now.");
         numPer10 = 2;
      }
      else
      {
         debugEconomicUnits("Our economy isn't strong, we keep dancing with 1 per 10 villagers.");
      }
      toAdd = (kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) / 10) * numPer10;
      // Before we can spawn the sick dudes in Industrial we shouldn't put too much of our eco on this.
      if (age <= cAge3)
      {
         // Already got our Warrior Priests helping.
         if (cMyCiv == cCivFinnish  || cMyCiv == cCivJesuits)
         {
            toAdd = minInteger(toAdd, 0);
         }
         if (cMyCiv == cCivXPAztec)
         {
            toAdd = minInteger(toAdd, 4);
         }
         else
         {
            toAdd = minInteger(toAdd, 6);
         }
      }
      debugEconomicUnits("We're going to dance with " + toAdd + " villagers, if it fits with the 25 max that is.");
      toAdd = minInteger(toAdd, freeBonusDancers);
      freeBonusDancers -= toAdd;
      aiPlanAddUnitType(gNativeDancePlan, gEconUnit, toAdd, toAdd, toAdd);
   }
   
   int numDanceTactics = xsArrayGetSize(danceTactics);
   int tacticID = -1;
   int tacticPriority = 0;
   int bestTacticID = -1;
   int bestTacticPriority = 0;
   int maxMilitaryPop = 0;
   bool warriorLimitReached = kbUnitCount(cMyID, cUnitTypexpWarrior, cUnitStateAlive) >=
      kbGetBuildLimit(cMyID, cUnitTypexpWarrior);
   string tacticName = "Invalid";
   
   // Go through all tactics and find the best one.
   for (i = 0; < numDanceTactics)
   {
      tacticID = xsArrayGetInt(danceTactics, i);
      tacticPriority = 0;
      
      switch (tacticID)
      {
         case cTacticGiftDance:
         {
            if (age == cAge1)
            {
               tacticPriority = 100;
            }
            tacticName = "Trickle XP";
            break;
         }
         case cTacticAlarmDance:
         {
            if (gDefensivelyOverrun == true && warriorLimitReached == false && age >= cAge2)
            {
               tacticPriority = 90;
            }
            tacticName = "Minuteman";
            break;
         }
         case cTacticWarChiefDance:
         case cTacticWarChiefDanceAztec:
         case cTacticWarChiefDanceSioux:
         case cTacticdeWarChiefDanceInca:
         {
            if (aiGetFallenExplorerID() >= 0)
            {
               tacticPriority = 80;
            }
            tacticName = "Warchief Revive";
            break;
         }
         case cTacticHolyDanceAztec: // Spawn warrior priests.
         {
            if (age >= cAge2 && kbUnitCount(cMyID, cUnitTypexpMedicineManAztec, cUnitStateAlive) <
                kbGetBuildLimit(cMyID, cUnitTypexpMedicineManAztec))
            {
               tacticPriority = 75;
            }
            tacticName = "Spawn Aztec Warrior Priests";
            break;
         }
         case cTacticdeMoonDance:
         {
            // When we run out of wood.
            if (((gDepletedResources & (1 << cResourceWood)) != 0) && xsArrayGetFloat(gResourceNeeds, cResourceWood) > 0.0)
            {
               tacticPriority = 70;
            }
            tacticName = "Trickle wood";
            break;
         }
         case cTacticGarlandWarDance:
         case cTacticWarDanceSong:
         case cTacticdeSupayWarDance:
         case cTacticMuiscaTempleGuardDance:
         {
            if (age >= cAge4 && aiGetAvailableMilitaryPop() > 10)
            {
               tacticPriority = 60;
            }
            tacticName = "Spawn strong dudes";
            break;
         }
         case cTacticWarDance:
         {
            // If we have no need anymore for faster production we increase our damage as a fallback.
            if (aiGetAvailableMilitaryPop() < 10 && aiGetAvailableEconomyPop() < 10)
            {
               tacticPriority = 55;
            }
            tacticName = "Increase damage";
            break;
         }
		  case cTacticSamiVillagerDance: // Spawn Sámi Villagers.
		  {
			 if (kbUnitCount(cMyID, cUnitTypeSamiVillager, cUnitStateAlive) < 10)
				{
				tacticPriority = 100;
				}
			 else
				{
				tacticPriority = 0;
				}		 
			 break;
		  }
         case cTacticFertilityDance:
         {
            // This will be our default one if all the others don't qualify.
            tacticPriority = 50;
            tacticName = "Increase production speed";
            break;
         }
         case cTacticJesuitGoldDance:
         {
            // When we run out of coin.
            if (xsArrayGetFloat(gResourceNeeds, cResourceGold) > 0.0)
            {
               tacticPriority = 70;
            }
            tacticName = "Trickle coin";
            break;
         }
         case cTacticMuiscaSunDance:
         {
            // When we run out of coin.
            if (xsArrayGetFloat(gResourceNeeds, cResourceGold) > 0.0)
            {
               tacticPriority = 70;
            }
            tacticName = "Trickle coin";
            break;
         }
      }
      
      debugEconomicUnits("Tactic: " + tacticName + " gets a priority of " + tacticPriority + ".");
      if (bestTacticPriority < tacticPriority)
      {
         bestTacticID = tacticID;
         bestTacticPriority = tacticPriority;
      }
   }
   
   aiPlanSetVariableInt(gNativeDancePlan, cNativeResearchPlanTacticID, 0, bestTacticID);
}
