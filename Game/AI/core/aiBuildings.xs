//==============================================================================
/* aiBuildings.xs

   This file is intended for any base building logic, including choosing
   appropriate builders(wagons) for construction.

*/
//==============================================================================

//==============================================================================
// House monitor
// Build extra houses if we need them.
//==============================================================================
rule houseMonitor
inactive
minInterval 3
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule houseMonitor ---");
   if (needMoreHouses() == false)
   {
      debugBuildings("We don't need more Houses right now.");
      return;
   }
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   
   int buildPlanID = -1;
   
   if ((cMyCiv != cCivChinese) && (cMyCiv != cCivSPCChinese))
   {
      if (kbGetBuildLimit(cMyID, gHouseUnit) <= kbUnitCount(cMyID, gHouseUnit, cUnitStateABQ) +
         aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gHouseUnit, true))
      {
         debugBuildings("We're at our House BL.");
         return; // We're at our limit we can't build more.
      }
      
      buildPlanID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gHouseUnit);
      if (buildPlanID < 0)
      {
         buildPlanID = createSimpleBuildPlan(gHouseUnit, 1, 95, true, cEconomyEscrowID, mainBaseID, 1);
         aiPlanSetDesiredResourcePriority(buildPlanID, 65);
      }
      else
      {
         debugBuildings("We're already building a House.");
      }
   }
   else // We're Chinese and we must get some population upgrades which become the best choice after we have 4 Villages.
   {
      int villageCount = kbUnitCount(cMyID, cUnitTypeypVillage, cUnitStateAlive);
      int upgradePlanID = -1;
      buildPlanID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gHouseUnit);
      
      if (villageCount < 4)
      {
         if (buildPlanID < 0)
         {
            buildPlanID = createSimpleBuildPlan(gHouseUnit, 1, 95, true, cEconomyEscrowID, mainBaseID, 1);
            aiPlanSetDesiredResourcePriority(buildPlanID, 65);
         }
         else
         {
            debugBuildings("We're already building a House.");
         }
      }
      else if (((researchSimpleTech(cTechypVillagePopCapIncrease, cUnitTypeypVillage, -1, 65) == true) &&
         (researchSimpleTech(cTechypVillagePopCapIncrease2, cUnitTypeypVillage, -1, 65) == true) &&
         (researchSimpleTech(cTechypVillagePopCapIncrease3, cUnitTypeypVillage, -1, 65) == true) &&
         (researchSimpleTech(cTechypVillagePopCapIncrease4, cUnitTypeypVillage, -1, 65) == true)) == false)
      {
         debugBuildings("We're researching Village pop cap increasing upgrades instead of building Villages.");
         return;
      }
      else // We have 4 or more Villages.
      {
         if (kbGetBuildLimit(cMyID, gHouseUnit) <= kbUnitCount(cMyID, gHouseUnit, cUnitStateABQ) +
            aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gHouseUnit, true))
         {
            debugBuildings("We're at our Villages BL.");
            return; // We're at our limit so we can't build more.
         }
         if (buildPlanID < 0)
         {
            buildPlanID = createSimpleBuildPlan(gHouseUnit, 1, 95, true, cEconomyEscrowID, mainBaseID, 1);
            aiPlanSetDesiredResourcePriority(buildPlanID, 65);
         }
         else
         {
            debugBuildings("We're already building a Villages.");
         }
      }
   }
}

//==============================================================================
/* extraHouseMonitor
   Swedish / Inca - build more Torps / Kancha Houses to gain extra resource income.
   British - build more Manors to spawn a Villager for each Manor built.
   Chinese - build more Villages to spawn more Villagers with Northern Refugees card.
*/
//==============================================================================
rule extraHouseMonitor
inactive
minInterval 3
{
   if ((agingUp() == true) || (kbGetAge() > cAge1))
   {
      xsDisableRule("extraHouseMonitor");
      return;
   }
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule extraHouseMonitor ---");
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   int houseBuildPlanID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gHouseUnit);
   
   // We don't want to disturb our economy for these
   // so only built them when we have enough resources.
   if ((houseBuildPlanID < 0) &&
      (kbCanAffordUnit(gHouseUnit, cEconomyEscrowID) == true))
   {
      debugBuildings("Creating another House build plan.");
      houseBuildPlanID = createSimpleBuildPlan(gHouseUnit, 1, 95, true, cEconomyEscrowID, mainBaseID, 1);
      aiPlanSetDesiredResourcePriority(houseBuildPlanID, 65);
   }
}

//==============================================================================
/* Forward base manager
   Handles the planning, construction, defense and maintenance of a forward military base.

   The steps involved:
   1)  Choose a location.
   2)  Defend it and send a fort wagon to build a fort.
   3)  Define it as the military base, move defend plans there, move military production there.
   4)  Undo those settings if it needs to be abandoned.
*/
//==============================================================================
rule forwardBaseManager
inactive
minInterval 30
{
   if (cvOkToForwardBase == false || cvOkToBuild == false)
   {
     return;
   }

   debugBuildings("--- Running rule forwardBaseManager ---");
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }

   int fortUnitID = -1;
   int buildingQuery = -1;
   int numberFound = 0;
   int numberMilitaryBuildings = 0;
   int buildingID = -1;
   int availableFortWagon = findWagonToBuild(cUnitTypeFortFrontier);
   
   // We have a Fort Wagon but also already have a forward base, default the Fort position.
   // If we're in treaty just build the Fort in our base and be done with it.
   // Don't start building Forts forward if we have a King, because we may end up placing our King next to it.
   // If we're Chinese we just run this rule once, place it instantly.
   if ((availableFortWagon >= 0) && (gForwardBaseState != cForwardBaseStateNone || aiTreatyActive() == true ||
       gWeHaveAKingToProtect == true || cMyCiv == cCivChinese))
   {
      createSimpleBuildPlan(cUnitTypeFortFrontier, 1, 87, true, cMilitaryEscrowID, mainBaseID, 1);
      return;
   }
   
   switch (gForwardBaseState)
   {
      case cForwardBaseStateNone:
      {
         // We don't have a forward base, if we have a suitable Wagon we can start the chain.
         if (availableFortWagon >= 0)
         {
            // Get the Fort Wagon, start a build plan, if we go forward we try to defend it.
            vector location = cInvalidVector;
            
            if ((btOffenseDefense >= 0.0) && (cDifficultyCurrent >= cDifficultyModerate))
            {
               location = selectForwardBaseLocation();
            }
            
            if (location == cInvalidVector)
            {
               createSimpleBuildPlan(cUnitTypeFortFrontier, 1, 87, true, cMilitaryEscrowID, mainBaseID, 1);
               return;
            }
            
            gForwardBaseLocation = location;
            gForwardBaseBuildPlan = aiPlanCreate("Fort build plan ", cPlanBuild);
            aiPlanSetVariableInt(gForwardBaseBuildPlan, cBuildPlanBuildingTypeID, 0, cUnitTypeFortFrontier);
            aiPlanSetDesiredPriority(gForwardBaseBuildPlan, 87);
            aiPlanAddUnitType(gForwardBaseBuildPlan, cUnitTypeFortWagon, 1, 1, 1);
            
            // Instead of base ID or areas, use a center position.
            aiPlanSetVariableVector(gForwardBaseBuildPlan, cBuildPlanCenterPosition, 0, location);
            aiPlanSetVariableFloat(gForwardBaseBuildPlan, cBuildPlanCenterPositionDistance, 0, 50.0);
            
            // Weigh it to stay very close to center point.
            aiPlanSetVariableVector(gForwardBaseBuildPlan, cBuildPlanInfluencePosition, 0, location);
            aiPlanSetVariableFloat(gForwardBaseBuildPlan, cBuildPlanInfluencePositionDistance, 0, 50.0); // 100m range.
            // 100 Points for center.
            aiPlanSetVariableFloat(gForwardBaseBuildPlan, cBuildPlanInfluencePositionValue, 0, 100.0); 
            // Linear slope falloff.
            aiPlanSetVariableInt(gForwardBaseBuildPlan, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear);
            
            // Add position influence for nearby Forts.
            aiPlanSetVariableInt(gForwardBaseBuildPlan, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeFortFrontier);
            aiPlanSetVariableFloat(gForwardBaseBuildPlan, cBuildPlanInfluenceUnitDistance, 0, 50.0);
            aiPlanSetVariableFloat(gForwardBaseBuildPlan, cBuildPlanInfluenceUnitValue, 0, -200.0); // -200 points per fort
                                                                                                    // Cliff falloff.
            aiPlanSetVariableInt(gForwardBaseBuildPlan, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffNone);
            
            aiPlanSetActive(gForwardBaseBuildPlan);
            
            // Chat to my allies.
            sendStatement(cPlayerRelationAllyExcludingSelf, cAICommPromptToAllyIWillBuildMilitaryBase, gForwardBaseLocation);
            
            gForwardBaseState = cForwardBaseStateBuilding;
            
            debugBuildings("");
            debugBuildings("BUILDING FORWARD BASE, MOVING DEFEND PLANS TO COVER");
            debugBuildings("PLANNED LOCATION IS " + gForwardBaseLocation);
            debugBuildings("");
            
            if (gDefenseReflex == false)
            {
               endDefenseReflex(); // Causes it to move to the new location.
            }
         }
         break;
      }
      case cForwardBaseStateBuilding:
      {
         fortUnitID = getUnitByLocation(cUnitTypeFortFrontier, cMyID, cUnitStateAlive, gForwardBaseLocation, 100.0);
         if (fortUnitID < 0)
         {
            // Check for other military buildings.
            buildingQuery = createSimpleUnitQuery(cUnitTypeMilitaryBuilding, cMyID, cUnitStateAlive, gForwardBaseLocation, 100.0);
            numberFound = kbUnitQueryExecute(buildingQuery);
            numberMilitaryBuildings = xsArrayGetSize(gMilitaryBuildings);
            for (i = 0; < numberFound)
            {
               buildingID = kbUnitQueryGetResult(buildingQuery, i);
               for (j = 0; < numberMilitaryBuildings)
               {
                  if (kbUnitIsType(buildingID, xsArrayGetInt(gMilitaryBuildings, j)) == true)
                  {
                     fortUnitID = buildingID;
                     break;
                  }
               }
               if (fortUnitID >= 0)
               {
                  break;
               }
            }
         }
         if (fortUnitID >= 0)
         { // Building exists and is complete, go to state Active.
            if (kbUnitGetBaseID(fortUnitID) >= 0)
            { // Base has been created for it.
               gForwardBaseState = cForwardBaseStateActive;
               gForwardBaseID = kbUnitGetBaseID(fortUnitID);
               gForwardBaseLocation = kbUnitGetPosition(fortUnitID);
               gForwardBaseUpTime = xsGetTime();
               gForwardBaseShouldDefend = kbUnitIsType(fortUnitID, cUnitTypeFortFrontier);
               debugBuildings("Forward base location is " + gForwardBaseLocation + ", Base ID is " +
                  gForwardBaseID + ", Unit ID is " + fortUnitID);
               debugBuildings("");
               debugBuildings("FORWARD BASE COMPLETED, GOING TO STATE ACTIVE");
               debugBuildings("");
            }
            else
            {
               debugBuildings("");
               debugBuildings("FORT COMPLETE, WAITING FOR FORWARD BASE ID");
               debugBuildings("");
            }
         }
         else // Check if plan still exists. If not, go back to state 'none'.
         {
            if (aiPlanGetState(gForwardBaseBuildPlan) < 0)
            { // It failed?
               gForwardBaseState = cForwardBaseStateNone;
               gForwardBaseLocation = cInvalidVector;
               gForwardBaseID = -1;
               gForwardBaseBuildPlan = -1;
               gForwardBaseShouldDefend = false;
               debugBuildings("");
               debugBuildings("FORWARD BASE PLAN FAILED, RETURNING TO STATE NONE");
               debugBuildings("");
            }
         }
         break;
      }
      case cForwardBaseStateActive:
      { // Normal state. If fort is destroyed and base overrun, bail.
         fortUnitID = getUnitByLocation(cUnitTypeFortFrontier, cMyID, cUnitStateAlive, gForwardBaseLocation, 50.0);
         if (fortUnitID < 0)
         {
            // Check for other military buildings.
            buildingQuery = createSimpleUnitQuery(cUnitTypeMilitaryBuilding, cMyID, cUnitStateAlive, gForwardBaseLocation, 100.0);
            numberFound = kbUnitQueryExecute(buildingQuery);
            numberMilitaryBuildings = xsArrayGetSize(gMilitaryBuildings);
            for (i = 0; < numberFound)
            {
               buildingID = kbUnitQueryGetResult(buildingQuery, i);
               for (j = 0; < numberMilitaryBuildings)
               {
                  if (kbUnitIsType(buildingID, xsArrayGetInt(gMilitaryBuildings, j)) == true)
                  {
                     fortUnitID = buildingID;
                     break;
                  }
               }
               if (fortUnitID >= 0)
               {
                  break;
               }
            }
         }
         if (fortUnitID < 0)
         {
            // Fort is missing, is base still OK?
            if (((gDefenseReflexBaseID == gForwardBaseID) && (gDefenseReflexPaused == true)) ||
               (kbBaseGetNumberUnits(cMyID, gForwardBaseID, cPlayerRelationSelf, cUnitTypeBuilding) < 1))
            {  // No, not OK. Get outa Dodge.
               gForwardBaseState = cForwardBaseStateNone;
               gForwardBaseID = -1;
               gForwardBaseLocation = cInvalidVector;
               gForwardBaseShouldDefend = false;
               
               endDefenseReflex();
               debugBuildings("");
               debugBuildings("ABANDONING FORWARD BASE, RETREATING TO MAIN BASE");
               debugBuildings("");
            }
         }
         break;
      }
   }
}

//==============================================================================
// wagonMonitor
//==============================================================================
rule wagonMonitor
inactive
minInterval 10
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule wagonMonitor ---");

   int wagonQueryID = -1;
   if (wagonQueryID == -1)
   {
      wagonQueryID = kbUnitQueryCreate("wagonMonitor");
      kbUnitQuerySetPlayerID(wagonQueryID, cMyID);
      kbUnitQuerySetUnitType(wagonQueryID, cUnitTypeAbstractWagon);
      kbUnitQuerySetState(wagonQueryID, cUnitStateAlive);
      kbUnitQuerySetIgnoreFakified(wagonQueryID, true);
   }
   kbUnitQueryResetResults(wagonQueryID);
   int numberFound = kbUnitQueryExecute(wagonQueryID);
   if (numberFound == 0)
   {
      debugBuildings("We didn't find any idle Wagons without a Build Plan");
      return;
   }
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   
   int planID = -1;
   int numPlans = aiPlanGetActiveCount();
   int wagonType = -1;
   int wagon = -1;
   int age = kbGetAge();
   int buildLimit = -1;
   int buildingCount = -1;
   int buildingType = -1;

   // Pick up idle Wagons and let them train something on their own without existing Build Plans.
   for (i = 0; < numberFound)
   {
      wagon = kbUnitQueryGetResult(wagonQueryID, i);
      if (kbUnitGetPlanID(wagon) >= 0)
      {
         continue;
      }
      wagonType = kbUnitGetProtoUnitID(wagon);
      buildingType = -1;
      
      debugBuildings("Idle Wagon's name is: " + kbGetProtoUnitName(wagonType) + " with ID: " + wagon);
      
      if ((aiGetGameMode() == cGameModeEmpireWars) && (wagonType == cUnitTypedeImperialWagon))
      {
         if (cMyCiv == cCivXPAztec)
         {
            if ((age >= cAge3) &&
               ((kbUnitCount(cMyID, cUnitTypeNoblesHut, cUnitStateAlive) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeNoblesHut, true)) <
               kbGetBuildLimit(cMyID, cUnitTypeNoblesHut)))
            {
               buildingType = cUnitTypeNoblesHut;
            }
            else if ((kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateAlive) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeWarHut, true)) <
               kbGetBuildLimit(cMyID, cUnitTypeWarHut))
            {
               buildingType = cUnitTypeWarHut;
            }
         }
         else if ((civIsAfrican() == true) &&
            ((kbUnitCount(cMyID, cUnitTypedePalace, cUnitStateAlive) +
            aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedePalace, true)) <
            kbGetBuildLimit(cMyID, cUnitTypedePalace)))
         {
            buildingType = cUnitTypedePalace;
         }
         else if ((cMyCiv != cCivXPSioux) &&
            ((kbUnitCount(cMyID, gTowerUnit, cUnitStateABQ) +
            aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gTowerUnit, true)) <
            kbGetBuildLimit(cMyID, gTowerUnit)))
         {
            buildingType = gTowerUnit;
         }
         else if ((cMyCiv == cCivXPSioux) &&
            ((kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) +
            aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeWarHut, true)) <
            kbGetBuildLimit(cMyID, cUnitTypeWarHut)))
         {
            buildingType = cUnitTypeWarHut;
         }
         
         if (buildingType == -1) // All of the buildings above are probably at their build limit so do something else.
         {
            int arraySize = xsArrayGetSize(gMilitaryBuildings);
            int lowestCount = 1000;
            int buildingPUID = -1;
            
            for (j = 0; < arraySize)
            {
               buildingPUID = xsArrayGetInt(gMilitaryBuildings, j);
               buildingCount = kbUnitCount(cMyID, buildingPUID, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, buildingPUID, true);
               if (buildingCount < lowestCount)
               {
                  buildLimit = kbGetBuildLimit(cMyID, buildingPUID);
                  if ((buildingCount < buildLimit) || (buildLimit == -1))
                  {
                     lowestCount = buildingCount;
                     buildingType = buildingPUID;
                  }
               }
            }
         }
         
         if (buildingType != -1)
         {
            // Make the actual Build Plan and go to next iteration.
            planID = createSimpleBuildPlan(buildingType, 1, 75, true, cEconomyEscrowID, mainBaseID, 0);
            aiPlanSetReadyForUnits(planID, true);
            aiPlanAddUnitType(planID, wagonType, 1, 1, 1);
            aiPlanAddUnit(planID, wagon);
            debugBuildings("FAILSAFE: Added an idle Imperial Wagon with ID: " + wagon + " to a new Build Plan ID: " + planID + ".");
            continue;
         }
      }
      
      switch (wagonType)
      {
         // Vanilla.
         case cUnitTypeBankWagon:
         {
            if (cMyCiv == cCivDutch)
            {
               buildingType = cUnitTypeBank;
            }
            else
            {
               buildingType = cUnitTypeypBankAsian;
            }
            break;
         }
         case cUnitTypeCoveredWagon:
         {
            buildingType = cUnitTypeTownCenter;
            break;
         }
         case cUnitTypeOutpostWagon:
         {
            if (civIsAfrican() == true)
            {
               buildingType = cUnitTypedeTower;
            }
            else
            {
               buildingType = cUnitTypeOutpost;
            }
            break;
         }
         // FortWagon is handled by forwardBaseManager.
         case cUnitTypeFactoryWagon:
         {
			if (cMyCiv == cCivPortuguese)
            {
               buildingType = cUnitTypeFeitoria;
            }
            else
            {
               buildingType = cUnitTypeFactory;
            }
            break;
         }
         
         // The War Chiefs.
         case cUnitTypeWarHutTravois:
         {
            buildingType = cUnitTypeWarHut;
            break;
         }
         case cUnitTypeFarmTravois:
         {
            buildingType = cUnitTypeFarm;
            break;
         }
         case cUnitTypeNoblesHutTravois:
         {
            buildingType = cUnitTypeNoblesHut;
            break;
         }
         // xpBuilder is handled by xpBuilderMonitor.
         
         // The Asian Dynasties.
         // TradingPostTravois is handled by tradingPostConstructionMonitor.
         case cUnitTypeYPVillageWagon:
         {
            buildingType = cUnitTypeypVillage;
            break;
         }
         case cUnitTypeYPRicePaddyWagon:
         {
            buildingType = cUnitTypeypRicePaddy;
            break;
         }
         case cUnitTypeypArsenalWagon:
         {
            if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
            {
               buildingType = cUnitTypeypArsenalAsian;
            }
            else
            {
               buildingType = cUnitTypeArsenal;
            }
            break;
         }
         case cUnitTypeYPCastleWagon:
         {
            buildingType = cUnitTypeypCastle;
            break;
         }
         case cUnitTypeYPDojoWagon:
         {
            buildingType = cUnitTypeypDojo;
            break;
         }
         case cUnitTypeypShrineWagon:
         {
            buildingType = cUnitTypeypShrineJapanese;
            break;
         }
         case cUnitTypeYPBerryWagon1:
         {
            buildingType = cUnitTypeypBerryBuilding;
            break;
         }
         case cUnitTypeYPDockWagon:
         {
            buildingType = gDockUnit;
            break;
         }
         case cUnitTypeYPGroveWagon:
         {
            buildingType = cUnitTypeypGroveBuilding;
            break;
         }
		 case cUnitTypeLingonberryOrchardWagon:
         {
            buildingType = cUnitTypeLingonberryOrchard;
            break;
         }
	  case cUnitTypeForestPlanter:
      {
         buildingType = cUnitTypePlantedForest;
         break;
      }
      case cUnitTypeMoroccanSaltCamel:
      {
         buildingType = cUnitTypeMoroccanSaltMine;
         break;
      }
      case cUnitTypeRapaNuyCampTravois:
         {
            if (kbUnitCount(cMyID, cUnitTypePolynesianCeremonialSite, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePolynesianCeremonialSite) <
               1)
            {
               buildingType = cUnitTypePolynesianCeremonialSite;
            }
            else if (kbUnitCount(cMyID, cUnitTypeRapaNuyWarSettlement, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeRapaNuyWarSettlement) <
               1)
            {
               buildingType = cUnitTypeRapaNuyWarSettlement;
            }
			else if (kbUnitCount(cMyID, cUnitTypeRapaNuyArtilleryFoundry, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeRapaNuyArtilleryFoundry) <
               1)
            {
               buildingType = cUnitTypeRapaNuyArtilleryFoundry;
            }
            else if (kbUnitCount(cMyID, cUnitTypePolynesianSentryTower, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePolynesianSentryTower) <
               3)
            {
               buildingType = cUnitTypePolynesianSentryTower;
            }
            else
            {
               buildingType = cUnitTypeRapaNuyShack;
            }
            break;
         }
	  case cUnitTypePolynesianTempleTravois:
      {
         buildingType = cUnitTypePolynesianCeremonialSite;
         break;
      }
      case cUnitTypeHealingMoaiTravois:
      {
         buildingType = cUnitTypeHealingMoai;
         break;
      }
      case cUnitTypeChannelingMoaiTravois:
      {
         buildingType = cUnitTypeChannelingMoai;
         break;
      }
      case cUnitTypeInspiringMoaiTravois:
      {
         buildingType = cUnitTypeInspiringMoai;
         break;
      }
	  case cUnitTypeMoaisTravois:
         {
            if (kbUnitCount(cMyID, cUnitTypeInspiringMoai, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeInspiringMoai) <
               8)
            {
               buildingType = cUnitTypeInspiringMoai;
            }
            else if (kbUnitCount(cMyID, cUnitTypeChannelingMoai, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeChannelingMoai) <
               5)
            {
               buildingType = cUnitTypeChannelingMoai;
            }
			else if (kbUnitCount(cMyID, cUnitTypeHealingMoai, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeHealingMoai) <
               3)
            {
               buildingType = cUnitTypeHealingMoai;
            }
			else
            {
               buildingType = cUnitTypeInspiringMoai;
            }
            break;
         }
	  case cUnitTypeJesuitMissionStarter:
         {
            if (kbUnitCount(cMyID, cUnitTypeJesuitGuaraniMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitGuaraniMission) <
               1)
            {
               buildingType = cUnitTypeJesuitGuaraniMission;
            }
            else if (kbUnitCount(cMyID, cUnitTypeJesuitChichimecaMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChichimecaMission) <
               1)
            {
               buildingType = cUnitTypeJesuitChichimecaMission;
            }
			else if (kbUnitCount(cMyID, cUnitTypeJesuitHuronMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitHuronMission) <
               1)
            {
               buildingType = cUnitTypeJesuitHuronMission;
            }
			else if (kbUnitCount(cMyID, cUnitTypeJesuitAlgonquinMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitAlgonquinMission) <
               1)
            {
               buildingType = cUnitTypeJesuitAlgonquinMission;
            }
            break;
         }
	  case cUnitTypeJesuitMissionTravois:
         {
            if (kbUnitCount(cMyID, cUnitTypeJesuitGuaraniMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitGuaraniMission) <
               1)
            {
               buildingType = cUnitTypeJesuitGuaraniMission;
            }
            else if (kbUnitCount(cMyID, cUnitTypeJesuitChichimecaMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChichimecaMission) <
               1)
            {
               buildingType = cUnitTypeJesuitChichimecaMission;
            }
			else if (kbUnitCount(cMyID, cUnitTypeJesuitHuronMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitHuronMission) <
               1)
            {
               buildingType = cUnitTypeJesuitHuronMission;
            }
			else if (kbUnitCount(cMyID, cUnitTypeJesuitAlgonquinMission, cUnitStateABQ) +
                  aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitAlgonquinMission) <
               1)
            {
               buildingType = cUnitTypeJesuitAlgonquinMission;
            }
            break;
         }
         case cUnitTypeypMarketWagon:
         {
            buildingType = cUnitTypeypTradeMarketAsian;
            break;
         }
         case cUnitTypeCowboyNativeCampWagon:
         {
            buildingType = cUnitTypeCowboyNativeCamp;
            break;
         }
         case cUnitTypeCowboyCantinaWagon:
         {
            buildingType = cUnitTypeCowboyCantina;
            break;
         }
         case cUnitTypeRanchWagon:
         {
            buildingType = cUnitTypeFinnishRanch;
            break;
         }
         case cUnitTypeOssusFixedGunWagon:
         {
            buildingType = cUnitTypeOssusFixedGun;
            break;
         }
         case cUnitTypeCherokeeCampfireTravois:
         {
            buildingType = cUnitTypeCherokeeCampfire;
            break;
         }
		 case cUnitTypeScottishCouncilWagon:
		 {
			buildingType = cUnitTypeScottishCouncil;
			break;
		 }
		 case cUnitTypeRomanianVardo:
		 {
			buildingType = cUnitTypeRomanianCircus;
			break;
		 }
		 case cUnitTypeRomanianFortareataWagon:
		 {
			buildingType = cUnitTypeRomanianFortareata;
			break;
		 }
		 case cUnitTypeRomanianCarpathianPastureWagon:
		 {
			buildingType = cUnitTypeRomanianCarpathianPasture;
			break;
		 }
         case cUnitTypeypTradingPostWagon:
         {
            if (cMyCiv == cCivDEAmericans)
            {
               if (kbTechGetStatus(cTechDEHCArkansasPost) == cTechStatusActive)
               {
                  if (kbUnitCount(cMyID, cUnitTypeMarket, cUnitStateABQ) +
                     aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMarket) <
                     1)
                  {
                     buildingType = cUnitTypeMarket;
                  }
                  else if (
                     kbUnitCount(cMyID, cUnitTypeChurch, cUnitStateABQ) +
                     aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeChurch) <
                     1)
                  {
                     buildingType = cUnitTypeChurch;
                  }
                  else if (
                     kbUnitCount(cMyID, cUnitTypeSaloon, cUnitStateABQ) +
                     aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeSaloon) <
                     1)
                  {
                     buildingType = cUnitTypeSaloon;
                  }
               }
            }
            break;
         }
         case cUnitTypeypChurchWagon:
         {
            if (civIsAsian())
            {
               buildingType = cUnitTypeypChurch;
            }
            else if (cMyCiv == cCivDEMexicans)
            {
               buildingType = cUnitTypedeCathedral;
            }
            else if (cMyCiv == cCivDEItalians)
            {
               buildingType = cUnitTypedeBasilica;
            }
			else if (cMyCiv == cCivJesuits)
            {
               buildingType = cUnitTypeJesuitChurch;
            }
			else if (cMyCiv == cCivKnightsOfStJohn)
            {
               buildingType = cUnitTypeChapel;
            }
            else
            {
               buildingType = cUnitTypeChurch;
            }
            break;
         }
         case cUnitTypeYPMonasteryWagon:
         {
            buildingType = cUnitTypeypMonastery;
            break;
         }
         case cUnitTypeYPMilitaryRickshaw:
         {
            if (kbUnitCount(cMyID, cUnitTypeypBarracksJapanese, cUnitStateABQ) <
               kbUnitCount(cMyID, cUnitTypeypStableJapanese, cUnitStateABQ))
            {
               buildingType = cUnitTypeypBarracksJapanese;
            }
            else
            {
               buildingType = cUnitTypeypStableJapanese;
            }
            break;
         }
         case cUnitTypeypBankWagon:
         {
            buildingType = cUnitTypeypBankAsian;
            break;
         }
         // xpBuilderStart is handled by xpBuilderMonitor.
         case cUnitTypeYPSacredFieldWagon:
         {
            buildingType = cUnitTypeypSacredField;
            break;
         }
         case cUnitTypeypBlockhouseWagon:
         {
            buildingType = cUnitTypeBlockhouse;
            break;
         }
         
         // Definitive Edition.
         case cUnitTypedeIncaStrongholdTravois:
         {
            buildingType = cUnitTypedeIncaStronghold;
            break;
         }
         case cUnitTypedeBuilderInca:
         {
            if ((age >= cAge3) &&
               (kbUnitCount(cMyID, cUnitTypedeKallanka, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeKallanka) <
               kbGetBuildLimit(cMyID, cUnitTypedeKallanka)))
            {
               buildingType = cUnitTypedeKallanka;
            }
            else if (
               kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeWarHut) <
               kbGetBuildLimit(cMyID, cUnitTypeWarHut))
            {
               buildingType = cUnitTypeWarHut;
            }
            else // Farms have no build limit.
            {
               buildingType = cUnitTypeFarm;
            }
            break;
         }
         case cUnitTypedeEmbassyTravois:
         {
            buildingType = cUnitTypeNativeEmbassy;
            break;
         }
         case cUnitTypedeMilitaryWagon:
         {
            if (civIsEuropean() == true)
            {
               int barracks = cUnitTypeBarracks;
               int stable = cUnitTypeStable;
               if (cMyCiv == cCivRussians)
               {
                  barracks = cUnitTypeBlockhouse;
               }
               else if (cMyCiv == cCivDEMaltese)
               {
                  barracks = cUnitTypedeHospital;
                  stable = cUnitTypedeCommandery;
               }
               int barracksCount = kbUnitCount(cMyID, barracks, cUnitStateABQ);
               int stableCount = kbUnitCount(cMyID, stable, cUnitStateABQ);
               int artilleryDepotCount = kbUnitCount(cMyID, cUnitTypeArtilleryDepot, cUnitStateABQ);
               if ((barracksCount < stableCount) || (barracksCount < artilleryDepotCount) || (barracksCount == 0))
               {
                  buildingType = barracks;
               }
               else if ((stableCount < artilleryDepotCount) || (stableCount == 0))
               {
                  buildingType = stable;
               }
               else
               {
                  buildingType = cUnitTypeArtilleryDepot;
               }
               break;
            }
            // The logic below only happens once during EW when you get this wagon after reaching the Commerce age.
            else if (civIsNative() == true)
            {
               buildingType = cUnitTypeWarHut;
               break;
            }
            else if (civIsAfrican() == true)
            {
               buildingType = cUnitTypedePalace;
               break;
            }
            else // Asian.
            {
               buildingType = cUnitTypeypCastle;
               break;
            }
         }
         // deHomesteadWagon has no defaults and will only be taken by farm/plantation plans.
         case cUnitTypedeProspectorWagon:
         {
            buildingType = cUnitTypedeMineCopperBuildable;
            break;
         }
         case cUnitTypedeTorpWagon:
         {
            if (cMyCiv == cCivDESwedish)
            {
               buildingType = cUnitTypedeTorp;
            }
            else
            {
               buildingType = cUnitTypedeTorpGeneric;
            }
            break;
         }
         // deREVStarTrekWagon we never get these since we don't know how to handle them (also they don't build anything).
         case cUnitTypedeREVProspectorWagon:
         {
            buildingType = cUnitTypedeREVMineDiamondBuildable;
            break;
         }
         case cUnitTypedeFurTradeTravois:
         {
            buildingType = cUnitTypedeFurTrade;
            break;
         }
         case cUnitTypeDEMillWagon:
         {
            buildingType = cUnitTypeMill;
            break;
         }
         case cUnitTypedeLivestockPenWagonJapanese:
         {
            buildingType = cUnitTypeYPLivestockPenAsian;
            break;
         }
         case cUnitTypedeTradingPostWagon:
         {
            if (cMyCiv == cCivDEAmericans)
            {
               if (kbTechGetStatus(cTechDEHCArkansasPost) == cTechStatusActive)
               {
                  if (kbUnitCount(cMyID, cUnitTypeMarket, cUnitStateABQ) +
                     aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMarket) < 1)
                  {
                     buildingType = cUnitTypeMarket;
                  }
                  else if
                  (
                     kbUnitCount(cMyID, cUnitTypeChurch, cUnitStateABQ) +
                     aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeChurch) < 1)
                  {
                     buildingType = cUnitTypeChurch;
                  }
                  else
                  {
                     buildingType = cUnitTypeSaloon;
                  }
               }
            }
            break;
         }
         case cUnitTypedeStateCapitolWagon:
         {
            buildingType = cUnitTypedeStateCapitol;
            break;
         }
         case cUnitTypedeProspectorWagonCoal:
         {
            buildingType = cUnitTypedeMineCoalBuildable;
            break;
         }
         case cUnitTypedeProspectorWagonGold:
         {
            buildingType = cUnitTypedeMineGoldBuildable;
            break;
         }
         case cUnitTypedeProspectorWagonSilver:
         {
            buildingType = cUnitTypedeMineSilverBuildable;
            break;
         }
         case cUnitTypedePlantationWagon:
         {
            buildingType = cUnitTypePlantation;
            break;
         }
         case cUnitTypedeCampWagon:
         {
            buildingType = gTowerUnit;
            break;
         }
         case cUnitTypedeLivestockMarketWagon:
         {
            buildingType = cUnitTypedeLivestockMarket;
            break;
         }
         // deImperialWagon is the Empire Wars wagon and is handled at the top of this Rule.
         case cUnitTypedeBuilderAfrican:
         {
            if (kbUnitCount(cMyID, cUnitTypedeLivestockMarket, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeLivestockMarket) <
               1)
            {
               buildingType = cUnitTypedeLivestockMarket;
            }
            else
            {
               buildingType = cUnitTypedeHouseAfrican;
            }
            break;
         }
         case cUnitTypedeNatSaltCamel:
         {
            buildingType = cUnitTypedeMineSaltBuildable;
            break;
         }
         case cUnitTypedeRedSeaWagon:
         {
            buildingType = gTowerUnit;
            break;
         }
         case cUnitTypedeArtilleryFoundryWagon:
         {
            buildingType = cUnitTypeArtilleryDepot;
            break;
         }
         case cUnitTypedeBuilderHausa:
         {
            if (kbUnitCount(cMyID, cUnitTypedeLivestockMarket, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeLivestockMarket) <
               1)
            {
               buildingType = cUnitTypedeLivestockMarket;
            }
            else if (
               kbUnitCount(cMyID, cUnitTypedeWarCamp, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeWarCamp) <
               3)
            {
               buildingType = cUnitTypedeWarCamp;
            }
            else if (
               (kbTechGetStatus(cTechDEAllegianceHausaArewa) == cTechStatusActive) &&
               (kbUnitCount(cMyID, cUnitTypedeTower, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeTower) <
               kbGetBuildLimit(cMyID, cUnitTypedeTower)))
            {
               buildingType = cUnitTypedeTower;
            }
            else if (
               kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican) <
               kbGetBuildLimit(cMyID, cUnitTypedeHouseAfrican))
            {
               buildingType = cUnitTypedeHouseAfrican;
            }
            else
            {
               buildingType = cUnitTypedeWarCamp;
            }
            break;
         }
         case cUnitTypedeBuilderKingdom:
         {
            if (kbUnitCount(cMyID, cUnitTypeTownCenter, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeTownCenter) <
               1)
            {
               buildingType = cUnitTypeTownCenter;
            }
            else if (
               kbUnitCount(cMyID, cUnitTypedeUniversity, cUnitStateABQ) +
               aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeUniversity) <
               1)
            {
               buildingType = cUnitTypedeUniversity;
            }
            else
            {
               buildingType = cUnitTypedePalace;
            }
            break;
         }
         case cUnitTypedeTowerBuilder:
         {
            buildingType = cUnitTypedeTower;
            break;
         }
         case cUnitTypedeMountainMonasteryBuilder:
         {
            buildingType = cUnitTypedeMountainMonastery;
            break;
         }
         case cUnitTypedePalaceBuilder:
         {
            buildingType = cUnitTypedePalace;
            break;
         }
         case cUnitTypedeIndianMarketRickshaw: // We never age up with the Indian alliance but just put it here anyway.
         {
            buildingType = cUnitTypeypTradeMarketAsian;
            break;
         }
         case cUnitTypedeUniversityBuilder:
         {
            buildingType = cUnitTypedeUniversity;
            break;
         }
         case cUnitTypedeUSOutpostWagon:
         {
            buildingType = cUnitTypeOutpost;
            break;
         }
         case cUnitTypedeUniqueTowerBuilder:
         {
            buildingType = cUnitTypedeUniqueTower;
            break;
         }
         case cUnitTypedeKallankaTravois:
         {
            buildingType = cUnitTypedeKallanka;
            break;
         }
         case cUnitTypedeHaciendaWagon:
         {
            buildingType = cUnitTypedeHacienda;
            break;
         }
         case cUnitTypedeDockWagon:
         {
            buildingType = gDockUnit;
            break;
         }
         case cUnitTypedeFrontierWagon:
         {
            buildingType = gTowerUnit;
            break;
         }
         case cUnitTypedeLombardWagon:
         {
            buildingType = cUnitTypedeLombard;
            break;
         }
         case cUnitTypedeCommanderyWagon:
         {
            buildingType = cUnitTypedeCommandery;
            break;
         }
         case cUnitTypedeMalteseGunWagon:
         {
            buildingType = cUnitTypedeMalteseGun;
            break;
         }
         case cUnitTypedeHanoverFactoryWagon:
         {
            buildingType = cUnitTypedeHanoverFactory;
            break;
         }
         case cUnitTypedeTavernWagon:
         {
            if ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans))
            {
               buildingType = cUnitTypeSaloon;
            }
            else
            {
               buildingType = cUnitTypedeTavern;
            }
            break;
         }
         case cUnitTypedeAthosMonasteryWagon:
         {
            buildingType = cUnitTypedeAthosMonastery;
            break;
         }
         case cUnitTypedeDockTravois:
         {
            buildingType = cUnitTypeDock;
            break;
         }
         case cUnitTypedePlantationTravois:
         {
            buildingType = cUnitTypePlantation;
            break;
         }
         case cUnitTypedeNatMayaTravois:
         {
            buildingType = cUnitTypedeMayaCastle;
            break;
         }
         case cUnitTypedeTrainDepotWagon:
         {
            buildingType = cUnitTypedeDepot;
            break;
         }
         case cUnitTypedeProspectorWagonSalt:
         {
            buildingType = cUnitTypedeMineSaltBuildable;
            break;
         }
         case cUnitTypedeCustomsHouseWagon:
         {
            buildingType = cUnitTypedeCustomsHouse;
            break;
         }
      }
      
      if (buildingType < 0) // Didn't find a building so go to the next iteration.
      {
         // These are all handled externally, or we wait for dedicated systems to use them passively.
         if (wagonType != cUnitTypeFortWagon &&
             wagonType != cUnitTypexpBuilder &&
             wagonType != cUnitTypeTradingPostTravois &&
             wagonType != cUnitTypexpBuilderStart &&
             wagonType != cUnitTypedeHomesteadWagon &&
             wagonType != cUnitTypedeImperialWagon && 
             wagonType != cUnitTypedeTradingPostBuilder &&
             wagonType != cUnitTypedeTradingPostWagon &&
             wagonType != cUnitTypedeCommandWagon)
         {    
            aiEchoWarning("This wagon is not handled in wagonMonitor!!!");
         }
         continue;
      }
      
      // Are we on build limit?
      buildLimit = kbGetBuildLimit(cMyID, buildingType);
      if (buildLimit >= 1)
      {
         buildingCount = kbUnitCount(cMyID, buildingType, cUnitStateABQ) +
            aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, buildingType, true);
         if (buildingCount >= buildLimit)
         {
            continue; // We can't make this building anymore so go to the next iteration.
         }
      }
      
      planID = createSimpleBuildPlan(buildingType, 1, 75, true, cEconomyEscrowID, mainBaseID, 0);
      aiPlanAddUnitType(planID, wagonType, 1, 1, 1);
      aiPlanAddUnit(planID, wagon);
      
      debugBuildings("FAILSAFE: Added an idle " + kbGetProtoUnitName(kbUnitGetProtoUnitID(wagon)) +
         " with ID: " + wagon + " to a new Build Plan ID: " + planID);
   }
}

//==============================================================================
/* Building monitor
   Make sure we have the right number of buildings, or at least a build plan,
   for each required building type.
*/
//==============================================================================
rule AotWbuildingMonitor
inactive
minInterval 5
{
   int age = kbGetAge();
   int time = xsGetTime();
   float numberTotalBuildingsWanted = 0.0;
   float numberBuildingsWanted = 0.0;
   int puid = -1;
   int maintainPlanID = -1;
   int planID = -1;
   int buildLimit = 0;
   int buildingQuery = -1;
   int numberFound = 0;
   int numberBuildings = 0;
   int buildingID = -1;
   int buildingPUID = -1;
   bool buildForward = false;
   vector location = cInvalidVector;
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no main base, can't build.");
      return;
   }
   
   if ((cMyCiv == cCivPirates) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePirateRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypePirateRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypePirateRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 90);
      }
   }
   
   if ((cMyCiv == cCivCowboys) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCowboyRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCowboyRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCowboyRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 90);
      }
   }

   if ((cMyCiv == cCivCaribsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeWesternTradePost);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeWesternTradePost, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeWesternTradePost, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }
   
   if ((cMyCiv == cCivMoroccans) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypedeHouseAfrican, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivZulu) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluHut, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivRapaNuy) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePolynesianCeremonialSite);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypePolynesianCeremonialSite, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypePolynesianCeremonialSite, 1, 90, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 90);
      }
   }
   
   if ((cMyCiv == cCivInuitsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeInuitFarm);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeInuitFarm, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeInuitFarm, 1, 75, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 75);
      }
   }
   
   if ((cMyCiv == cCivCharrua) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCharruaPasture);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCharruaPasture, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCharruaPasture, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivScots) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeScottishCouncil);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeScottishCouncil, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeScottishCouncil, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   // We always want Granaries, either for early hunting or later farming.
   if (civIsAfrican() == true)
   {
	  if (cMyCiv == cCivYorubaMain)
	  {
		if (kbGetAge() == cAge1)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeYorubaPlaza);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeYorubaPlaza, cUnitStateAlive) < 1))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeYorubaPlaza, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge2)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeYorubaPlaza);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeYorubaPlaza, cUnitStateAlive) < 3))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeYorubaPlaza, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge3)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeYorubaPlaza);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeYorubaPlaza, cUnitStateAlive) < 7))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeYorubaPlaza, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge4)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeYorubaPlaza);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeYorubaPlaza, cUnitStateAlive) < 10))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeYorubaPlaza, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
	  }
	  else if (cMyCiv == cCivEgyptians)
	  {
		if (kbGetAge() == cAge1)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianTemple);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianTemple, cUnitStateAlive) < 1))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeEgyptianTemple, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge2)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianTemple);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianTemple, cUnitStateAlive) < 3))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeEgyptianTemple, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge3)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianTemple);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianTemple, cUnitStateAlive) < 7))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeEgyptianTemple, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge4)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianTemple);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianTemple, cUnitStateAlive) < 10))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeEgyptianTemple, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
	  }
	  else if (cMyCiv == cCivZulu)
	  {
		if (kbGetAge() == cAge1)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluGranaryKraal);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluGranaryKraal, cUnitStateAlive) < 1))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeZuluGranaryKraal, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge2)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluGranaryKraal);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluGranaryKraal, cUnitStateAlive) < 2))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeZuluGranaryKraal, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge3)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluGranaryKraal);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluGranaryKraal, cUnitStateAlive) < 3))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeZuluGranaryKraal, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge4)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluGranaryKraal);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluGranaryKraal, cUnitStateAlive) < 4))
		  {
			 planID = createSimpleBuildPlan(cUnitTypeZuluGranaryKraal, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
	  }
	  else
	  {
		if (kbGetAge() == cAge1)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeGranary);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeGranary, cUnitStateAlive) < 1))
		  {
			 planID = createSimpleBuildPlan(cUnitTypedeGranary, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge2)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeGranary);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeGranary, cUnitStateAlive) < 2))
		  {
			 planID = createSimpleBuildPlan(cUnitTypedeGranary, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge3)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeGranary);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeGranary, cUnitStateAlive) < 3))
		  {
			 planID = createSimpleBuildPlan(cUnitTypedeGranary, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
		if (kbGetAge() == cAge4)
		{
		  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeGranary);
		  if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeGranary, cUnitStateAlive) < 4))
		  {
			 planID = createSimpleBuildPlan(cUnitTypedeGranary, 1, 70, false, cEconomyEscrowID, mainBaseID, 1);
			 aiPlanSetDesiredResourcePriority(planID, 60);
		  }
		}
	  }
   }

   // That's it for age 1.
   if (kbGetAge() < cAge2)
   {
      return;
   }
   // ***************************************************
   
   if ((cMyCiv == cCivMoroccans) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateAlive) < 5))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypedeHouseAfrican, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   if ((cMyCiv == cCivCaribsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeNativeGatheringHouse);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeNativeGatheringHouse, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeNativeGatheringHouse, 1, 60, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 60);
      }

      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCaribCrateofCoinLarge);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCaribCrateofCoinLarge, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCaribCrateofCoinLarge, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }
   
   if ((cMyCiv == cCivTupiMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeAnimalPen);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeAnimalPen, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeAnimalPen, 1, 60, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 60);
      }
   }

   if ((cMyCiv == cCivEgyptians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianMonument);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianMonument, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeEgyptianMonument, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
 
   if ((cMyCiv == cCivZulu) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluSangomaHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluSangomaHut, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluSangomaHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluHut, cUnitStateAlive) < 5))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
 
   if ((cMyCiv == cCivJesuits) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChurch);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitChurch, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitChurch, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitCollege);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitCollege, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitCollege, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }
      
   if ((cMyCiv == cCivCharrua) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCharruaPasture);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCharruaPasture, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCharruaPasture, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivFinnish) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeSamiReindeerFarm);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeSamiReindeerFarm, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeSamiReindeerFarm, 1, 50, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 50);
      }
   }
   
   if ((cMyCiv == cCivPirates) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePirateRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypePirateRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypePirateRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivCowboys) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCowboyRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCowboyRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCowboyRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivRomanians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeRomanianVardo);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeRomanianVardo, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeRomanianVardo, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   // That's it for age 2.
   if (kbGetAge() < cAge3)
   {
      return;
   }
   // **********************************************************
   
   if ((cMyCiv == cCivCaribsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCaribCrateofCoinLarge);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCaribCrateofCoinLarge, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCaribCrateofCoinLarge, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }   
   
   if ((cMyCiv == cCivMoroccans) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateAlive) < 10))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypedeHouseAfrican, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMoroccanSaltCamel);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeMoroccanSaltMine, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeMoroccanSaltCamel, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   if ((cMyCiv == cCivEgyptians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianMonument);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianMonument, cUnitStateAlive) < 3))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeEgyptianMonument, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivZulu) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluHut, cUnitStateAlive) < 10))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivJesuits) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChurch);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitChurch, cUnitStateAlive) < 3))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitChurch, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
	  
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitPriest);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitPriest, cUnitStateAlive) < 5))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitPriest, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivInuitsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeInuitFarm);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeInuitFarm, cUnitStateAlive) < 4))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeInuitFarm, 1, 75, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 75);
      }
   }
      
   if ((cMyCiv == cCivCharrua) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCharruaPasture);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCharruaPasture, cUnitStateAlive) < 4))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCharruaPasture, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivBohemians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeBohemianMuseum);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeBohemianMuseum, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeBohemianMuseum, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }  
   
   if ((cMyCiv == cCivPirates) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePirateRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypePirateRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypePirateRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivCowboys) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCowboyRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCowboyRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCowboyRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivRomanians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeRomaTrainedBear);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeRomaTrainedBear, cUnitStateAlive) < 10))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeRomaTrainedBear, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   // That's it for age 3.
   if (kbGetAge() < cAge3)
   {
      return;
   }
   // **********************************************************

   if ((cMyCiv == cCivCaribsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCaribCrateofCoinLarge);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCaribCrateofCoinLarge, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCaribCrateofCoinLarge, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }
   
      if ((cMyCiv == cCivMoroccans) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateAlive) < 15))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypedeHouseAfrican, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMoroccanSaltCamel);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeMoroccanSaltMine, cUnitStateAlive) < 2))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeMoroccanSaltCamel, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   if ((cMyCiv == cCivEgyptians) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeEgyptianMonument);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeEgyptianMonument, cUnitStateAlive) < 4))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeEgyptianMonument, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivZulu) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluHut, cUnitStateAlive) < 15))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivMayans) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMayanFort);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeMayanFort, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeMayanFort, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }

   if ((cMyCiv == cCivJesuits) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChurch);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitChurch, cUnitStateAlive) < 5))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitChurch, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
	  
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitPriest);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitPriest, cUnitStateAlive) < 10))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitPriest, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivPirates) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeFortTortuga);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeFortTortuga, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeFortTortuga, 1, 75, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 75);
      }
	  
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypePirateRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypePirateRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypePirateRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivCowboys) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCowboyCanyonStronghold);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCowboyCanyonStronghold, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCowboyCanyonStronghold, 1, 75, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 75);
      }
	  
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCowboyRaidAI);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCowboyRaidAI, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCowboyRaidAI, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   

   // That's it for age 4.
   if (kbGetAge() < cAge5)
   {
      return;
   }
   // **********************************************************
   
   if ((cMyCiv == cCivCaribsMain) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCaribCrateofCoinLarge);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeCaribCrateofCoinLarge, cUnitStateAlive) < 1))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeCaribCrateofCoinLarge, 1, 50, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 50);
      }
   }
   
      if ((cMyCiv == cCivMoroccans) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeHouseAfrican);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypedeHouseAfrican, cUnitStateAlive) < 19))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypedeHouseAfrican, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMoroccanSaltCamel);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeMoroccanSaltMine, cUnitStateAlive) < 4))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeMoroccanSaltCamel, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivZulu) == true)
   {
	  planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeZuluHut);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeZuluHut, cUnitStateAlive) < 19))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeZuluHut, 1, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 70);
      }
   }
   
   if ((cMyCiv == cCivJesuits) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeJesuitChurch);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeJesuitChurch, cUnitStateAlive) < 7))
      { // Start a new one
         planID = createSimpleBuildPlan(cUnitTypeJesuitChurch, 1, 80, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 80);
      }
   }
   
   if ((cMyCiv == cCivCircleOfOssus) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeOssusFountainOfYouth);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeOssusFountainOfYouth, cUnitStateAlive) < 1))
      { // Start a new one
         createSimpleBuildPlan(cUnitTypeOssusFountainOfYouth, 1, 60, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
      }
   }
   
   if ((cMyCiv == cCivKnightsOfStJohn) == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeGrandHospital);
      if ((planID < 0) && (kbUnitCount(cMyID, cUnitTypeGrandHospital, cUnitStateAlive) < 1))
      { // Start a new one
         createSimpleBuildPlan(cUnitTypeGrandHospital, 1, 60, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
      }
   }   
   
}

//==============================================================================
/* militaryBuildingMonitor
   Make sure we have the right number of buildings, or at least a build plan,
   for each required military building type.
*/
//==============================================================================
rule militaryBuildingMonitor
inactive
minInterval 10
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule militaryBuildingMonitor ---");

   // Build enough military buildings for military production.
   static int lastForwardBaseCheckTime = 0;
   int numberMilitaryBuildings = xsArrayGetSize(gMilitaryBuildings);
   int age = kbGetAge();
   int time = xsGetTime();
   float numberTotalBuildingsWanted = 0.0;
   float numberBuildingsWanted = 0.0;
   int puid = -1;
   int maintainPlanID = -1;
   int planID = -1;
   int buildLimit = 0;
   int buildingQuery = -1;
   int numberFound = 0;
   int numberBuildings = 0;
   int buildingID = -1;
   int buildingPUID = -1;
   bool buildForward = false;
   vector location = cInvalidVector;
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no main base, can't build.");
      return;
   }

   // We don't want to spam buildings too much too quickly, see how the game's looking.
   int situationalLimit = aiGetGameStartingResources() == cGameStartingResourcesInfinite ? -1 : 4;
   if (age < cAge5 && situationalLimit != -1)
   {
      if (age <= cAge2)
      {
         situationalLimit = 2;
      }
      else if (age == cAge3)
      {
         situationalLimit = 3;
      }
      // Industrial default 4.
      float neededWood = xsArrayGetFloat(gResourceNeeds, cResourceWood);
      if (neededWood < 0 && kbResourceGet(cResourceWood) > 200)
      {
         debugBuildings("Increasing our situational limit by 1 because of excess wood.");
         situationalLimit++;
      }
   }

   int artilleryLimit = 2;
   if (age == cAge2)
   {
      // Commerce Age Artillery Depots aren't really worth it much.
      artilleryLimit = 1;
   }

   for (i = 0; < numberMilitaryBuildings)
   {
      buildingPUID = xsArrayGetInt(gMilitaryBuildings, i);
      debugBuildings("Analyzing if we need to build: " + kbGetProtoUnitName(buildingPUID) + ".");
      numberTotalBuildingsWanted = 0;

      for (j = 0; < xsArrayGetSize(gArmyUnitMaintainPlans))
      {
         if (buildingPUID != xsArrayGetInt(gArmyUnitBuildings, j))
         {
            continue;
         }
         
         // How many buildings do we want?
         maintainPlanID = xsArrayGetInt(gArmyUnitMaintainPlans, j);
         puid = kbUnitPickGetResult(gLandUnitPicker, j);

         numberBuildingsWanted = 10 * kbGetProtoUnitPopCount(puid);
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            // Account for banner armies not being stackable, treat them as if they were a 10 block chain.
            numberBuildingsWanted = xsIntToFloat(aiPlanGetVariableInt(maintainPlanID, cTrainPlanNumberToMaintain, 0) * 10) / numberBuildingsWanted;
         }
         else
         {
            numberBuildingsWanted = xsIntToFloat(aiPlanGetVariableInt(maintainPlanID, cTrainPlanNumberToMaintain, 0)) / numberBuildingsWanted;
         }
         debugBuildings("   We want to maintain " + aiPlanGetVariableInt(maintainPlanID, cTrainPlanNumberToMaintain, 0) +
            " " + kbGetProtoUnitName(puid) + ".");
         numberTotalBuildingsWanted += numberBuildingsWanted;
         debugBuildings("   " + aiPlanGetName(maintainPlanID) + " adds " + numberBuildingsWanted + " to our total.");
      }

      for (j = 0; < xsArrayGetSize(gArtilleryMaintainPlans))
      {
         if (buildingPUID != xsArrayGetInt(gArtilleryBuildings, j))
         {
            continue;
         }
         
         // How many buildings do we want?
         maintainPlanID = xsArrayGetInt(gArtilleryMaintainPlans, j);
         puid = kbUnitPickGetResult(gArtilleryUnitPicker, j);
         
         numberBuildingsWanted = 10 * kbGetProtoUnitPopCount(puid);
         numberBuildingsWanted = xsIntToFloat(aiPlanGetVariableInt(maintainPlanID, cTrainPlanNumberToMaintain, 0)) / numberBuildingsWanted;
         debugBuildings("   We want to maintain " + aiPlanGetVariableInt(maintainPlanID, cTrainPlanNumberToMaintain, 0) +
            " " + kbGetProtoUnitName(puid) + ".");
         numberTotalBuildingsWanted += numberBuildingsWanted;
         debugBuildings("   " + aiPlanGetName(maintainPlanID) + " adds " + numberBuildingsWanted + " to our total.");
      }
      numberTotalBuildingsWanted = ceil(numberTotalBuildingsWanted);
      debugBuildings("   Maintain plans want a total of: " + numberTotalBuildingsWanted + ".");
      
      buildLimit = kbGetBuildLimit(cMyID, buildingPUID);
      if (buildLimit >= 0 && numberTotalBuildingsWanted > buildLimit)
      {
         debugBuildings("   Need to cap our total because of build limit, new total: " + buildLimit + ".");
         numberTotalBuildingsWanted = buildLimit;
      }
      // Don't spam these in early ages.
      if (numberTotalBuildingsWanted > artilleryLimit &&
          age < cAge4 && (buildingPUID == cUnitTypeArtilleryDepot || buildingPUID == cUnitTypeypCastle))
      {
         debugBuildings("   This is a building that produces artillery, it has a max of: " + artilleryLimit + ".");
         numberTotalBuildingsWanted = artilleryLimit;
      }

      // In Imperial we just spam.
      if (age < cAge5 && situationalLimit != -1 && numberTotalBuildingsWanted > situationalLimit)
      {
         debugBuildings("   We want more of this building than our situational limit allows: " + situationalLimit + ".");
         numberTotalBuildingsWanted = situationalLimit;
      }

      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, buildingPUID);
      if (numberTotalBuildingsWanted > 0 && planID >= 0)
      {
         // Don't stack plans.
         debugBuildings("   We already have a build plan going, don't stack them.");
         continue;
      }
      
      buildingQuery = createSimpleUnitQuery(buildingPUID, cMyID, cUnitStateAlive);
      numberBuildings = kbUnitQueryExecute(buildingQuery);
      debugBuildings("   We already have " + numberBuildings + ".");
      
      // If we have enough, bail.
      if (numberBuildings >= numberTotalBuildingsWanted)
      {
         debugBuildings("   We already have enough.");
         continue;
      }

      if (cvOkToForwardBase == true)
      {
         buildForward = (gForwardBaseID >= 0 && getUnitCountByLocation(cUnitTypeLogicalTypeLandMilitary,
            cPlayerRelationEnemyNotGaia, cUnitStateAlive, gForwardBaseLocation, 50.0) <= 2) ||
            (time - lastForwardBaseCheckTime >= 30000 && cDifficultyCurrent >= gDifficultyExpert &&
            aiTreatyActive() == false && gForwardBaseState == cForwardBaseStateNone &&
            (time - gForwardBaseUpTime) >= 600000) &&
            (time >= 1200000);
      }
      
      // Build a new forward base?
      if (buildForward == true && gForwardBaseID < 0)
      {
         location = selectForwardBaseLocation();
         if (location != cInvalidVector)
         {
            planID = aiPlanCreate("Forward " + kbGetProtoUnitName(buildingPUID) + " build plan ", cPlanBuild);
            aiPlanSetVariableInt(planID, cBuildPlanBuildingTypeID, 0, buildingPUID);
            aiPlanSetDesiredPriority(planID, 87);
            if (addBuilderToPlan(planID, buildingPUID, 1) == true)
            {
               // Instead of base ID or areas, use a center position.
               aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, location);
               aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 50.0);
               
               // Weight it to stay very close to center point.
               aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, location);    // Position influence for center.
               aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 50.0); // 100m range.
               aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 100.0);   // 100 points for center.
               aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff.
               // Add position influence for nearby Towers.
               // Don't build anywhere near another Fort.
               aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeFortFrontier);
               aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 50.0);
               aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, -200.0);          // -20 points per fort.
               aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffNone); // Cliff falloff.
               aiPlanSetActive(planID);
               
               gForwardBaseLocation = location;
               gForwardBaseBuildPlan = planID;
               
               // Chat to my allies.
               sendStatement(cPlayerRelationAllyExcludingSelf, cAICommPromptToAllyIWillBuildMilitaryBase, gForwardBaseLocation);
               
               gForwardBaseState = cForwardBaseStateBuilding;
               
               debugBuildings(" ");
               debugBuildings("    BUILDING FORWARD BASE, MOVING DEFEND PLANS TO COVER");
               debugBuildings("    PLANNED LOCATION IS " + gForwardBaseLocation);
               debugBuildings(" ");
            }
            else
            {
               aiPlanDestroy(planID);
               planID = -1;
               buildForward = false;
            }
         }
         else
         {
            buildForward = false;
         }
         lastForwardBaseCheckTime = xsGetTime();
      }
      
      if (planID < 0)
      {
         if (buildForward == true && gForwardBaseID >= 0)
         {
            // If we have forward base, build there.
            planID = createSimpleBuildPlan(buildingPUID, 1, 70, false, cMilitaryEscrowID, gForwardBaseID, 1);
         }
         else
         {
            planID = createSimpleBuildPlan(buildingPUID, 1, 70, false, cMilitaryEscrowID, mainBaseID, 1);
         }
      }
      
      // If we don't have any, set priority to above default.
      if (numberBuildings < 1)
      {
         aiPlanSetDesiredResourcePriority(planID, 60);
      }
      else
      {
         aiPlanSetDesiredResourcePriority(planID, 50);
      }
   }
}

//==============================================================================
// createRepairPlan
//==============================================================================
int createRepairPlan(int pri = 50)
{
   // Check if we're under attack.
   if (gDefenseReflexBaseID == kbBaseGetMainID(cMyID))
   {
      return -1;
   }
   
   int buildingQueryID = createSimpleUnitQuery(cUnitTypeBuilding, cMyID, cUnitStateAlive);
   int buildingID = -1;
   int buildingToRepair = -1;
   int buildingTypeID = -1;
   int planID = -1;
   
   int numberFound = kbUnitQueryExecute(buildingQueryID);
   for (i = 0; < numberFound)
   {
      // search for important buildings, this list seems to be wildly incomplete.
      buildingID = kbUnitQueryGetResult(buildingQueryID, i);
      buildingTypeID = kbUnitGetProtoUnitID(buildingID);
      if ((buildingTypeID == cUnitTypeFortFrontier) || (buildingTypeID == cUnitTypeFactory) || (buildingTypeID == cUnitTypeypDojo) ||
         (buildingTypeID == cUnitTypeTownCenter) || (buildingTypeID == cUnitTypedeSPCCommandPost) || (buildingTypeID == cUnitTypeTradingPost))
      {
         if (kbUnitGetHealth(buildingID) < 0.75)
         {
            buildingToRepair = buildingID;
            break;
         }
      }
   }
   
   if (buildingToRepair == -1)
   {
      for (i = 0; < numberFound)
      {
         buildingID = kbUnitQueryGetResult(buildingQueryID, i);
         if (kbUnitGetHealth(buildingID) < 0.5)
         {
            buildingToRepair = buildingID;
            break;
         }
      }
   }
   
   if (buildingToRepair == -1)
   {
      return -1;
   }
   
   debugBuildings("Creating repair plan for building ID " + buildingToRepair);
   planID = aiPlanCreate(kbGetProtoUnitName(kbUnitGetProtoUnitID(buildingToRepair)) +
      " Repair " + buildingToRepair, cPlanRepair);
   
   if (planID < 0)
   {
      debugBuildings("Failed to create simple repair plan for " + buildingID);
      return -1;
   }
   else
   {
      aiPlanSetVariableInt(planID, cRepairPlanTargetID, 0, buildingToRepair);
      aiPlanSetVariableBool(planID, cRepairPlanPersistent, 0, false);
      aiPlanSetDesiredResourcePriority(planID, pri);
      aiPlanSetActive(planID);
   }
   return planID;
}

//==============================================================================
// repairManager
//==============================================================================
rule repairManager
inactive
minInterval 20
{
   if (aiPlanGetIDByIndex(cPlanRepair, -1, true, 0) < 0)
   {
      createRepairPlan(50);
   }
}

//==============================================================================
// townCenterConstructionMonitor
// Let's keep these alive right.
//==============================================================================
rule townCenterConstructionMonitor
inactive
minInterval 15
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule townCenterConstructionMonitor ---");

   // Check if we are already building one.
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeTownCenter) >= 0)
   {
      debugBuildings("We already have a Town Center build plan active, don't stack them.");
      return;
   }

   int numTownCenters = kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateAlive);
   int numWantedTownCenters = 1;
   int mainBaseID = kbBaseGetMainID(cMyID);
   int planID = -1;
   int age = kbGetAge();
   if (age == cAge3)
   {
      numWantedTownCenters = selectByDifficulty(1, 1, 1, 2, 2, 2);
   }
   else if (age >= cAge4)
   {
      numWantedTownCenters = selectByDifficulty(1, 1, 1, 2, 3, 3);
   }
   if (cvNumMaxTownCenters >= 0 && numWantedTownCenters > cvNumMaxTownCenters)
   {
      numWantedTownCenters = cvNumMaxTownCenters;
   }
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypeTownCenter);
   if (numWantedTownCenters > buildLimit)
   {
      numWantedTownCenters = buildLimit;
   }
   debugBuildings("We have " + numTownCenters + " Town Centers and want a total of: " + numWantedTownCenters + ".");
   if (numTownCenters >= numWantedTownCenters)
   {
      debugBuildings("We have enough Town Centers, quiting.");
      return;
   }

   if (numTownCenters == 0)
   {
      debugBuildings("We have no Town Centers! Build one in all haste.");
      if (mainBaseID == -1)
      {
         // Now we're in real trouble, no more base to rebuild from.
         int builderID = getUnit(gEconUnit);
         if (builderID == -1)
         {
            builderID = getUnit(cUnitTypeUnit);
         }
         if (builderID == -1)
         {
            debugBuildings("We have no base/units to use for Town Center orientation, we're doomed.");
            return;
         }
         planID = createLocationBuildPlan(cUnitTypeTownCenter, 1, 99, false, cEconomyEscrowID, kbUnitGetPosition(builderID), 5);
         aiPlanSetDesiredResourcePriority(planID, 99);
         return;
      }
      planID = createSimpleBuildPlan(cUnitTypeTownCenter, 1, 99, false, cEconomyEscrowID, mainBaseID, 5);
      aiPlanSetDesiredResourcePriority(planID, 99);
      return;
   }

   // Now we're building additional Town Centers, they get some more conditions.
   bool shouldBuild = false;
   bool forceDontBuild = false;
   if (gDefensivelyOverrun == false)
   {
      if (cMyCiv == cCivOttomans)
      {
         debugBuildings("We're Ottomans, build one more Town Center for our automatic spawning to really kick off.");
         shouldBuild = true;
      }
      if (shouldBuild == false && (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000))
      {
         debugBuildings("We're still in treaty for a while, get some more Town Centers going.");
         shouldBuild = true;
      }

      // START taking force into account.
      if (age == cAge3 && btRushBoom >= 0.0)
      {
         forceDontBuild = true;
      }

      if (shouldBuild == false && forceDontBuild == false)
      {
         if (shouldBuild == false)
         {
            float maxEcoPop = aiGetEconomyPop();
            if (maxEcoPop > 0.0)
            {
               float currentEcoPop = aiGetCurrentEconomyPop();
               // If we have enough eco to gather a bit but not at all where we want to be, we get another one.
               if ((currentEcoPop / maxEcoPop > 0.2) && (currentEcoPop / maxEcoPop < 0.6))
               {
                  debugBuildings("We have too few economic pop, need more Town Centers to solve that.");
                  shouldBuild = true;
               }
            }
         }
         if (shouldBuild == false && kbResourceGet(cResourceWood) > 1500)
         {
            debugBuildings("We have a lot of wood lying around, get a Town Center with it.");
            shouldBuild = true;
         }
      }
   }

   if (shouldBuild == true)
   {
      planID = createSimpleBuildPlan(cUnitTypeTownCenter, 1, 50, false, cEconomyEscrowID, mainBaseID, 5);
      aiPlanSetDesiredResourcePriority(planID, 60);
   }
   else
   {
      debugBuildings("We don't meet the requirements for building another Town Center.");
   }
}

//==============================================================================
// dockConstructionMonitor
// See if we need a Dock.
//==============================================================================
rule dockConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule dockConstructionMonitor ---");

   if (gMapHasWater == false)
   {
      debugBuildings("This map has no water, disabling.");
      xsDisableRule("dockConstructionMonitor");
      return;
   }
   if (gGoodFishingMap == false && gIslandMap == false)
   {
      debugBuildings("This map has no fish and has no islands, disabling.");
      xsDisableRule("dockConstructionMonitor");
      return;
   }
   if (cvOkToFish == false && cvOkToTrainNavy == false)
   {
      debugBuildings("Our current CVs don't allow fishing nor training navy, no need for a Dock.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new " + kbGetProtoUnitName(gDockUnit) + " build plan.");
      return;
   }

   // Check if we are already building one.
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gDockUnit) >= 0)
   {
      debugBuildings("We already have a Dock build plan active, don't stack them.");
      return;
   }

   int dockCount = kbUnitCount(cMyID, gDockUnit, cUnitStateABQ);
   int wantedDockCount = 0;
   if (kbGetAge() <= cAge2)
   {
      // We only build a Dock in Commerce if we have need for it for other systems.
      if (gTimeToFish == true || gStartOnDifferentIslands == true)
      {
         wantedDockCount = selectByDifficulty(1, 1, 1, 2, 2, 2);
      }
      // else, remain on 0 wanted in Commerce.
   }
   else
   {
      wantedDockCount = selectByDifficulty(1, 1, 2, 2, 3, 3);
   }
   debugBuildings("We want " + wantedDockCount + " " + kbGetProtoUnitName(gDockUnit) + ", and currently have: " + dockCount + ".");
   if (wantedDockCount <= dockCount)
   {
      return;
   }

   int planID = createSimpleBuildPlan(gDockUnit, 1);
   if (dockCount == 0)
   {
      aiPlanSetDesiredResourcePriority(planID, 60);
   }
}

//==============================================================================
// marketConstructionMonitor
// Always keep 1 Market alive.
//==============================================================================
rule marketConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule marketConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   static bool didExplorationAgeCheck = false;
   static bool buildMarketInExploration = false;
   int age = kbGetAge();
   if (didExplorationAgeCheck == false)
   {
      didExplorationAgeCheck = true;
      // 50% chance to build one in Exploration.
      buildMarketInExploration = aiRandInt(2) == 1;
      if (cMyCiv == cCivDEItalians)
      {
         buildMarketInExploration = true; // Have something for the Architect to do.
      }
      if (isHouseBoomingCiv() == true)
      {
         // Need the wood for the early Houses.
         buildMarketInExploration = false;
      }
      if (age == cAge1)
      {
         debugBuildings("We want to build a " + kbGetProtoUnitName(gMarketUnit) + ": " + buildMarketInExploration + ".");
      }
   }
   if (kbUnitCount(cMyID, gMarketUnit, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(gMarketUnit) + " alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gMarketUnit) >= 0)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(gMarketUnit) + " build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new " + kbGetProtoUnitName(gMarketUnit) + " build plan.");
      return;
   }

   if (age == cAge1 && buildMarketInExploration == false)
   {
      return;
   }
   
   createSimpleBuildPlan(gMarketUnit, 1, 50, false, cEconomyEscrowID, mainBaseID);
   buildMarketInExploration = false; // Don't potentially rebuild it after it died.
}

//==============================================================================
// livestockMarketConstructionMonitor
// Build markets to keep up with available cattle.
//==============================================================================
rule livestockMarketConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule livestockMarketConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeLivestockMarket) >= 0)
   {
      debugBuildings("We already have a Livestock Market build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Livestock Market build plan.");
      return;
   }

   float numHerdables = kbUnitCount(cMyID, cUnitTypeHerdable, cUnitStateAlive);
   numHerdables += 2.0; // Always forecast us getting more herdables, and this also forces us to always have at least 1 Livestock Market.
   int numMarkets = kbUnitCount(cMyID, cUnitTypedeLivestockMarket, cUnitStateAlive);
   int numWantedMarkets = ceil(numHerdables / 10.0);
   debugBuildings("numHerdables: " + numHerdables + ", numMarkets: " + numMarkets + ", numWantedMarkets: " + numWantedMarkets + ".");
   if (numMarkets >= numWantedMarkets)
   {
      debugBuildings("We already have enough Livestock Markets alive.");
      return;
   }

   createSimpleBuildPlan(cUnitTypedeLivestockMarket, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// sacredFieldConstructionMonitor
// Build Sacred Fields to keep up with available herdables.
//==============================================================================
rule sacredFieldConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   debugBuildings("--- Running rule sacredFieldConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeypSacredField) >= 0)
   {
      debugBuildings("We already have a Sacred Field build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Sacred Field build plan.");
      return;
   }

   float numHerdables = kbUnitCount(cMyID, cUnitTypeHerdable, cUnitStateAlive);
   int numSacredFields = kbUnitCount(cMyID, cUnitTypeypSacredField, cUnitStateAlive);
   int numWantedSacredFields = ceil(numHerdables / 10.0);
   debugBuildings("numHerdables: " + numHerdables + ", numSacredFields: " + numSacredFields + ", numWantedSacredFields: " +
      numWantedSacredFields + ".");
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypeypSacredField);
   if (numWantedSacredFields > buildLimit)
   {
      debugBuildings("We want to have more Sacred Fields than our BL allows, capping at " + buildLimit + ".");
      numWantedSacredFields = buildLimit;
   }
   if (numSacredFields >= numWantedSacredFields)
   {
      debugBuildings("We already have enough Sacred Fields alive.");
      return;
   }

   createSimpleBuildPlan(cUnitTypeypSacredField, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// saloonConstructionMonitor
// Always keep 1 Saloon alive.
//==============================================================================
rule saloonConstructionMonitor
inactive
minInterval 60
{
   int saloonPUID = -1;
   if ((cMyCiv == cCivDEItalians) || (cMyCiv == cCivSicilians))
   {
      saloonPUID = cUnitTypedeLombard;
   }
   else if (civIsEuropean() == true)
   {
      saloonPUID = cUnitTypedeTavern;
   }
   else if ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans))
   {
      saloonPUID = cUnitTypeSaloon;
   }
   else if (civIsAsian() == true)
   {
      saloonPUID = cUnitTypeypMonastery;
   }
   else
   {
      debugBuildings("We have no Saloon like building as this civ, disabling saloonConstructionMonitor.");
      xsDisableRule("saloonConstructionMonitor");
      return;
   }

   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule saloonConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, saloonPUID, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(saloonPUID) + " alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, saloonPUID) >= 0)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(saloonPUID) + " build plan going, BL of 1.");
      return;
   }
   if (aiTreatyGetEnd() > xsGetTime() + 5 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't build this yet.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new " + kbGetProtoUnitName(saloonPUID) + " build plan.");
      return;
   }

   createSimpleBuildPlan(saloonPUID, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// churchConstructionMonitor
// Always keep 1 Church alive.
//==============================================================================
rule churchConstructionMonitor
inactive
minInterval 60
{
   int churchPUID = -1;
   if (cMyCiv == cCivDEItalians)
   {
      churchPUID = cUnitTypedeBasilica;
   }
   else if (cMyCiv == cCivDEMexicans)
   {
      churchPUID = cUnitTypedeCathedral;
   }
   else if (cMyCiv == cCivDEPolish)
   {
      churchPUID = cUnitTypedeChurchPolish;
   }
   else if (cMyCiv == cCivDEDanish)
   {
      churchPUID = cUnitTypeDanishChurch;
   }
   else if (cMyCiv == cCivGeorgians || cMyCiv == cCivArmenians)
   {
      churchPUID = cUnitTypeFortifiedChurch;
   }
   else if (cMyCiv == cCivEgyptians || cMyCiv == cCivMoroccans)
   {
      churchPUID = cUnitTypeAfricanMosque;
   }
   else if (civIsEuropean() == true)
   {
      churchPUID = cUnitTypeChurch;
   }
   else
   {
      debugBuildings("We have no Church like building as this civ, disabling churchConstructionMonitor.");
      xsDisableRule("churchConstructionMonitor");
      return;
   }

   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule churchConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, churchPUID, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(churchPUID) + " alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, churchPUID) >= 0)
   {
      debugBuildings("We already have a " + kbGetProtoUnitName(churchPUID) + " build plan going, BL of 1.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new " + kbGetProtoUnitName(churchPUID) + " build plan.");
      return;
   }

   int planID = createSimpleBuildPlan(churchPUID, 1, 50, false, cEconomyEscrowID, mainBaseID);
   if (cMyCiv == cCivOttomans &&
      (kbGetBuildLimit(cMyID, cUnitTypeSettler) - kbUnitCount(cMyID, cUnitTypeSettler, cUnitStateABQ) <= 5))
   {
      aiPlanSetDesiredResourcePriority(planID, 70);
   }
}

//==============================================================================
// bankConstructionMonitor
// Build Banks as our BL/difficulty allows.
//==============================================================================
rule bankConstructionMonitor
inactive
minInterval 15
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule bankConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeBank) >= 0)
   {
      debugBuildings("We already have a Bank build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Bank build plan.");
      return;
   }
   if (aiPlanGetIsIDValid(gAgeUpResearchPlan) == true && aiPlanGetActualResourcePriority(gAgeUpResearchPlan) > 50)
   {
      debugBuildings("We want to age up with high prio, don't spend so much gold on Banks.");
      return;
   }

   int age = kbGetAge();
   int numBanksWanted = selectByDifficulty(1, 1, 1, 2, 2, 2);
   if (age == cAge3)
   {
      numBanksWanted = selectByDifficulty(1, 1, 2, 3, 3, 3);
   }
   else if (age == cAge4)
   {
      numBanksWanted = selectByDifficulty(1, 1, 3, 4, 5, 5);
   }
   else if (age == cAge5)
   {
      numBanksWanted = selectByDifficulty(1, 2, 3, 5, 7, 7);
   }
   if (btRushBoom < 0.0)
   {
      numBanksWanted++;
   }
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypeBank);
   if (numBanksWanted > buildLimit)
   {
      numBanksWanted = buildLimit;
   }
   
   int currentBankCount = kbUnitCount(cMyID, cUnitTypeBank, cUnitStateAlive);
   debugBuildings("We want " + numBanksWanted + " Banks and already have: " + currentBankCount + ".");
   if (currentBankCount >= numBanksWanted)
   {
      debugBuildings("We already have enough Banks alive.");
      return;
   }

   createSimpleBuildPlan(cUnitTypeBank, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// consulateConstructionMonitor
// Always keep 1 Consulate alive.
//==============================================================================
rule consulateConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToBuildConsulate == false)
   {
      return;
   }

   debugBuildings("--- Running rule consulateConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeypConsulate, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a Consulate alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeypConsulate) >= 0)
   {
      debugBuildings("We already have a Consulate build plan going, BL of 1.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Consulate build plan.");
      return;
   }

   createSimpleBuildPlan(cUnitTypeypConsulate, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// fixedGunConstructionMonitor
// This is just for fun right.
//==============================================================================
rule fixedGunConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToFortify == false)
   {
      return;
   }

   debugBuildings("--- Running rule fixedGunConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   int numFixedGunsAlive = kbUnitCount(cMyID, cUnitTypedeMalteseGun, cUnitStateAlive);
   int numWantedFixedGuns = selectByDifficulty(0, 0, 0, 1, 1, 2);
   if (numFixedGunsAlive >= numWantedFixedGuns)
   {
      debugBuildings("We already have enough Fixed Guns alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeMalteseGun) >= 0)
   {
      debugBuildings("We already have a Fixed Gun build plan going.");
      return;
   }
   if (aiGetFallenExplorerID() >= 0)
   {
      debugBuildings("Our Explorer is dead, can't build a Fixed Gun now.");
      return;
   }
   if (aiTreatyGetEnd() > xsGetTime() + 5 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't build this yet.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Fixed Gun build plan.");
      return;
   }

   createSimpleBuildPlan(cUnitTypedeMalteseGun, 1, 90, false, cMilitaryEscrowID, mainBaseID);
}

//==============================================================================
// arsenalConstructionMonitor
// Keep 1 Arsenal alive if we still need to get upgrades.
//==============================================================================
rule arsenalConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule arsenalConstructionMonitor ---");
   
   if (xsIsRuleEnabled("arsenalUpgradeMonitor") == false &&
       xsIsRuleEnabled("advancedArsenalUpgradeMonitor") == false)
   {
      debugBuildings("The Arsenal upgrade rules aren't active anymore, take that as we don't need an Arsenal anymore.");
      xsDisableRule("arsenalConstructionMonitor");
      return;
   }

   static int africanWagonMaintainPlan = -1;

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeArsenal, cUnitStateAlive) >= 1)
   {
      if (aiPlanGetIsIDValid(africanWagonMaintainPlan) == true)
      {
         aiPlanDestroy(africanWagonMaintainPlan);
      }
      debugBuildings("We already have an Arsenal alive.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Arsenal build plan.");
      return;
   }
   // We only want an Arsenal when we're 10 minutes away from Treaty ending.
   if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't get an Arsenal yet.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeArsenal) >= 0 ||
       aiPlanGetIDByTypeAndVariableType(cPlanTrain, cTrainPlanUnitType, cUnitTypedeTrainArsenalWagon) >= 0)
   {
      debugBuildings("We already have an Arsenal build plan going, don't need multiple.");
      return;
   }

   if (civIsEuropean() == true)
   {
      createSimpleBuildPlan(cUnitTypeArsenal, 1, 50, false, cEconomyEscrowID, mainBaseID);
   }
   else if (cMyCiv == cCivBohemians)
   {
      createSimpleBuildPlan(cUnitTypeBohemianMuseum, 1, 50, false, cEconomyEscrowID, mainBaseID);
   }
   else
   {
      africanWagonMaintainPlan = createSimpleMaintainPlan(cUnitTypedeTrainArsenalWagon, 1, true, mainBaseID, 1);
      debugBuildings("Started a maintain plan for the wagon that can build our Arsenal.");
   }
}

//==============================================================================
// communityPlazaConstructionMonitor
// Always keep 1 Community Plaza alive.
//==============================================================================
rule communityPlazaConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule communityPlazaConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeCommunityPlaza, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a Community Plaza alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeCommunityPlaza) >= 0)
   {
      debugBuildings("We already have a Community Plaza build plan going, BL of 1.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Community Plaza build plan.");
      return;
   }

   createSimpleBuildPlan(cUnitTypeCommunityPlaza, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// mountainMonasteryConstructionMonitor
// We need these for our Influence.
//==============================================================================
rule mountainMonasteryConstructionMonitor
inactive
minInterval 15
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule mountainMonasteryConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeMountainMonastery) >= 0)
   {
      debugBuildings("We already have a Mountain Monastery build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Mountain Monastery build plan.");
      return;
   }

   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypedeMountainMonastery);
   // This num wanted doesn't end up being our total, it just means the max amount of "useful" ones we can have at a time.
   int numWantedMonasteries = selectByDifficulty(1, 1, 2, 2, 3, 3);
   if (numWantedMonasteries > buildLimit)
   {
      numWantedMonasteries = buildLimit;
   }
   int queryID = createSimpleUnitQuery(cUnitTypedeMountainMonastery, cMyID, cUnitStateABQ);
   int numMMQuery = kbUnitQueryExecute(queryID);
   int currentMMAmount = kbUnitCount(cMyID, cUnitTypedeMountainMonastery, cUnitStateABQ);
   int monasteryToDelete = -1;
   int usefulMMAmount = 0;
   for (int i = 0; i < numMMQuery; i++)
   {
      int mmID = kbUnitQueryGetResult(queryID, i);
      if (getUnitByLocation(cUnitTypeAbstractMine, 0, cUnitStateAlive, kbUnitGetPosition(mmID), 5.0) > 0)
      {
         debugBuildings("Mountain Monastery " + mmID + " has a mine beneath it, it's good.");
         usefulMMAmount++;
      }
      else
      {
         debugBuildings("Mountain Monastery " + mmID + " has no mine beneath it, can potentially delete.");
         monasteryToDelete = mmID;
      }
   }

   debugBuildings("We want " + numWantedMonasteries + " Mountain Monasteries and currently have " + usefulMMAmount + " useful ones.");
   if (usefulMMAmount >= numWantedMonasteries)
   {
      debugBuildings("We already have enough Mountain Monasteries.");
      return;
   }

   // Search for a mine we're gathering from that has enough gold left, unless if we have 0 MM currently.
   int numGoldPlans = aiPlanGetNumberByTypeAndVariableType(cPlanGather, cGatherPlanResourceType, cResourceGold, true);
   for (i = 0; i < numGoldPlans; i++)
   {
      int planID = aiPlanGetIDByTypeAndVariableType(cPlanGather, cGatherPlanResourceType, cResourceGold, true, i);
      int kbResourceID = aiPlanGetVariableInt(planID, cGatherPlanKBResourceID, 0);
      if (kbResourceID == -1 || kbResourceGetNumberUnits(kbResourceID) == 0)
      {
         continue;
      }
      int goldMineID = kbResourceGetUnit(kbResourceID, 0);
      vector minePosition = kbUnitGetPosition(goldMineID);
      if (getUnitCountByLocation(cUnitTypedeMountainMonastery, cMyID, cUnitStateAlive, minePosition, 10.0) == 0)
      {
         float goldLeft = kbUnitGetResourceAmount(goldMineID, cResourceGold);
         // If we have 0 MM we just build it anyway, get some value.
         if (goldLeft < 500.0 && currentMMAmount == 0)
         {
            debugBuildings("The mine associated with " + aiPlanGetName(planID) + " doesn't have enough gold left.");
            continue;
         }

         if (currentMMAmount >= buildLimit)
         {
            if (monasteryToDelete == -1)
            {
               aiEchoWarning("Flaw in the logic.");
               return;
            }
            else
            {
               debugBuildings("Deleting Mountain Monastery " + monasteryToDelete + " because we need the BL back for another mine.");
               aiTaskUnitDelete(monasteryToDelete);
            }
         }

         int buildPlanID = aiPlanCreate("Build Plan for 1 Mountain Monastery", cPlanBuild, -1);
         debugBuildings("Creating a Mountain Monastery build plan for " + aiPlanGetName(planID) + ", named: " +
            aiPlanGetName(buildPlanID) + ".");
         aiPlanSetVariableInt(buildPlanID, cBuildPlanBuildingTypeID, 0, cUnitTypedeMountainMonastery);
         aiPlanSetDesiredPriority(buildPlanID, 60);
         aiPlanSetVariableInt(buildPlanID, cBuildPlanSocketID, 0, goldMineID);
         addBuilderToPlan(buildPlanID, cUnitTypedeMountainMonastery, 1);
         aiPlanSetActive(buildPlanID, true);
         return;
      }
      else
      {
         debugBuildings("We already have a Mountain Monastery for " + aiPlanGetName(planID) + ".");
      }
   }

   if (currentMMAmount == 0)
   {
      debugBuildings("We didn't find a valid mine to place a Mountain Monastery on, but we currently have 0 of them and " +
         "need at least one for upgrades.");
      createSimpleBuildPlan(cUnitTypedeMountainMonastery, 1, 60, true, cEconomyEscrowID, mainBaseID, 1);
   }
}

//==============================================================================
// granaryConstructionMonitor
// Granaries are free, place them near our hunting.
//==============================================================================
rule granaryConstructionMonitor
inactive
minInterval 15
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule granaryConstructionMonitor ---");

   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeGranary) >= 0)
   {
      debugBuildings("We already have a Granary build plan going, don't stack them.");
      return;
   }

   int numHuntPlans = aiPlanGetNumberByTypeAndVariableType(cPlanGather, cGatherPlanResourceSubType, cAIResourceSubTypeHunt, true);
   for (int i = 0; i < numHuntPlans; i++)
   {
      int planID = aiPlanGetIDByTypeAndVariableType(cPlanGather, cGatherPlanResourceSubType, cAIResourceSubTypeHunt, true, i);
      int kbResourceID = aiPlanGetVariableInt(planID, cGatherPlanKBResourceID, 0);
      if (kbResourceID == -1 || kbResourceGetNumberUnits(kbResourceID) == 0)
      {
         continue;
      }
      vector huntPosition = kbUnitGetPosition(kbResourceGetUnit(kbResourceID, 0));
      if (getUnitCountByLocation(cUnitTypedeGranary, cMyID, cUnitStateAlive, huntPosition, 25.0) == 0)
      {
         // Try to not build over the dead hunt...
         vector buildPosition = xsVectorSet(xsVectorGetX(huntPosition) + 5.0, 0.0, xsVectorGetZ(huntPosition) + 5.0);
         createLocationBuildPlan(cUnitTypedeGranary, 1, 100, true, -1, buildPosition, 1);
         return;
      }
      else
      {
         debugBuildings("We already have a Granary for " + aiPlanGetName(planID) + ".");
      }
   }

   // At some point we want to disable Granary building for hunt since there just won't be any hunt left.
   // It should be after we've started farming and haven't seen a hunt plan pop up in quite some time.
   static int noHuntCounter = 0;
   if (gTimeToFarm == true && numHuntPlans == 0)
   {
      noHuntCounter++;
      // 5 Minutes no hunt.
      if (noHuntCounter == 20)
      {
         debugBuildings("We've started to farm, our farm construction logic will make new Granaries for us instead.");
         xsDisableRule("granaryConstructionMonitor");
      }
   }
   else
   {
      noHuntCounter = 0;
   }
}

//==============================================================================
// palaceConstructionMonitor
// Build Palaces for defence and military training.
// For Hausa we really need these for influence as well.
//==============================================================================
rule palaceConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule palaceConstructionMonitor ---");
   if (cMyCiv == cCivDEEthiopians && aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      debugBuildings("We're early in treaty and are Ethiopians, don't need a Palace yet.");
      return;
   }

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedePalace) >= 0)
   {
      debugBuildings("We already have a Palace build plan going, don't stack them.");
      return;
   }
   if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't build this yet.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Palace build plan.");
      return;
   }

   int age = kbGetAge();
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypedePalace);
   int numWantedPalaces = 1;
   if (age == cAge3)
   {
      numWantedPalaces = selectByDifficulty(1, 1, 2, 2, 2, 2);
   }
   else if (age >= cAge4)
   {
      numWantedPalaces = selectByDifficulty(1, 1, 2, 3, 3, 3);
   }
   if (cMyCiv == cCivDEHausa && cDifficultyCurrent >= gDifficultyExpert)
   {
      numWantedPalaces++;
   }
   
   if (numWantedPalaces > buildLimit)
   {
      numWantedPalaces = buildLimit;
   }
   int currentPalaceAmount = kbUnitCount(cMyID, cUnitTypedePalace, cUnitStateAlive);
   debugBuildings("We want " + numWantedPalaces + " Palaces and currently have " + currentPalaceAmount + ".");
   if (currentPalaceAmount >= numWantedPalaces)
   {
      debugBuildings("We already have enough Palaces.");
      return;
   }

   createSimpleBuildPlan(cUnitTypedePalace, 1, 50, false, -1, mainBaseID, 2);
}

//==============================================================================
// universityConstructionMonitor
// Build Universities next to Palaces
//==============================================================================
rule universityConstructionMonitor
inactive
minInterval 40
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule universityConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeUniversity) >= 0)
   {
      debugBuildings("We already have a University build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new University build plan.");
      return;
   }

   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypedeUniversity);
   int numWantedUniversities = kbUnitCount(cMyID, cUnitTypedePalace, cUnitStateAlive);
   if (numWantedUniversities > buildLimit)
   {
      numWantedUniversities = buildLimit;
   }
   int currentUniversityAmount = kbUnitCount(cMyID, cUnitTypedeUniversity, cUnitStateAlive);
   debugBuildings("We want " + numWantedUniversities + " Universities and currently have " + currentUniversityAmount + ".");
   if (currentUniversityAmount >= numWantedUniversities)
   {
      debugBuildings("We already have enough Universities.");
      return;
   }

   createSimpleBuildPlan(cUnitTypedeUniversity, 1, 50, false, -1, mainBaseID, 2);
}

//==============================================================================
// nativeEmbassyConstructionMonitor
// Decide if we should have a Native Embassy alive.
//==============================================================================
rule nativeEmbassyConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToBuild == false || cvOkToBuildNativeEmbasse == false)
   {
      return;
   }

   debugBuildings("--- Running rule nativeEmbassyConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeNativeEmbassy, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a Native Embassy alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeNativeEmbassy) >= 0)
   {
      debugBuildings("We already have a Native Embassy build plan going, don't stack them.");
      return;
   }
   if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't build this yet.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Native Embassy build plan.");
      return;
   }

   int age = kbGetAge();
   bool build = false;
   if (xsArrayGetSize(kbVPSiteQuery(cVPNative, cMyID, cVPStateCompleted)) > 0)
   {
      build = true;
   }
   else if (civIsNative() == true && age >= cAge3) // Artillery and Outlaws/Mercs.
   {
      build = true;
   }
   if (build == false)
   {
      debugBuildings("We don't want to build a Native Embassy at this point.");
      return;
   }

   createSimpleBuildPlan(cUnitTypeNativeEmbassy, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// towerManager
// Tries to maintain as many gTowerUnit as gNumTowers / gCommandNumTowers / cvMaxTowers says.
// updateWantedTowers() takes care of setting gNumTowers.
//==============================================================================
rule towerManager
inactive
minInterval 40
{
   if (cvOkToFortify == false)
   {
      return;
   }

   debugBuildings("--- Running rule towerManager ---");

   // We only start buildings Towers when we're 5 minutes away from Treaty ending.
   if (aiTreatyGetEnd() > xsGetTime() + 5 * 60 * 1000)
   {
      debugBuildings("We're not close enough to treaty ending for us to consider building " + kbGetProtoUnitName(gTowerUnit) + "s.");
      return;
   }
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   
   int towersWanted = 0;
   if (cvMaxTowers >= 0) // The control variable takes precendence over everything.
   {
      towersWanted = cvMaxTowers;
      debugBuildings("We have a cvMaxTowers of: " + cvMaxTowers + ".");
   }
   else
   {
      // Has a command been set by the commHandler? Use that amount then.
      if (gTowerCommandActive == true)
      {
         towersWanted = gCommandNumTowers;
         debugBuildings("We have a command active from the player for Towers, amount: " + gCommandNumTowers + ".");
      }
      else
      {
         towersWanted = gNumTowers;
      }
   }
   
   int buildLimit = kbGetBuildLimit(cMyID, gTowerUnit);
   // Safety check, this should never fire basically.
   if (towersWanted > buildLimit)
   {
      towersWanted = buildLimit;
   }
   debugBuildings("We want " + towersWanted + " " + kbGetProtoUnitName(gTowerUnit) + "s");
   
   // Don't make any more Tower build plans if we're already at our calculated limit.
   if (kbUnitCount(cMyID, gTowerUnit, cUnitStateABQ) >= towersWanted)
   {
      debugBuildings("We already have enough " + kbGetProtoUnitName(gTowerUnit) + "s.");
      return;
   }
   
   // We're still missing 1 or more Towers and we don't have a build plan active so create one.
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gTowerUnit) >= 0)
   {
      debugBuildings("We already have a build plan active for " + kbGetProtoUnitName(gTowerUnit) + "s, don't stack them.");
      return;
   }
   createSimpleBuildPlan(gTowerUnit, 1, 50, false, cMilitaryEscrowID, mainBaseID);
}

//==============================================================================
/* updateWantedTowers
   Calculate how many Towers (using the word Towers for Castles here too)
   we want for this age using the btOffenseDefense variable to set up the initial values.
   Some gTowerUnit are also military production buildings like War Huts so the
   values below aren't a guaranteed maximum for those kinds of civs.
   And shipments of Towers can push us above these limits too of course. */
//==============================================================================
void updateWantedTowers()
{
   int age = kbGetAge();
   int buildLimit = kbGetBuildLimit(cMyID, gTowerUnit);
   
   if (age == cvMaxAge)
   {
      gNumTowers = buildLimit; // Just max out on Towers in Imperial/max allowed age.
                               // We will reduce this on lower difficulties of course.
   }
   else if (age == cAge2) // Set up our begin values when we're in the Commerce Age.
   {
      if (btOffenseDefense >= 0.0)
      {
         gNumTowers = 0; // We remain at 0 Towers in Commerce if we're not defensively orientated.
      }
      else if (btOffenseDefense >= -0.5) // Between -0.5 and 0.0
      {
         gNumTowers = civIsAsian() == true ? 1 : 2;
      }
      else // btOffenseDefense between -0.5 and -1.0
      {
         gNumTowers = civIsAsian() == true ? 2 : 3;
      }
   }
   else // Fortress / Industrial.
   {
      gNumTowers += civIsAsian() == true ? 1 : 2; // Add 1/2 Towers to our previous value.
   }
   
   // Impose some limits based on difficulty, Hardest and Extreme just go full out.
   if (cDifficultyCurrent <= cDifficultyEasy) // Easy / Standard.
   {
      if (gNumTowers > 2)
      {
         gNumTowers = 2;
      }
   }
   else if (cDifficultyCurrent <= cDifficultyHard) // Moderate / Hard.
   {
      if (gNumTowers > 4)
      {
         gNumTowers = 4;
      }
   }
   if (kbTechGetStatus(cTechDEHCExtensiveFortificationsEuropean) == cTechStatusActive)
   {
      gNumTowers += selectByDifficulty(1, 1, 2, 3, 4, 5);
   }
   
   // Safety check.
   if (gNumTowers > buildLimit)
   {
      gNumTowers = buildLimit;
   }
}

//==============================================================================
/* tradingPostConstructionMonitor
   Decide if we need to build a Trading Post. The minInterval instantly gets 
   set to a higher value, we just want to run this once ASAP.
*/
//==============================================================================
rule tradingPostConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToAllyNatives == false && cvOkToClaimTrade == false)
   {
      return;
   }

   debugBuildings("--- Running rule tradingPostConstructionMonitor ---");

   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeTradingPost) >= 0)
   {
      debugBuildings("We already have a Trading Post build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're defensively overrun, don't start a new Trading Post build plan.");
      return;
   }
   
   int numberBuildingsFound = -1;
   int unitID = -1;
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   vector mainBaseLocation = kbBaseGetLocation(cMyID, mainBaseID);
   int mainAreaGroup = kbAreaGroupGetIDByPosition(mainBaseLocation);
   int socketAreaGroup = -1;
   int socketID = -1;
   int time = xsGetTime();
   vector socketPosition = cInvalidVector;
   float distancePenalty = 0.0;
   int bestTradeSocketID = -1;
   int bestTradeDistancePenalty = 99.99;
   int bestNativeSocketID = -1;
   int bestNativeDistancePenalty = 99.99;
   bool earlyTrade = false;
   
   static int enemyQuery = -1;
   if (enemyQuery < 0)
   {
      enemyQuery = kbUnitQueryCreate("tradingPostEnemyQuery");
      kbUnitQuerySetPlayerRelation(enemyQuery, cPlayerRelationEnemyNotGaia);
      kbUnitQuerySetState(enemyQuery, cUnitStateABQ);
      kbUnitQuerySetMaximumDistance(enemyQuery, 30.0);
      kbUnitQuerySetUnitType(enemyQuery, cUnitTypeLogicalTypeBuildingsHasRangedAttack);
   }
   
   int wagonPUID = findWagonToBuild(cUnitTypeTradingPost);
   int wagonID = -1;
   // We found that we have an idle wagon with this PUID, but we still need to get the Wagon's ID.
   if (wagonPUID >= 0)
   {
      int wagonQuery = createSimpleUnitQuery(wagonPUID, cMyID, cUnitStateAlive);
      int wagonsFound = kbUnitQueryExecute(wagonQuery);
      
      for (int k = 0; k < wagonsFound; k++)
      {
         wagonID = kbUnitQueryGetResult(wagonQuery, k);
         if (kbUnitGetPlanID(wagonID) < 0)
         {
            break; // We've found the Wagon we also found inside of findWagonToBuild, this should always hit.
         }
      }
   }

   if ((kbGetAge() == cAge1) && (agingUp() == false))
   {
      // Build an early TP if we have enough wood at start.
      // Exclude Indians because we need wood to continue Villager production.
      // Exclude hous booming civs too since we need that wood.
      // Exclude Chinese because we need early Villages for extra Villagers shipment.
      if (cMyCiv != cCivIndians && cMyCiv != cCivSPCIndians && isHouseBoomingCiv() == false &&
          cMyCiv != cCivChinese && cMyCiv != cCivSPCChinese &&
          isProtoUnitAffordable(cUnitTypeTradingPost) == true ||
          wagonID >= 0)
      {
         earlyTrade = true;
      }
      else
      {
         debugBuildings("We can't claim an early TP, quiting.");
         return;
      }
   }

   bool canClaimNatives = ((time - gLastClaimNativeMissionTime >= (1.0 - btBiasNative) * gClaimNativeMissionInterval) || (wagonID >= 0));
   if (cvOkToAllyNatives == false)
   {
      debugBuildings("CV determined we can't claim native sites.");
      canClaimNatives = false;
   }
   else if (canClaimNatives == false)
   {
      debugBuildings("We can build a native site from: " +
         turnNumberIntoTimeDisplay(gLastClaimNativeMissionTime + ((1.0 - btBiasNative) * gClaimNativeMissionInterval)) + ".");
   }
   else
   {
      debugBuildings("We're eligible to claim a native site.");
   }
   
   bool canClaimTrade = ((time - gLastClaimTradeMissionTime >= (1.0 - btBiasTrade) * gClaimTradeMissionInterval) || (wagonID >= 0));
   if (cvOkToClaimTrade == false)
   {
      debugBuildings("CV determined we can't claim trade sites.");
      canClaimTrade = false;
   }
   else if (canClaimTrade == false)
   {
      debugBuildings("We can build a native site from: " +
         turnNumberIntoTimeDisplay(gLastClaimTradeMissionTime + ((1.0 - btBiasTrade) * gClaimTradeMissionInterval)) + ".");
   }
   else
   {
      debugBuildings("We're eligible to claim a trade site.");
   }

   debugBuildings("Can claim natives: " + canClaimNatives + ", can claim trade: " + canClaimTrade + ".");
   if (canClaimNatives == false && canClaimTrade == false)
   {
      return;
   }

   int socketQuery = createSimpleUnitQuery(cUnitTypeSocket, cPlayerRelationAny, cUnitStateAny);
   int numberSocketsFound = kbUnitQueryExecute(socketQuery);
   
   for (i = 0; < numberSocketsFound)
   {
      socketID = kbUnitQueryGetResult(socketQuery, i);
      socketPosition = kbUnitGetPosition(socketID);
      debugBuildings("Analyzing Socket: " + socketID + ".");

      // Already claimed, skipping.
      if (getUnitByLocation(cUnitTypeTradingPost, cPlayerRelationAny, cUnitStateABQ, socketPosition, 10.0) >= 0)
      {
         debugBuildings("   It has already been claimed, skipping.");
         continue;
      }
      
      kbUnitQuerySetPosition(enemyQuery, socketPosition);
      kbUnitQueryResetResults(enemyQuery);
      numberBuildingsFound = kbUnitQueryExecute(enemyQuery);
      
      // Skip when there are too many military units around.
      if (numberBuildingsFound >= 1)
      {
         debugBuildings("   Too many enemy buildings that can attack are close, skipping.");
         continue;
      }
      
      // Adjust for distance. If < 100m, leave as is. Over 100m to 400m, penalize 10% per 100m.
      distancePenalty = distance(mainBaseLocation, socketPosition) / 1000.0;
      if (distancePenalty > 0.4)
      {
         distancePenalty = 0.4;
      }
      // Increase penalty by 40% if transporting is required.
      socketAreaGroup = kbAreaGroupGetIDByPosition(socketPosition);
      if (mainAreaGroup != socketAreaGroup)
      {
         distancePenalty += 0.4;
      }
      
      if (kbUnitIsType(socketID, cUnitTypeNativeSocket) == true)
      {
         // No city states here, handled in italianWarsCityStateMonitor.
         if (canClaimNatives == false || kbUnitGetProtoUnitID(socketID) == cUnitTypedeSPCSocketCityState)
         {
            continue;
         }
         else if (distancePenalty < bestNativeDistancePenalty)
         {
            bestNativeSocketID = socketID;
            bestNativeDistancePenalty = distancePenalty;
         }
      }
      else // Trade Route.
      {
         if (canClaimTrade == false)
         {
            continue;
         }
         else if (distancePenalty < bestTradeDistancePenalty)
         {
            bestTradeSocketID = socketID;
            bestTradeDistancePenalty = distancePenalty;
         }
      }
   }
   
   if (bestNativeSocketID == -1 && bestTradeSocketID == -1)
   {
      debugBuildings("We found no suitable socket to claim.");
      return;
   }

   debugBuildings("bestNativeSocketID: " + bestNativeSocketID + ", bestTradeSocketID: " + bestTradeSocketID + ".");

   // Trade takes priority over natives.
   if (bestTradeSocketID >= 0)
   {
      socketID = bestTradeSocketID;
   }
   else if (bestNativeSocketID >= 0)
   {
      socketID = bestNativeSocketID;
   }
   
   int planID = aiPlanCreate("Trading Post Build Plan", cPlanBuild);
   aiPlanSetVariableInt(planID, cBuildPlanBuildingTypeID, 0, cUnitTypeTradingPost);
   aiPlanSetVariableInt(planID, cBuildPlanSocketID, 0, socketID);
   debugBuildings("Created: " + aiPlanGetName(planID) + ".");
   
   if (wagonID >= 0) // We found a Wagon that can construct this Trading Post.
   {
      debugBuildings("Adding " + kbGetProtoUnitName(wagonPUID) + " with ID: " + wagonID +
         " to our plan.");
      aiPlanAddUnitType(planID, wagonPUID, 1, 1, 1);
      aiPlanAddUnit(planID, wagonID);
   }
   else // Check for Heroes if we didn't manage to find a Wagon.
   {
      int heroQuery = createSimpleUnitQuery(cUnitTypeHero, cMyID, cUnitStateAlive);
      int numberHeroesFound = kbUnitQueryExecute(heroQuery);
      int heroPlanID = -1;
      int heroID = -1;
      
      for (int n = 0; n < numberHeroesFound; n++)
      {
         unitID = kbUnitQueryGetResult(heroQuery, n);
         if (unitID < 0)
         {
            continue;
         }
         if (kbProtoUnitCanTrain(kbUnitGetProtoUnitID(unitID), cUnitTypeTradingPost) == false)
         {
            continue;
         }
         heroPlanID = kbUnitGetPlanID(heroID);
         if ((heroPlanID < 0) || (aiPlanGetType(heroPlanID) == cPlanDefend) || (aiPlanGetType(heroPlanID) == cPlanExplore))
         {
            heroID = unitID;
            break;
         }
      }
      
      if (heroID != -1) // We'v found a suitable Hero so add him to the plan.
      {
         debugBuildings("Adding " + kbGetProtoUnitName(kbUnitGetProtoUnitID(heroID)) + " with ID: " +
            heroID + " to our plan.");
         aiPlanAddUnitType(planID, cUnitTypeHero, 1, 1, 1);
         aiPlanAddUnit(planID, heroID);
      }
      else if (gRevoltedAndCantBuild == false)
      {
         debugBuildings("Adding 1 " + kbGetProtoUnitName(gEconUnit) + " to our build plan.");
         aiPlanAddUnitType(planID, gEconUnit, 1, 1, 1);
      }
      else // We didn't manage to add a Wagon or a Hero to our plan and can't use Villagers either, destroy.
      {
         debugBuildings("We couldn't find any suitable builders, destroying plan again.");
         aiPlanDestroy(planID);
         return;
      }
   }

   // Priority.
   aiPlanSetDesiredPriority(planID, 97);
   // Very high priority so we claim a trading post right after start up.
   if (earlyTrade == true)
   {
      aiPlanSetDesiredResourcePriority(planID, 70);
   }
   else
   {
      aiPlanSetDesiredResourcePriority(planID, 55);
   }
   
   // Go.
   aiPlanSetActive(planID);
   
   if (socketID == bestNativeSocketID)
   {
      gLastClaimNativeMissionTime = time;
   }
   else
   {
      gLastClaimTradeMissionTime = time;
   }
}

//==============================================================================
// xpBuilderMonitor
// Use an idle xpBuilder to build as needed.
//==============================================================================
rule xpBuilderMonitor
inactive
minInterval 20
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule xpBuilderMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   static int activePlan = -1;
   int age = kbGetAge();
   
   if (aiPlanGetIsIDValid(activePlan) == true) // We already have something active?
   {
      if (aiPlanGetState(activePlan) == cPlanStateNone)
      {
         aiPlanDestroy(activePlan);
         activePlan = -1; // Plan is bad.
      }
      else
      {
         return; // Something is active, let it run.
      }
   }
   
   // If we get this far, there is no active plan.  See if we have a xpBuilder to use.
   int xpBuilderID = -1;
   int buildingToMake = -1;
   int buildertype = -1;
   if (kbUnitCount(cMyID, cUnitTypexpBuilderStart, cUnitStateAlive) > 0)
   {
      xpBuilderID = getUnit(cUnitTypexpBuilderStart);
      buildingToMake = gHouseUnit; // If all else fails, make a house since we can't make warhuts.
      buildertype = cUnitTypexpBuilderStart;
   }
   else
   {
      xpBuilderID = getUnit(cUnitTypexpBuilder);
      buildingToMake = cUnitTypeCorral; // If all else fails, make a Corral (has no BL).
      buildertype = cUnitTypexpBuilder;
   }
   if (xpBuilderID < 0)
   {
      return;
   }
   
   // We have a xpBuilder, and no plan to use it.  Find something to do with it.
   // Simple logic.  Farm if less than 3.  War hut if less than 2.  Corral if < 2.  House if below pop limit.
   // One override....avoid farms in age 1, they're too slow.
   if ((kbUnitCount(cMyID, gFarmUnit, cUnitStateABQ) < 3) && (age > cAge1) && (gTimeToFarm == true))
   {
      buildingToMake = gFarmUnit;
   }
   else if (kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) < 2 && (age > cAge1) && (buildertype == cUnitTypexpBuilder))
   {
      buildingToMake = cUnitTypeWarHut;
   }
   else if (kbUnitCount(cMyID, cUnitTypeCorral, cUnitStateABQ) < 2 && (age > cAge1))
   {
      buildingToMake = cUnitTypeCorral;
   }
   else if (kbGetBuildLimit(cMyID, gHouseUnit) <= kbUnitCount(cMyID, gHouseUnit, cUnitStateAlive))
   {
      buildingToMake = gHouseUnit;
   }
   
   activePlan = createSimpleBuildPlan(buildingToMake, 1, 100, true, -1, mainBaseID, 0);
   aiPlanAddUnitType(activePlan, buildertype, 1, 1, 1);
}

//==============================================================================
// forwardShrineManager
//==============================================================================
rule forwardShrineManager
inactive
minInterval 3
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule forwardShrineManager ---");

   static int monkQuery = -1;
   static int huntQuery = -1;
   static int shrineQuery = -1;
   static int tcQuery = -1;
   static int shrinePlanID = -1;
   int planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeypShrineJapanese);
   
   if (aiPlanGetIsIDValid(gHeroControlPlanID) == true)
   {
      if (aiPlanGetIsIDValid(shrinePlanID) == true)
      {
         aiPlanDestroy(shrinePlanID);
      }
      debugBuildings("We're recalling our Monks to the base, stop any forward Shrine building.");
      xsDisableRule("forwardShrineManager");
      return;
   }
   if (gHeroExplorePlanID < 0)
   {
      debugBuildings("Our Monks aren't in the Hero explore plan, quiting.");
      return;
   }
   if (kbCanAffordUnit(cUnitTypeypShrineJapanese, cEconomyEscrowID) == false)
   {
      debugBuildings("We can't afford a new Shrine, quit.");
      return;
   }
   if (planID >= 0)
   {
      debugBuildings("We already have a Shrine build plan active, don't stack them.");
      return;
   }

   if (monkQuery < 0)
   {
      monkQuery = kbUnitQueryCreate("Monk query for shrine placement");
      kbUnitQuerySetPlayerID(monkQuery, cMyID);
      kbUnitQuerySetUnitType(monkQuery, cUnitTypeAbstractJapaneseMonk);
      kbUnitQuerySetIgnoreKnockedOutUnits(monkQuery, true);
      
      huntQuery = kbUnitQueryCreate("Huntable query for shrine placement");
      kbUnitQuerySetPlayerID(huntQuery, 0);
      kbUnitQuerySetUnitType(huntQuery, cUnitTypeHuntable);
      kbUnitQuerySetMaximumDistance(huntQuery, 30.0);
      
      shrineQuery = kbUnitQueryCreate("Shrine query for shrine placement");
      kbUnitQuerySetPlayerID(shrineQuery, -1);
      kbUnitQuerySetPlayerRelation(shrineQuery, cPlayerRelationAny);
      kbUnitQuerySetUnitType(shrineQuery, cUnitTypeypShrineJapanese);
      kbUnitQuerySetMaximumDistance(shrineQuery, 30.0);
      
      tcQuery = kbUnitQueryCreate("TC query for shrine placement");
      kbUnitQuerySetPlayerID(tcQuery, -1);
      kbUnitQuerySetPlayerRelation(tcQuery, cPlayerRelationAny);
      kbUnitQuerySetUnitType(tcQuery, cUnitTypeAgeUpBuilding);
      kbUnitQuerySetMaximumDistance(tcQuery, 50.0);
   }
   
   kbUnitQueryResetResults(monkQuery);
   int numberMonks = kbUnitQueryExecute(monkQuery);
   int numberHunts = 0;
   int numberShrines = 0;
   vector position = cInvalidVector;
   int builderID = -1;
   
   if (numberMonks == 0)
   {
      debugBuildings("We have no alive Monks, can't build Shrines.");
      return;
   }
   
   // search for huntables nearby monks
   for (i = 0; < numberMonks)
   {
      builderID = kbUnitQueryGetResult(monkQuery, i);
      if (aiPlanGetType(kbUnitGetPlanID(builderID)) != cPlanExplore)
      {
         continue;
      }
      kbUnitQuerySetPosition(huntQuery, kbUnitGetPosition(builderID));
      kbUnitQueryResetResults(huntQuery);
      numberHunts = kbUnitQueryExecute(huntQuery);
      if (numberHunts < 3)
      {
         continue;
      }
      position = kbUnitGetPosition(kbUnitQueryGetResult(huntQuery, aiRandInt(numberHunts)));
      kbUnitQuerySetPosition(shrineQuery, position);
      kbUnitQueryResetResults(shrineQuery);
      numberShrines = kbUnitQueryExecute(shrineQuery);
      if (numberHunts < (4 * (numberShrines + 1) - 1))
      {
         continue;
      }
      kbUnitQuerySetPosition(tcQuery, position);
      kbUnitQueryResetResults(tcQuery);
      // Dont build to close to any Town Center, since this rule is meant to build in the open.
      if (kbUnitQueryExecute(tcQuery) > 0)
      {
         continue;
      }
      planID = aiPlanCreate("Forward Shrine Build Plan", cPlanBuild);
      if (planID < 0)
      {
         continue;
      }
      // What to build
      aiPlanSetVariableInt(planID, cBuildPlanBuildingTypeID, 0, cUnitTypeypShrineJapanese);
      
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, position);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 30.0);
      
      // 3 meter separation
      aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 3.0);
      
      // Priority.
      aiPlanSetDesiredPriority(planID, 90);
      aiPlanSetDesiredResourcePriority(planID, 90);
      
      // Builders.
      aiPlanAddUnitType(planID, cUnitTypeAbstractJapaneseMonk, numberMonks, numberMonks, numberMonks);
      for (j = 0; < numberMonks)
      {
         aiPlanAddUnit(planID, kbUnitQueryGetResult(monkQuery, j));
      }
      
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, position);              // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 50.0);           // 50m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff

      aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeypShrineJapanese);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 10.0);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, -20.0);
      aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear);
      
      // Go.
      aiPlanSetActive(planID);
      debugBuildings("Building a forward shrine at: " + position + ".");
      shrinePlanID = planID;
      return;
   }
   debugBuildings("Found no suitable spots for a forward Shrine.");
}

//==============================================================================
// strongholdConstructionMonitor
//==============================================================================
rule strongholdConstructionMonitor
inactive
minInterval 75
{
   // The Stronghold can be considered as both a Tower and a Fort, if we're allowed to make one we do it.
   if (cvOkToBuildForts == false && cvOkToFortify == false)
   {
      return;
   }

   debugBuildings("--- Running rule strongholdConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   // We have no builder so making a plan is useless.
   // OR
   // We only have 1 War Chief who can build these Strongholds, so if we already have a plan it's senseless to create another.
   if (aiGetFallenExplorerID() >= 0)
   {
      debugBuildings("Our War Chief is currently downed, have no available builder.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeIncaStronghold) >= 0)
   {
      debugBuildings("We already have a Stronghold build plan active, don't stack them.");
      return;
   }
   if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
   {
      debugBuildings("Treaty isn't close to ending, don't build this yet.");
      return;
   }
   
   // The total amount may get higher when we get a Stronghold Travois after already having the max built.
   int amountToBeBuilt = 1;
   if (kbGetAge() == cAge4)
   {
      amountToBeBuilt = selectByDifficulty(1, 1, 1, 2, 2, 2);
   }
   else if (kbGetAge() == cAge5)
   {
      amountToBeBuilt = selectByDifficulty(1, 1, 2, 2, 3, 3);
   }
   
   int numAliveStrongholds = kbUnitCount(cMyID, cUnitTypedeIncaStronghold, cUnitStateAlive);
   debugBuildings("We want " + amountToBeBuilt + " Strongholds and already have: " + numAliveStrongholds + ".");

   if (numAliveStrongholds >= amountToBeBuilt)
   {
      debugBuildings("We already have enought Strongholds, don't create another plan.");
   }
   else
   {
      createSimpleBuildPlan(cUnitTypedeIncaStronghold, 1, 50, false, -1, mainBaseID);
   }
}

//==============================================================================
// cercadoConstructionMonitor
//==============================================================================
rule cercadoConstructionMonitor
inactive
minInterval 75
{
   // We have no builder so making a plan is useless.
   // OR
   // We only have 1 War Chief who can build these Strongholds, so if we already have a plan it's senseless to create another.
   if ((aiGetFallenExplorerID() >= 0) ||
       (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMuiscaCercado, true) >= 0))
   {
      return;
   }

   // The total amount may get higher when we get a Stronghold Travois after already having the max built.
   int amountToBeBuilt = -1;
   // Only 1 on Moderate since it's a pretty strong building.
   if (cDifficultyCurrent <= cDifficultyModerate)
   {
      amountToBeBuilt = 1;
   }
   else // Hard / Hardest / Extreme.
   {
      if (kbGetAge() == cAge3)
      {
         amountToBeBuilt = 2;
      }
      else // Industrial / Imperial.
      {
         amountToBeBuilt = 3;
      }
   }

   if (kbUnitCount(cMyID, cUnitTypeMuiscaCercado, cUnitStateABQ) +
           aiPlanGetNumberByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeMuiscaCercado, true) <
       amountToBeBuilt)
   {
      createSimpleBuildPlan(cUnitTypeMuiscaCercado, 1, 50, false, -1, kbBaseGetMainID(cMyID));
   }
}

//==============================================================================
// capitolConstructionMonitor
//==============================================================================
rule capitolConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToBuild == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule capitolConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   int capitolPUID = cUnitTypeCapitol; // Europeans and Mexico.
   if (cMyCiv == cCivDEAmericans)
   {
      capitolPUID = cUnitTypedeStateCapitol;
   }
   
   // We only get the 3 economic upgrades from the Capitol, after that we don't build it anymore.
   // And there is no point in getting Deforestation when there is no more wood on the map.
   bool canDisableSelf = false;
   int planID = -1;
   if (cMyCiv == cCivDEAmericans)
   {
      if ((kbTechGetStatus(cTechImpLargeScaleAgricultureAmericans) == cTechStatusActive) &&
         (kbTechGetStatus(cTechDECapitolGoldRush) == cTechStatusActive) &&
         (kbTechGetStatus(cTechImpLegendaryNatives) == cTechStatusActive) &&
         ((kbTechGetStatus(cTechImpDeforestationAmericans) == cTechStatusActive) || ((gDepletedResources & (1 << cResourceWood)) != 0)))
      {
         canDisableSelf = true;
      }
   }
   else
   {
      if ((kbTechGetStatus(cTechImpLargeScaleAgriculture) == cTechStatusActive) &&
         (kbTechGetStatus(cTechImpExcessiveTaxation) == cTechStatusActive) &&
         (kbTechGetStatus(cTechImpLegendaryNatives) == cTechStatusActive) &&
         ((kbTechGetStatus(cTechImpDeforestation) == cTechStatusActive) || ((gDepletedResources & (1 << cResourceWood)) != 0)))
      {
         canDisableSelf = true;
      }
   }
   
   if (canDisableSelf == true)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, capitolPUID);
      if (planID >= 0)
      {
         aiPlanDestroy(planID);
      }
      xsDisableRule("capitolConstructionMonitor");
      return;
   }
   
   // We don't have all the economic upgrades we can get yet, build a Capitol.
   planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, capitolPUID);
   if (planID >= 0)
   {
      debugBuildings("We already have a Capitol build plan active, don't stack them.");
      return;
   }
   if (kbUnitCount(cMyID, capitolPUID, cUnitStateAlive) != 0)
   {
      debugBuildings("We already have a Capitol alive, BL of 1.");
      return;
   }
   createSimpleBuildPlan(capitolPUID, 1, 50, true, cEconomyEscrowID, mainBaseID, 1);
}

//==============================================================================
// roundChurchConstructionMonitor
//==============================================================================
rule roundChurchConstructionMonitor
inactive
minInterval 60
{
   if (cvOkToFortify == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule roundChurchConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeChurchDanish) >= 0)
   {
      debugBuildings("We already have a Round Church build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Round Church build plan.");
      return;
   }
   
   int churchesWanted = 1;
   // Start building more off them starting in Fortress, don't want to overburden the economy early on.
   if (kbGetAge() >= cAge3)
   {
      churchesWanted = selectByDifficulty(1, 1, 2, 2, 3, 3);
   }
   
   int buildLimit = kbGetBuildLimit(cMyID, cUnitTypedeChurchDanish);
   if (churchesWanted > buildLimit)
   {
      churchesWanted = buildLimit;
      aiEchoWarning("Round Church BL is out of sync with our selectByDifficulty.");
   }
   debugBuildings("We want " + churchesWanted + " Round Churches.");
   
   // Don't make any more Tower build plans if we're already at our calculated limit.
   if (kbUnitCount(cMyID, cUnitTypedeChurchDanish, cUnitStateABQ) >= churchesWanted)
   {
      debugBuildings("We already have our wanted number of Round Churches.");
      return;
   }
   
   createSimpleBuildPlan(cUnitTypedeChurchDanish, 1, 50, false, cMilitaryEscrowID, mainBaseID);
}

//==============================================================================
// customsHouseConstructionMonitor
// Always keep 1 Customs House alive.
//==============================================================================
rule customsHouseConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule rule customsHouseConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypedeCustomsHouse, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a Customs House alive.");
      return;
   }
   if (aiGetFallenExplorerID() >= 0)
   {
      debugBuildings("Our Explorer is dead and we have no Customs House, start force ransoming him.");
      gForceRansomExplorer = true;
      return;
   }
   gForceRansomExplorer = false;
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeCustomsHouse) >= 0)
   {
      debugBuildings("We already have a Customs House build plan going, BL of 1.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Customs House build plan.");
      return;
   }
   
   createSimpleBuildPlan(cUnitTypedeCustomsHouse, 1, 100, false, cMilitaryEscrowID, mainBaseID);
}

//==============================================================================
// folwarkConstructionMonitor
// We always want 1 Folwark alive, then our farming logic could upgrade it to be a proper 10 slot Mill.
//==============================================================================
rule folwarkConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule folwarkConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypedeFolwark, cUnitStateAlive) >= 1)
   {
      debugBuildings("We currently have a Folwark alive, don't need to add more.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeFolwark) >= 0)
   {
      debugBuildings("We already have a Folwark build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Folwark build plan.");
      return;
   }
   
   createSimpleBuildPlan(cUnitTypedeFolwark, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
// sejmConstructionMonitor
// Always keep 1 Sejm alive.
//==============================================================================
rule sejmConstructionMonitor
inactive
minInterval 30
{
   if (cvOkToBuild == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule sejmConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypedeSejm, cUnitStateAlive) >= 1)
   {
      debugBuildings("We already have a Sejm alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeSejm) >= 0)
   {
      debugBuildings("We already have a Sejm build plan going, BL of 1.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Sejm build plan.");
      return;
   }
   
   createSimpleBuildPlan(cUnitTypedeSejm, 1, 50, false, cEconomyEscrowID, mainBaseID);
}

//==============================================================================
/* 
   teePeeConstructionMonitor
   Simple monitor that places some teepees randomly throughout an AI's base. 
   Logic for teepee number is based on a ratio of villagers, 1 teepee per 10 villagers

   Attempts to weight placement near the builder. Statistically if we just build
   teepees where the villagers are, they'll be where the villagers are
*/
//==============================================================================
rule teePeeConstructionMonitor
inactive
minInterval 20
{
   if (cvOkToBuild == false)
   {
      return;
   }

   debugBuildings("--- Running rule teePeeConstructionMonitor ---");

   // Check if we're already building a teepee
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeTeepee) >= 0)
   {
      debugBuildings("We're already building a Teepee, don't stack plans.");
      return;
   }
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }

   int teePeeCount = kbUnitCount(cMyID, cUnitTypeTeepee, cUnitStateABQ);
   int villagerCount = kbUnitCount(cMyID, gEconUnit, cUnitStateABQ);
   bool build = false;
   if (teePeeCount == 0)
   {
      debugBuildings("We currently have no Teepees, build one.");
      build = true;
   }
   else if (teePeeCount < (villagerCount + 9) / 10)
   {
      debugBuildings("We have too few Teepees compared to Villager count, build one.");
      build = true;
   }
   if (build == false)
   {
      debugBuildings("We're not eligible for building another Teepee.");
      return;
   }

   int planID = createSimpleBuildPlan(cUnitTypeTeepee, 1, 100, true, -1, mainBaseID);
   // Don't build close to other Teepees, that makes no sense.
   aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeTeepee);
   aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 30.0);
   aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, -100.0);
   aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffNone);
}

//==============================================================================
// factoryConstructionMonitor
// We can build Factories while in Independence mode.
//==============================================================================
rule factoryConstructionMonitor
inactive
minInterval 30
{
   if (aiGetGameMode() != cGameModeIndependence)
   {
      xsDisableRule("factoryConstructionMonitor");
      return;
   }
   if (cvOkToBuild == false)
   {
      return;
   }
   
   debugBuildings("--- Running rule factoryConstructionMonitor ---");

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      debugBuildings("We have no mainbase, can't build.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeFactory, cUnitStateAlive) >= kbGetBuildLimit(cMyID, cUnitTypeFactory))
   {
      debugBuildings("We already have the maximum amount of Factories alive.");
      return;
   }
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeFactory) >= 0)
   {
      debugBuildings("We already have a Factory build plan going, don't stack them.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      debugBuildings("We're currently defensively overrun, don't start a new Factory build plan.");
      return;
   }

   // Not all heroes can construct Factories, find an alive one that can.
   int queryID = createSimpleUnitQuery(cUnitTypeHero, cMyID, cUnitStateAlive);
   int numHeroes = kbUnitQueryExecute(queryID);
   int validPUID = -1;
   for (int i = 0; i < numHeroes; i++)
   {
      int heroID = kbUnitQueryGetResult(queryID, i);
      int puid = kbUnitGetProtoUnitID(heroID);
      if (kbProtoUnitCanTrain(puid, cUnitTypeFactory) == true)
      {
         validPUID = puid;
         break;
      }
   }

   if (validPUID == -1)
   {
      debugBuildings("Found no valid Hero to construct our Factory.");
      return;
   }
   int planID = createSimpleBuildPlan(cUnitTypeFactory, 1, 50, false, cEconomyEscrowID, mainBaseID, 0);
   aiPlanAddUnitType(planID, validPUID, 1, 1, 1);
}

//==============================================================================
/* 
   manageMainBase
   We want to have a proper base as our main base.
*/
//==============================================================================
rule manageMainBase
inactive
minInterval 10
{
   debugBuildings("--- Running rule manageMainBase ---");
   
   int mainBaseID = kbBaseGetMainID(cMyID);
   bool haveMainBase = true;
   if (mainBaseID == -1)
   {
      debugBuildings("We currently don't have a main base at all.");
      haveMainBase = false;
   }
   else if (kbBaseGetSettlement(cMyID, mainBaseID) == true)
   {
      debugBuildings("Our mainbase has a TC in it, do nothing.");
      return;
   }
   else if (kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateAlive) == 0)
   {
      debugBuildings("We have a main base without a TC, but we don't own a TC, do nothing now.");
      return;
   }

   int bestBaseID = -1;
   int mostBuildings = 0;
   bool foundTC = false;
   int numBases = kbBaseGetNumber(cMyID);
   for (int i = 0; i < numBases; i++)
   {
      int baseID = kbBaseGetIDByIndex(cMyID, i);
      bool thisBaseIsTC = kbBaseGetSettlement(cMyID, baseID);
      debugBuildings("Analzying base: " + baseID + ", which is TC: " + xsBoolToString(thisBaseIsTC) + ".");
      if (thisBaseIsTC == false && foundTC == true)
      {
         debugBuildings("   This base has no TC and we already found a TC base, skipping.");
         continue;
      }
      int numBuildingsInBase = kbBaseGetNumberUnitsOfType(cMyID, baseID, cUnitTypeBuilding);
      if (numBuildingsInBase > mostBuildings || (foundTC == false && thisBaseIsTC == true))
      {
         foundTC = thisBaseIsTC;
         bestBaseID = baseID;
         mostBuildings = numBuildingsInBase;
      }
   }
   if (bestBaseID == -1)
   {
      debugBuildings("Found no base to make our main, panic!");
      return;
   }
   debugBuildings("Switching main base to: " + bestBaseID + ".");
   aiSwitchMainBase(bestBaseID);
}

//////////////////////////////////////
// HISTORICAL MAPS SUPPORT.
//////////////////////////////////////

//==============================================================================
// buildHistoricalMapSocket
//==============================================================================
bool buildHistoricalMapSocket(int socketID = -1, int socketBuildingPUID = -1)
{
   // Already built, skipping.
   if (getUnitByLocation(socketBuildingPUID, cPlayerRelationAny, cUnitStateABQ, kbUnitGetPosition(socketID), 10.0) >= 0)
   {
      return false;
   }
   aiBuildHMSocket(socketID);
   debugBuildings("Building a " + kbGetProtoUnitName(socketBuildingPUID) + " on socket " + socketID + ".");
   return true;
}

//==============================================================================
// delugeTowerMonitor
//==============================================================================
rule delugeTowerMonitor
inactive
minInterval 30
{
   debugBuildings("--- Running rule delugeTowerMonitor ---");
   if (kbResourceGet(cResourceWood) < 250)
   {
      debugBuildings("We don't have enough wood for a Tower.");
      return;
   }

   int socketQueryID = createSimpleUnitQuery(cUnitTypedeSPCWoodenTowerSocket, cMyID, cUnitStateAny);
   int numSockets = kbUnitQueryExecute(socketQueryID);
   for (int i = 0; i < numSockets; i++)
   {
      if (buildHistoricalMapSocket(kbUnitQueryGetResult(socketQueryID, i), cUnitTypedeSPCWoodenTower) == true)
      {
         return;
      }
   }
   debugBuildings("Found no socket to build a Wooden Tower on.");

   socketQueryID = createSimpleUnitQuery(cUnitTypedeSPCBatteryTowerSocket, cMyID, cUnitStateAny);
   numSockets = kbUnitQueryExecute(socketQueryID);
   for (i = 0; i < numSockets; i++)
   {
      if (buildHistoricalMapSocket(kbUnitQueryGetResult(socketQueryID, i), cUnitTypedeSPCEuroTower) == true)
      {
         return;
      }
   }
   debugBuildings("Found no socket to build a Battery Tower on.");
}

//==============================================================================
// turkishWarDistrictMonitor
//
// Build TPs on district sockets whenever possible.
//==============================================================================
rule turkishWarDistrictMonitor
inactive
minInterval 30
{
   debugBuildings("--- Running rule delugeTowerMonitor ---");
   if (kbResourceGet(cResourceWood) < 250)
   {
      debugBuildings("We don't have enough wood for a TP.");
      return;
   }

   static int socketPUIDs = -1;
   if (socketPUIDs < 0)
   {
      socketPUIDs = xsArrayCreateInt(4, -1, "Turkish War Sockets");
      xsArraySetInt(socketPUIDs, 0, cUnitTypedeSPCSocketMilitaryDistrict);
      xsArraySetInt(socketPUIDs, 1, cUnitTypedeSPCSocketMarketDistrict);
      xsArraySetInt(socketPUIDs, 2, cUnitTypedeSPCSocketArtilleryDistrict);
      xsArraySetInt(socketPUIDs, 3, cUnitTypedeSPCSocketReligiousDistrict);
   }
   randomShuffleIntArray(socketPUIDs, 4);
   
   // If we are at trading post limit, return. This BL is team wide.
   if (getUnitCountByLocation(cUnitTypeTradingPost, cPlayerRelationAlly, cUnitStateABQ, kbGetMapCenter(), 1000) >=
       kbGetBuildLimit(cMyID, cUnitTypeTradingPost))
   {
      debugBuildings("We're at our TP build limit.");
      return;
   }
   
   for (i = 0; i < 4; i++)
   {
      int socketID = getUnit(xsArrayGetInt(socketPUIDs, i), cMyID, cUnitStateAny);
      
      if (socketID < 0)
      {
         continue;
      }
      
      if (buildHistoricalMapSocket(socketID, cUnitTypeTradingPost) == true)
      {
         return;
      }
   }
   debugBuildings("Didn't find a socket to claim.");
}

//==============================================================================
// cityStateMonitor
//
// Build TPs and towers in city states whenever possible.
//==============================================================================
rule cityStateMonitor
inactive
minInterval 30
{
   debugBuildings("--- Running rule cityStateMonitor ---");
   int cityStateQuery = createSimpleUnitQuery(cUnitTypedeSPCSocketCityState, cMyID, cUnitStateAny);
   int numCityStates = kbUnitQueryExecute(cityStateQuery);
   
   // Build city state TPs.
   for (i = 0; i < numCityStates; i++)
   {
      int cityStateSocketID = kbUnitQueryGetResult(cityStateQuery, i);
      if (buildHistoricalMapSocket(cityStateSocketID, cUnitTypeTradingPost) == true)
      {
         return;
      }
   }
   debugBuildings("Found no city state to claim.");
   if (kbResourceGet(cResourceWood) < 250)
   {
      debugBuildings("We don't have enough wood for a Tower.");
      return;
   }
   
   // Build city state towers.
   int cityTowerQuery = createSimpleUnitQuery(cUnitTypedeSPCSocketCityTower, cMyID, cUnitStateAny);
   int numCityTowers = kbUnitQueryExecute(cityTowerQuery);
   
   for (i = 0; i < numCityTowers; i++)
   {
      int cityTowerSocketID = kbUnitQueryGetResult(cityTowerQuery, i);
      if (buildHistoricalMapSocket(cityTowerSocketID, cUnitTypedeSPCCityTower) == true)
      {
         return;
      }
   }
   debugBuildings("Found no city tower to build.");
}