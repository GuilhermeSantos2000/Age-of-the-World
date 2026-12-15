//==============================================================================
/* aiExploration.xs

   This file is intended for any scouting implementation, including both land and
   naval exploration.

*/
//==============================================================================

//==============================================================================
// islandExploreMonitor
//==============================================================================
rule islandExploreMonitor
inactive
minInterval 30
{
   if (cvOkToExplore == false)
   {
      return;
   }
   debugExploration("--- Running rule islandsExploreMonitor ---");
   const int cIslandExploreModeSearch = 0;
   const int cIslandExploreModeStart = 1;
   const int cIslandExploreModeExplore = 2;
   static int islandExploreMode = cIslandExploreModeSearch;
   static int islandExplorePlan = -1;
   static vector islandExplorePosition = cInvalidVector;
   static bool exploreBlackTiles = true;
   static int exploreTimeout = 0;
   int i = 0;
   int j = 0;
   int k = 0;
   int areaGroupID = -1;
   int unitQueryID = -1;
   int numberFound = 0;
   int unitID = -1;
   int numberAreaGroups = 0;
   int numberAreas = 0;
   int time = xsGetTime();
   
   switch (islandExploreMode)
   {
      case cIslandExploreModeSearch:
      {
         static int areaGroupIDs = -1;
         static int areaIDs = -1;
         int numberBorderAreas = 0;
         int areaID = -1;
         int borderAreaID = -1;
         if (kbBaseGetMainID(cMyID) == -1)
         {
            return;
         }
         int baseAreaGroupID = kbAreaGroupGetIDByPosition(kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID)));
         int enemyAreaGroupID = -1;
         vector location = cInvalidVector;
         
         if (areaGroupIDs < 0)
         {
            numberAreaGroups = kbAreaGroupGetNumber();
            numberAreas = kbAreaGetNumber();
            areaGroupIDs = xsArrayCreateInt(numberAreaGroups, -1, "Area Group IDs");
            areaIDs = xsArrayCreateInt(numberAreas, -1, "Area IDs");
            for (i = 0; < numberAreaGroups)
            {
               xsArraySetInt(areaGroupIDs, i, i);
            }
         }
         
         bool enemyBuildingFound = false;
         unitQueryID = createSimpleUnitQuery(cUnitTypeBuilding, cPlayerRelationEnemyNotGaia, cUnitStateABQ);
         numberFound = kbUnitQueryExecute(unitQueryID);
         
         for (i = 0; < numberFound)
         {
            unitID = kbUnitQueryGetResult(unitQueryID, i);
            if (kbHasPlayerLost(kbUnitGetPlayerID(unitID)) == true)
            {
               continue;
            }
            areaGroupID = kbAreaGroupGetIDByPosition(kbUnitGetPosition(unitID));
            if (areaGroupID == baseAreaGroupID)
            {
               continue;
            }
            enemyAreaGroupID = areaGroupID;
            break;
         }
         
         if (exploreBlackTiles == true)
         {
            bool allAreaGroupsExplored = true;
            // find land areas near our discovered water areas
            numberAreaGroups = kbAreaGroupGetNumber();
            randomShuffleIntArray(areaGroupIDs, numberAreaGroups);
            for (i = 0; < numberAreaGroups)
            {
               areaGroupID = xsArrayGetInt(areaGroupIDs, i);
               if (areaGroupID == baseAreaGroupID || kbAreaGroupGetType(areaGroupID) != cAreaGroupTypeLand)
               {
                  continue;
               }
               if (getAreaGroupTileTypePercentage(areaGroupID, cTileBlack) < 0.1)
               {
                  continue;
               }
               allAreaGroupsExplored = false;
               // When we spotted an area group with enemy buildings, just explore that particular area group.
               if (enemyAreaGroupID >= 0 && areaGroupID != enemyAreaGroupID && gLowOnResources == false)
               {
                  continue;
               }
               numberAreas = kbAreaGroupGetNumberAreas(areaGroupID);
               for (j = 0; < numberAreas)
               {
                  xsArraySetInt(areaIDs, j, kbAreaGroupGetAreaID(areaGroupID, j));
               }
               randomShuffleIntArray(areaIDs, numberAreas);
               for (j = 0; < numberAreas)
               {
                  areaID = xsArrayGetInt(areaIDs, j);
                  // must be partially seen
                  if (kbAreaGetNumberTiles(areaID) == kbAreaGetNumberBlackTiles(areaID))
                  {
                     continue;
                  }
                  numberBorderAreas = kbAreaGetNumberBorderAreas(areaID);
                  for (k = 0; < numberBorderAreas)
                  {
                     borderAreaID = kbAreaGetBorderAreaID(areaID, k);
                     if (kbAreaGetType(borderAreaID) == cAreaTypeWater)
                     {
                        location = kbAreaGetCenter(areaID);
                        islandExploreMode = cIslandExploreModeStart;
                        islandExplorePosition = location;
                        debugExploration("Found good island explore location at " + location + " on areaGroupID: " + areaGroupID + ".");
                        return;
                     }
                  }
               }
            }
            if (allAreaGroupsExplored == true)
            {
               exploreBlackTiles = false;
            }
            return;
         }
         
         // Only try to explore when we can't find anymore enemy buildings.
         if (enemyAreaGroupID >= 0 && gLowOnResources == false)
         {
            debugExploration("We still see enemy buildings and don't need extra resources, don't need to scout.");
            return;
         }
         
         numberAreaGroups = kbAreaGroupGetNumber();
         randomShuffleIntArray(areaGroupIDs, numberAreaGroups);
         for (i = 0; < numberAreaGroups)
         {
            areaGroupID = xsArrayGetInt(areaGroupIDs, i);
            if (areaGroupID == baseAreaGroupID || areaGroupID == kbAreaGroupGetIDByPosition(islandExplorePosition) ||
               kbAreaGroupGetType(areaGroupID) != cAreaGroupTypeLand)
            {
               continue;
            }
            numberAreas = kbAreaGroupGetNumberAreas(areaGroupID);
            for (j = 0; < numberAreas)
            {
               xsArraySetInt(areaIDs, j, kbAreaGroupGetAreaID(areaGroupID, j));
            }
            randomShuffleIntArray(areaIDs, numberAreas);
            for (j = 0; < numberAreas)
            {
               areaID = xsArrayGetInt(areaIDs, j);
               numberBorderAreas = kbAreaGetNumberBorderAreas(areaID);
               for (k = 0; < numberBorderAreas)
               {
                  borderAreaID = kbAreaGetBorderAreaID(areaID, k);
                  if (kbAreaGetType(borderAreaID) == cAreaTypeWater)
                  {
                     location = kbAreaGetCenter(areaID);
                     islandExploreMode = cIslandExploreModeStart;
                     islandExplorePosition = location;
                     debugExploration("Found good island explore location at " + location + " on areaGroupID: " + areaGroupID + ".");
                     return;
                  }
               }
            }
         }
         break;
      }
      case cIslandExploreModeStart:
      {
         int scoutUnitID = -1;
         int scoutType = -1;
         int planID = -1;
         
         if (kbUnitCount(cMyID, cUnitTypeLogicalTypeScout, cUnitStateAlive) == 0)
         {
            return;
         }
         
         unitQueryID = createSimpleUnitQuery(cUnitTypeLogicalTypeScout, cMyID, cUnitStateAlive);
         kbUnitQuerySetAreaGroupID(unitQueryID, kbAreaGroupGetIDByPosition(islandExplorePosition));
         numberFound = kbUnitQueryExecute(unitQueryID);
         for (i = 0; < numberFound)
         {
            unitID = kbUnitQueryGetResult(unitQueryID, i);
            planID = kbUnitGetPlanID(unitID);
            if (planID > 0 && aiPlanGetDesiredPriority(planID) >= 75)
            {
               continue;
            }
            scoutUnitID = unitID;
            break;
         }
         
         // if we don't have any units available, take one from the main base
         if (scoutUnitID < 0)
         {
            if (aiPlanGetIDByIndex(cPlanTransport, -1, true, 0) < 0)
            {
               planID = createTransportPlan(kbBaseGetMilitaryGatherPoint(cMyID, kbBaseGetMainID(cMyID)), islandExplorePosition, 100);
               if (planID == -1)
               {
                  return;
               }
               unitID = findScoutingUnit(planID, gDebugExplorationID);
               if (unitID == -1)
               {
                  aiPlanDestroy(planID);
                  return;
               }
               gIslandExploreTransportScoutID = unitID;
               // Change interval temporarily to avoid idling too long after transporting to the island.
               xsSetRuleMinIntervalSelf(5);
            }
            return;
         }
         
         islandExplorePlan = aiPlanCreate("Island Explore", cPlanExplore);
         aiPlanSetDesiredPriority(islandExplorePlan, 95);
         aiPlanAddUnitType(islandExplorePlan, cUnitTypeLogicalTypeScout, 1, 1, 1);
         aiPlanAddUnit(islandExplorePlan, scoutUnitID);
         aiPlanSetNoMoreUnits(islandExplorePlan, true);
         aiPlanSetVariableInt(islandExplorePlan, cExplorePlanNumberOfLoops, 0, 0);
         aiPlanSetVariableBool(islandExplorePlan, cExplorePlanDoLoops, 0, false);
         aiPlanSetVariableBool(islandExplorePlan, cExplorePlanOkToGatherNuggets, 0, false);
         
         // Add a waypoint if we are on the enemy player's island.
         location = guessEnemyLocation();
         if (kbAreaGroupGetIDByPosition(location) == kbAreaGroupGetIDByPosition(kbUnitGetPosition(scoutUnitID)))
         {
            aiPlanAddWaypoint(islandExplorePlan, location);
         }
         
         aiPlanSetActive(islandExplorePlan);
         exploreTimeout = time + 180000;
         xsSetRuleMinIntervalSelf(30);
         islandExploreMode = cIslandExploreModeExplore;
         gIslandExploreTransportScoutID = -1;
         
         break;
      }
      case cIslandExploreModeExplore:
      {
         // Our scout died?
         if (aiPlanGetState(islandExplorePlan) == -1)
         {
            islandExploreMode = cIslandExploreModeStart;
            return;
         }
         
         if (exploreBlackTiles == true)
         {
            if (getAreaGroupTileTypePercentage(kbAreaGroupGetIDByPosition(islandExplorePosition), cTileBlack) >= 0.1)
            {
               return;
            }
         }
         else
         {
            if (time < exploreTimeout)
            {
               return;
            }
         }
         
         // Finished exploring, set priority to very low so transport plan can move the scout back.
         aiPlanSetDesiredPriority(islandExplorePlan, 1);
         islandExplorePlan = -1;
         islandExploreMode = cIslandExploreModeSearch;
         break;
      }
   }
}

//==============================================================================
// waterExplore
//==============================================================================
rule waterExplore
inactive
minInterval 15
{
   if (cvOkToExplore == false)
   {
      aiPlanDestroy(gWaterExplorePlan);
      return;
   }

   if (aiPlanGetIsIDValid(gWaterExplorePlan) == false)
   {
      vector location = cInvalidVector;
      if (getUnit(gFishingUnit, cMyID, cUnitStateAlive) >= 0)
      {
         location = kbUnitGetPosition(getUnit(gFishingUnit, cMyID, cUnitStateAlive));
      }
      else
      {
         location = gNavyVec;
      }
      gWaterExplorePlan = aiPlanCreate("Water Explore", cPlanExplore);
      aiPlanSetVariableBool(gWaterExplorePlan, cExplorePlanReExploreAreas, 0, false);
      aiPlanSetInitialPosition(gWaterExplorePlan, location);
      // Low, so that transport plans can steal it as needed, but just above fishing plans.
      aiPlanSetDesiredPriority(gWaterExplorePlan, 20);
      aiPlanAddUnitType(gWaterExplorePlan, gFishingUnit, 1, 1, 1);
      aiPlanSetVariableBool(gWaterExplorePlan, cExplorePlanDoLoops, 0, false);
      aiPlanSetActive(gWaterExplorePlan);
   }
   
   // More aggressive exploring on island maps.
   if (gStartOnDifferentIslands == true)
   {
      vector initialLocation = getStartingLocation();
      if (getAreaGroupNumberTiles(kbAreaGroupGetIDByPosition(initialLocation)) < 2000)
      {
         debugExploration("Adding water explore waypoints for larger islands");
         int numberAreaGroups = kbAreaGroupGetNumber();
         int numberAreas = 0;
         int areaID = -1;
         int numberBorderAreas = 0;
         int borderAreaID = -1;
         static int waypoints = -1;
         int numberWaypoints = 0;
         
         if (waypoints < 0) // First run.
         {
            xsArrayCreateVector(100, cInvalidVector, "Water explore waypoints");
         }
         
         for (areaGroupID = 0; < numberAreaGroups)
         {
            if (kbAreaGroupGetType(areaGroupID) != cAreaGroupTypeLand || getAreaGroupNumberTiles(areaGroupID) < 2000)
            {
               continue;
            }
            numberAreas = kbAreaGroupGetNumberAreas(areaGroupID);
            for (i = 0; < numberAreas)
            {
               areaID = kbAreaGroupGetAreaID(areaGroupID, i);
               numberBorderAreas = kbAreaGetNumberBorderAreas(areaID);
               for (j = 0; < numberBorderAreas)
               {
                  borderAreaID = kbAreaGetBorderAreaID(areaID, j);
                  if (kbAreaGetType(borderAreaID) == cAreaTypeWater)
                  {
                     location = kbAreaGetCenter(areaID);
                     xsArraySetVector(waypoints, numberWaypoints, location);
                     numberWaypoints = numberWaypoints + 1;
                     if (numberWaypoints >= xsArrayGetSize(waypoints))
                     {
                        xsArrayResizeVector(waypoints, numberWaypoints * 2);
                     }
                     break;
                  }
               }
            }
         }
         
         debugExploration("Water explore number waypoints: " + numberWaypoints);
         for (i = 0; < numberWaypoints)
         {
            aiPlanAddWaypoint(gWaterExplorePlan, xsArrayGetVector(waypoints, i));
         }
      }
      // Only use war ships for exploration if we have no fishing ships and no combat going on.
      if ((aiPlanGetNumberUnits(gWaterExplorePlan, gFishingUnit) == 0) &&
         (gNavyAttackPlan < 0) &&
         (aiPlanGetActualPriority(gNavyDefendPlan) < 20))
      {
         aiPlanAddUnitType(gWaterExplorePlan, cUnitTypeAbstractWarShip, 1, 1, 1);
      }
      else
      {
         aiPlanAddUnitType(gWaterExplorePlan, cUnitTypeAbstractWarShip, 0, 0, 0);
      }
      aiPlanAddWaypoint(gWaterExplorePlan, guessEnemyLocation());
   }
}

//==============================================================================
// enableTreasureGatheringAgain
//==============================================================================
rule enableTreasureGatheringAgain
inactive
minInterval 30
{
   debugExploration("Enabling treasure gathering again");
   aiPlanSetVariableBool(gHeroExplorePlanID, cExplorePlanOkToGatherNuggets, 0, true); // Enable treasure gathering again.
   xsDisableRule("enableTreasureGatheringAgain");
}

//==============================================================================
// exploreScoutShoreline
// Used to get LOS of the shoreline so we can build a Dock.
// We send our scout to 2 points of where 2 land areas meet the water area in which our closest fish is.
//==============================================================================
void exploreScoutShoreline(int explorePlanID = -1)
{
   // Disable treasure gathering for the time being so we actually scout.
   aiPlanSetVariableBool(gHeroExplorePlanID, cExplorePlanOkToGatherNuggets, 0, false);
   debugExploration("Disabling treasure gathering for exploreScoutShoreline");
   
   vector mainBasePosition = getStartingLocation();
   vector closestFishPosition = getClosestGaiaUnitPosition(cUnitTypeAbstractFish, mainBasePosition);
   int closestFishAreaID = kbAreaGetIDByPosition(closestFishPosition);
   if (kbAreaGetNumberTiles(closestFishAreaID) ==
      (kbAreaGetNumberVisibleTiles(closestFishAreaID) + kbAreaGetNumberFogTiles(closestFishAreaID)))
   {
      enableTreasureGatheringAgain();
      debugExploration("This map has the sea/shorelines revealed so we don't need to scout the shorelines");
      return;
   }
   vector closestFishAreaCenter = kbAreaGetCenter(closestFishAreaID);
   debugExploration("closestFishPosition: " + closestFishPosition + ", closestFishAreaID:" + closestFishAreaID +
      ", closestFishAreaCenter: " + closestFishAreaCenter);
   
   int neighbouringLandAreaID1 = -1;
   vector neighbouringLandAreaCenter1 = cInvalidVector;
   int neighbouringLandAreaID2 = -1;
   vector neighbouringLandAreaCenter2 = cInvalidVector;
   int closestWaterAreaID = -1;
   
   float distanceToMainBase = 0.0;
   float distanceArea1 = 9999.0;
   float distanceArea2 = 9999.0;
   float distanceAreaWater = 9999.0;
   
   // Loop through all the areas that border our fishing area to check for suitable areas to scout (land areas).
   int numberBorderAreas = kbAreaGetNumberBorderAreas(closestFishAreaID);
   int neighbouringAreaID = -1;
   for (i = 0; < numberBorderAreas)
   {
      neighbouringAreaID = kbAreaGetBorderAreaID(closestFishAreaID, i);
      debugExploration("ID we're checking: " + neighbouringAreaID);
      debugExploration("Type of ID: " + kbAreaGetType(neighbouringAreaID));
      
      // -1 Here stands for "PassableLand", there is no good constant available for this atm.
      if (kbAreaGetType(neighbouringAreaID) == -1)
      {
         distanceToMainBase = distance(mainBasePosition, kbAreaGetCenter(neighbouringAreaID));
         // Always add points if we're on island maps since we just need a Dock there no matter what.
         if ((distanceToMainBase > 150.0) && (gStartOnDifferentIslands ==  false))
         {
            continue; // Don't add points that are too far away to prevent the AI from sending their Scouts all the way across
                      // the map.
         }
         debugExploration("Suitable Area found that lies " + distanceToMainBase + " away from our Main Base");
         if (distanceToMainBase < distanceArea1)
         {
            // Copy what we had here to "2".
            distanceArea2 = distanceArea1;
            neighbouringLandAreaID2 = neighbouringLandAreaID1;
            neighbouringLandAreaCenter2 = neighbouringLandAreaCenter1;
            
            // Populate our new closest point.
            distanceArea1 = distanceToMainBase;
            neighbouringLandAreaID1 = neighbouringAreaID;
            neighbouringLandAreaCenter1 = kbAreaGetCenter(neighbouringAreaID);
         }
         else if (distanceToMainBase < distanceArea2)
         {
            distanceArea2 = distanceToMainBase;
            neighbouringLandAreaID2 = neighbouringAreaID;
            neighbouringLandAreaCenter2 = kbAreaGetCenter(neighbouringAreaID);
         }
      }
      // Create a failsafe consisting of the closest water area we find, this will be used if we don't find the 2 waypoints we
      // want with the initial search.
      if (kbAreaGetType(neighbouringAreaID) ==
         2) // 2 Here stands for "Water", there is no good constant available for this atm.
      {
         distanceToMainBase = distance(mainBasePosition, kbAreaGetCenter(neighbouringAreaID));
         if (distanceToMainBase < distanceAreaWater)
         {
            closestWaterAreaID = neighbouringAreaID;
            distanceAreaWater = distanceToMainBase;
         }
      }
   }
   // Check if we're missing a point, if we are we need to use our failsafe to try and get a valid point again.
   if ((neighbouringLandAreaID1 == -1) || (neighbouringLandAreaID2 == -1))
   {
      debugExploration("Failsafe triggered, we're missing 1 or 2 points so search again using the closest water area we found");
      debugExploration("closestWaterAreaID:" + closestWaterAreaID);
      // Loop through all the areas that border our closest water area to check for suitable areas to scout (land areas).
      numberBorderAreas = kbAreaGetNumberBorderAreas(closestWaterAreaID);
      for (i = 0; < numberBorderAreas)
      {
         neighbouringAreaID = kbAreaGetBorderAreaID(closestWaterAreaID, i);
         debugExploration("ID we're checking: " + neighbouringAreaID);
         debugExploration("Type of ID: " + kbAreaGetType(neighbouringAreaID));
         
         // -1 Here stands for "PassableLand", there is no good constant available for this atm, and prevent double assignment.
         if ((kbAreaGetType(neighbouringAreaID) == -1) && (neighbouringAreaID != neighbouringLandAreaID1) &&
            (neighbouringAreaID != neighbouringLandAreaID2))
         {
            distanceToMainBase = distance(mainBasePosition, kbAreaGetCenter(neighbouringAreaID));
            // Always add points if we're on island maps since we just need a Dock there no matter what.
            if ((distanceToMainBase > 150.0) && (gStartOnDifferentIslands == false))
            {
               continue; // Don't add points that are too far away to prevent the AI from sending their Scouts all the way
                         // across the map.
            }
            debugExploration("Suitable Area found that lies " + distanceToMainBase + " away from our Main Base");
            if (distanceToMainBase < distanceArea1)
            {
               // Copy what we had here to "2".
               distanceArea2 = distanceArea1;
               neighbouringLandAreaID2 = neighbouringLandAreaID1;
               neighbouringLandAreaCenter2 = neighbouringLandAreaCenter1;
               
               // Populate our new closest point.
               distanceArea1 = distanceToMainBase;
               neighbouringLandAreaID1 = neighbouringAreaID;
               neighbouringLandAreaCenter1 = kbAreaGetCenter(neighbouringAreaID);
            }
            else if (distanceToMainBase < distanceArea2)
            {
               distanceArea2 = distanceToMainBase;
               neighbouringLandAreaID2 = neighbouringAreaID;
               neighbouringLandAreaCenter2 = kbAreaGetCenter(neighbouringAreaID);
            }
         }
      }
   }
   
   if ((neighbouringLandAreaID1 == -1) && (neighbouringLandAreaID2 == -1))
   {
      debugExploration("We found 0 land areas next to our fishing area (or they were too far away), quiting");
      enableTreasureGatheringAgain();
      return;
   }
   debugExploration("neighbouringLandAreaID1: " + neighbouringLandAreaID1 + ", neighbouringLandAreaCenter1: "
      + neighbouringLandAreaCenter1);
   debugExploration("neighbouringLandAreaID2: " + neighbouringLandAreaID2 + ", neighbouringLandAreaCenter2: "
      + neighbouringLandAreaCenter2);
   
   vector neighbouringLandAreaScoutPoint1 = neighbouringLandAreaCenter1;
   vector canPathTestVector1 = cInvalidVector;
   
   vector directionVector1 = xsVectorNormalize(closestFishPosition - neighbouringLandAreaCenter1) * 5.0;
   int fishLandDistance1 = distance(closestFishPosition, neighbouringLandAreaCenter1);
   int amountOfSteps1 = fishLandDistance1 / 5;
   
   // We take "steps" from the center of the land area towards the center of the fishing area until we approximately reach the
   // shoreline.
   for (i = 1; < amountOfSteps1)
   {
      canPathTestVector1 = neighbouringLandAreaCenter1 + (directionVector1 * i);
      debugExploration("i: " + i + ", canPathTestVector1: " + canPathTestVector1 +
         " with type: " + kbAreaGetType(kbAreaGetIDByPosition(canPathTestVector1)));
      if (kbAreaGetType(kbAreaGetIDByPosition(canPathTestVector1)) == -1)
      {
         neighbouringLandAreaScoutPoint1 = canPathTestVector1;
      }
      else
      {
         break;
      }
   }
   aiPlanAddWaypoint(explorePlanID, neighbouringLandAreaScoutPoint1); // Add the point to the scout plan.
   
   // Point 2 can still be invalid at this point so check for it.
   if (neighbouringLandAreaCenter2 != cInvalidVector)
   {
      vector neighbouringLandAreaScoutPoint2 = neighbouringLandAreaCenter2;
      vector canPathTestVector2 = cInvalidVector;
      
      vector directionVector2 = xsVectorNormalize(closestFishPosition - neighbouringLandAreaCenter2) * 5.0;
      int fishLandDistance2 = distance(closestFishPosition, neighbouringLandAreaCenter2);
      int amountOfSteps2 = fishLandDistance2 / 5;
      
      for (i = 1; < amountOfSteps2)
      {
         canPathTestVector2 = neighbouringLandAreaCenter2 + (directionVector2 * i);
         debugExploration("i: " + i + ", canPathTestVector2: " + canPathTestVector2 +
            " with type: " + kbAreaGetType(kbAreaGetIDByPosition(canPathTestVector2)));
         if (kbAreaGetType(kbAreaGetIDByPosition(canPathTestVector2)) == -1)
         {
            neighbouringLandAreaScoutPoint2 = canPathTestVector2;
         }
         else
         {
            break;
         }
      }
      aiPlanAddWaypoint(explorePlanID, neighbouringLandAreaScoutPoint2); // Add the point to the scout plan.
   }
   
   xsEnableRule("enableTreasureGatheringAgain");
}

//==============================================================================
// addHeroTypesToPlan
//==============================================================================
void addHeroTypesToPlan(int planID = -1)
{
   switch (cMyCiv)
   {
      case cCivDEInca:
      {
         aiPlanAddUnitType(planID, cUnitTypedeIncaWarChief, 1, 1, 1);
         break;
      }
      case cCivXPAztec:
      {
         aiPlanAddUnitType(planID, cUnitTypexpAztecWarchief, 1, 1, 1);
         break;
      }
      case cCivXPIroquois:
      {
         aiPlanAddUnitType(planID, cUnitTypexpIroquoisWarChief, 1, 1, 1);
         break;
      }
      case cCivXPSioux:
      {
         aiPlanAddUnitType(planID, cUnitTypexpLakotaWarchief, 1, 1, 1);
         break;
      }
      case cCivCaribsMain:
      {
         aiPlanAddUnitType(planID, cUnitTypeCaribWarChief, 1, 1, 1);
         break;
      }
      case cCivMayans:
      {
         aiPlanAddUnitType(planID, cUnitTypeMayanWarChief, 1, 1, 1);
         break;
      }
      case cCivCherokeeMain:
      {
         aiPlanAddUnitType(planID, cUnitTypeCherokeeWarChief, 1, 1, 1);
         break;
      }
      case cCivTupiMain:
      {
         aiPlanAddUnitType(planID, cUnitTypeTupiWarChief, 1, 1, 1);
         break;
      }
      case cCivInuitsMain:
      {
         aiPlanAddUnitType(planID, cUnitTypeInuitWarChief, 1, 1, 1);
         break;
      }
      case cCivCharrua:
      {
         aiPlanAddUnitType(planID, cUnitTypeCharruaWarchief, 1, 1, 1);
         break;
      }
      case cCivCalusa:
      {
         aiPlanAddUnitType(planID, cUnitTypeCalusaWarChief, 1, 1, 1);
         break;
      }
      case cCivMuisca:
      {
         aiPlanAddUnitType(planID, cUnitTypeMuiscaWarChief, 1, 1, 1);
         break;
      }
      case cCivChinese:
      {
         aiPlanAddUnitType(planID, cUnitTypeypMonkChinese, 1, 1, 1);
         break;
      }
      case cCivIndians:
      {
         aiPlanAddUnitType(planID, cUnitTypeypMonkIndian, 1, 1, 1);
         aiPlanAddUnitType(planID, cUnitTypeypMonkIndian2, 1, 1, 1);
         break;
      }
      case cCivJapanese:
      {
         aiPlanAddUnitType(planID, cUnitTypeypMonkJapanese, 1, 1, 1);
         aiPlanAddUnitType(planID, cUnitTypeypMonkJapanese2, 1, 1, 1);
         break;
      }
      case cCivDEInca:
      {
         aiPlanAddUnitType(planID, cUnitTypedeIncaWarChief, 1, 1, 1);
         break;
      }
      case cCivPirates:
      {
         aiPlanAddUnitType(planID, cUnitTypePirateCaptain, 1, 1, 1);
         break;
         aiPlanAddUnitType(planID, cUnitTypeMacaque, 1, 1, 1);
         break;
      }
      case cCivCowboys:
      {
         aiPlanAddUnitType(planID, cUnitTypeCowboyPointRider, 1, 1, 1);
         break;
         aiPlanAddUnitType(planID, cUnitTypeExplorerDog, 1, 1, 1);
         break;
      }
      case cCivRapaNuy:
      {
         aiPlanAddUnitType(planID, cUnitTypeRapaNuyChief, 1, 1, 1);
         break;
      }
      case cCivDEEthiopians:
      {
         aiPlanAddUnitType(planID, cUnitTypedePrince, 1, 1, 1);
         break;
      }
      case cCivDEHausa:
      {
         aiPlanAddUnitType(planID, cUnitTypedeEmir, 1, 1, 1);
         break;
      }
      case cCivEgyptians:
      {
         aiPlanAddUnitType(planID, cUnitTypeEgyptianSultan, 1, 1, 1);
         break;
      }
      case cCivMoroccans:
      {
         aiPlanAddUnitType(planID, cUnitTypeBerberSultan, 1, 1, 1);
         break;
      }
      case cCivYorubaMain:
      {
         aiPlanAddUnitType(planID, cUnitTypeYorubaOba, 1, 1, 1);
         break;
      }
      case cCivZulu:
      {
         aiPlanAddUnitType(planID, cUnitTypeZuluShaka, 1, 1, 1);
         break;
      }
      case cCivDEAmericans:
      case cCivDEMexicans:
      {
         aiPlanAddUnitType(planID, cUnitTypedePadre, 1, 1, 1);
         aiPlanAddUnitType(planID, cUnitTypedeGeneral, 1, 1, 1);
         break;
      }
      case cCivDEMaltese:
      {
         aiPlanAddUnitType(planID, cUnitTypedeGrandMaster, 1, 1, 1);
         break;
      }
      case cCivDEPolish:
      {
         aiPlanAddUnitType(planID, cUnitTypedeHetman, 1, 1, 1);
         break;
      }
      case cCivGeorgians:
      {
         aiPlanAddUnitType(planID, cUnitTypeCaucasianLord, 1, 1, 1);
         break;
      }
      case cCivArmenians:
      {
         aiPlanAddUnitType(planID, cUnitTypeCaucasianLord, 1, 1, 1);
         break;
      }
      default:
      {
         aiPlanAddUnitType(planID, cUnitTypeExplorer, 1, 1, 1);
         break;
      }
   }
}

//==============================================================================
// treasureCollectorMonitor
//==============================================================================
rule treasureCollectorMonitor
inactive
minInterval 15
{
   static int planID = -1;
   if (cvOkToGatherNuggets == false)
   {
      aiPlanDestroy(planID);
      return;
   }

   debugExploration("--- Running rule treasureCollectorMonitor ---");

   // Always reset interval, we mess with it later.
   xsSetRuleMinInterval("treasureCollectorMonitor", 15);

   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      aiPlanDestroy(planID);
      debugExploration("We have no main base, don't start gallivanting for treasures.");
      return;
   }
   if (kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateABQ) == 0)
   {
      aiPlanDestroy(planID);
      debugExploration("We have no TCs, don't start gallivanting for treasures.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      aiPlanDestroy(planID);
      debugExploration("We're defensively overrun, stop gathering treasures.");
      return;
   }

   if (aiPlanGetIsIDValid(planID) == true)
   {
      // Keep checking this more often so we can analyze our active plan.
      xsSetRuleMinInterval("treasureCollectorMonitor", 5);
      debugExploration("We already have an active treasure gathering plan going, see if it should remain.");
      if (aiPlanGetNumberVariableValues(planID, cExplorePlanNuggetsToGather) == 0)
      {
         debugExploration("We've gathered all the assigned treasures, stop the plan.");
         aiPlanDestroy(planID);
      }
      if (aiPlanGetNumberUnits(planID, cUnitTypeHero, true) == 0)
      {
         debugExploration("Our hero in the plan has been removed/died, stop the plan.");
         aiPlanDestroy(planID);
      }
      return;
   }

   int queryID = createSimpleUnitQuery(cUnitTypeAbstractNuggetLand, 0, cUnitStateABQ, kbBaseGetLocation(cMyID, mainBaseID), 80.0);
   kbUnitQuerySetAreaGroupID(queryID, kbAreaGroupGetIDByPosition(kbBaseGetLocation(cMyID, mainBaseID)));
   int numTreasures = kbUnitQueryExecute(queryID);
   debugExploration("We see " + numTreasures + " treasures around our main base.");
   static int noTreasureCounter = 0;
   if (numTreasures == 0)
   {
      noTreasureCounter++;
      if (noTreasureCounter > 15)
      {
         debugExploration("We haven't seen treasures around our base for a long time, expect they're all taken, disabling.");
         xsDisableRule("treasureCollectorMonitor");
      }
      return;
   }
   noTreasureCounter = 0;
   if (aiPlanGetIsIDValid(gLandReservePlan) == false || aiPlanGetNumberUnits(gLandReservePlan, -1, false) < 10)
   {
      debugExploration("We don't have enough units in our reserve plan to assign to the treasure hunting.");
      return;
   }
   if (aiPlanGetIsIDValid(gHeroControlPlanID) == false || aiPlanGetNumberUnits(gHeroControlPlanID, -1, false) == 0)
   {
      debugExploration("We don't have an available hero to assign to the treasure hunting.");
      return;
   }

   planID = aiPlanCreate("Treasure Claiming", cPlanExplore);
   aiPlanSetDesiredPriority(planID, 75);
   addHeroTypesToPlan(planID);
   aiPlanAddUnitType(planID, cUnitTypeLogicalTypeLandMilitary, 10, 10, 10);
   aiPlanSetVariableBool(planID, cExplorePlanOkToGatherNuggets, 0, true);
   aiPlanSetBaseID(planID, mainBaseID);
   aiPlanSetActive(planID);
   aiPlanSetNumberVariableValues(planID, cExplorePlanNuggetsToGather, numTreasures);
   for (int i = 0; i < numTreasures; i++)
   {
      debugExploration("   We're going to gather treasure ID: " + kbUnitQueryGetResult(queryID, i) + ".");
      aiPlanSetVariableInt(planID, cExplorePlanNuggetsToGather, i, kbUnitQueryGetResult(queryID, i));
   }
}

//==============================================================================
/* heroMonitor

   If it's off, make sure the explore plan is killed.
   If it's on, make sure the explore plan is active.

   Initially, the explore plan gets an explorer plus 5/15/20 military units,
   so that it can effectively gather nuggets. We switch out of this mode 3 minutes
   after reaching age 2, unless the explore plan is in nugget gathering mode.
*/
//==============================================================================
rule heroMonitor
inactive
minInterval 10
{
   // Don't do anything if we have no TC, we may need our Hero to build it.
   if (kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateABQ) == 0 && getUnit(cUnitTypeCoveredWagon, cMyID, cUnitStateAlive) == -1)
   {
      if (aiPlanGetIsIDValid(gHeroExplorePlanID) == true)
      {
         aiPlanDestroy(gHeroExplorePlanID);
         gHeroExplorePlanID = -1;
      }
      return;
   }

   int time = xsGetTime();
   static bool hasExploredShoreline = false;
   int() createExplorerControlPlan = []() -> int
   {
      int controlPlan = aiPlanCreate("Explorer control plan", cPlanCombat);
      int mainBaseID = kbBaseGetMainID(cMyID);
      addHeroTypesToPlan(controlPlan);
      aiPlanSetVariableInt(controlPlan, cCombatPlanCombatType, 0, cCombatPlanCombatTypeDefend);
      aiPlanSetVariableInt(controlPlan, cCombatPlanTargetMode, 0, cCombatPlanTargetModePoint);
      aiPlanSetVariableFloat(controlPlan, cCombatPlanTargetEngageRange, 0, 20.0); // Tight
      aiPlanSetVariableFloat(controlPlan, cCombatPlanGatherDistance, 0, 20.0);
      aiPlanSetInitialPosition(controlPlan, kbBaseGetLocation(cMyID, mainBaseID));
      aiPlanSetVariableInt(controlPlan, cCombatPlanRefreshFrequency, 0, 1000);
      if (civIsNative() == false)
      {
         aiPlanSetDesiredPriority(controlPlan, 45); // Above defending and attacking, belowing building stuff.
      }
      else
      {
         aiPlanSetDesiredPriority(controlPlan, 35); // Above defending below attacking, we do want war chiefs in attacks for the aura.
      }
      if (cDifficultyCurrent >= cDifficultyHard)
      {
         aiPlanSetVariableInt(controlPlan, cCombatPlanRetreatMode, 0, cCombatPlanRetreatModeOutnumbered);
      }
      aiPlanSetActive(controlPlan);
      xsEnableRule("treasureCollectorMonitor");
      return controlPlan;
   };

   // If we're too long in Commerce we're also gonna stand around.
   if ((xsArrayGetInt(gMyAgeTime, cAge2) >= 0 && (time - xsArrayGetInt(gMyAgeTime, cAge2)) > 30000) || cvOkToExplore == false ||
       aiGetGameMode() == cGameModeDeathmatch)
   {
      if (aiPlanGetIsIDValid(gHeroExplorePlanID) == true)
      {
         aiPlanDestroy(gHeroExplorePlanID);
         gHeroExplorePlanID = -1;
      }
      if (aiPlanGetIsIDValid(gHeroControlPlanID) == false)
      {
         gHeroControlPlanID = createExplorerControlPlan();
      }
      vector loc = kbBaseGetMilitaryGatherPoint(cMyID, kbBaseGetMainID(cMyID));
      if (cvDefendOverrideLocation != cInvalidVector)
      {
         loc = cvDefendOverrideLocation;
      }
      if (loc != cInvalidVector)
      {
         aiPlanSetVariableVector(gHeroControlPlanID, cCombatPlanTargetPoint, 0, loc);
         aiPlanSetVariableVector(gHeroControlPlanID, cCombatPlanGatherPoint, 0, loc);
      }
      return;
   }

   if (aiPlanGetIsIDValid(gHeroExplorePlanID) == true)
   {
      return;
   }

   gHeroExplorePlanID = aiPlanCreate("Explorer scout plan", cPlanExplore);
   aiPlanSetDesiredPriority(gHeroExplorePlanID, 75);
   addHeroTypesToPlan(gHeroExplorePlanID);
   // Add starting units.
   if (cMyCiv == cCivXPAztec)
   {
      aiPlanAddUnitType(gHeroExplorePlanID, cUnitTypedeEagleScout, 1, 1, 1);
   }
   else if (cMyCiv == cCivChinese)
   {
      aiPlanAddUnitType(gHeroExplorePlanID, cUnitTypeypMonkDisciple, 1, 1, 1);
   }
   else if (cMyCiv == cCivSpanish)
   {
      aiPlanAddUnitType(gHeroExplorePlanID, cUnitTypeWarDog, 1, 1, 1);
   }
   aiPlanSetVariableBool(gHeroExplorePlanID, cExplorePlanOkToGatherNuggets, 0, cvOkToGatherNuggets);

   aiPlanSetBaseID(gHeroExplorePlanID, kbBaseGetMainID(cMyID));
   aiPlanSetVariableBool(gHeroExplorePlanID, cExplorePlanDoLoops, 0, true);
   aiPlanSetVariableInt(gHeroExplorePlanID, cExplorePlanNumberOfLoops, 0, 1);
   if (gGoodFishingMap == true)
   {
      if (hasExploredShoreline == false)
      {
         exploreScoutShoreline(gHeroExplorePlanID);
         hasExploredShoreline = true;
      }
   }
   if (btRushBoom > 0.0)
   {
      aiPlanAddWaypoint(gHeroExplorePlanID, guessEnemyLocation());
   }
   aiPlanSetActive(gHeroExplorePlanID);
}

//==============================================================================
// exploreMonitor
//==============================================================================
rule exploreMonitor
inactive
minInterval 10
{
   if (cvOkToExplore == false)
   {
      return;
   }

   debugExploration("--- Running rule exploreMonitor ---");

   // We take our units from here, needs to be valid.
   if (aiPlanGetIsIDValid(gLandReservePlan) == false)
   {
      debugExploration("Land reserve plan isn't valid, can't do anything.");
      return;
   }

   if (aiPlanGetIsIDValid(gLandExplorePlanID) == false)
   {
      gLandExplorePlanID = aiPlanCreate("Land Explore", cPlanExplore);
      aiPlanSetDesiredPriority(gLandExplorePlanID, 99);
      aiPlanSetBaseID(gLandExplorePlanID, kbBaseGetMainID(cMyID));
      aiPlanSetVariableBool(gLandExplorePlanID, cExplorePlanDoLoops, 0, false);
      aiPlanSetNoMoreUnits(gLandExplorePlanID, true); // Manual assignment.
      aiPlanSetActive(gLandExplorePlanID);
   }

   if (aiPlanGetNumberUnits(gLandExplorePlanID, -1, true) == 0)
   {
      debugExploration("Explore plan has no units, trying to find some now.");
      findScoutingUnit(gLandExplorePlanID, gDebugExplorationID);
   }
   else
   {
      debugExploration("Explore plan already has enough units in it.");
   }
}

//==============================================================================
// balloonMonitor
// We never get these balloons, but w/e.
//==============================================================================
rule balloonMonitor
inactive
minInterval 10
{
   if (cvOkToExplore == false)
   {
      return;
   }
   // Create plan only when a Balloon is available.
   if (kbUnitCount(cMyID, cUnitTypexpAdvancedBalloon) == 0)
   {
      return;
   }
   
   // Create explore plan.
   int balloonExplore = aiPlanCreate("Balloon Explore", cPlanExplore);
   aiPlanSetDesiredPriority(balloonExplore, 99);
   aiPlanAddUnitType(balloonExplore, cUnitTypexpAdvancedBalloon, 1, 1, 1);
   aiPlanSetBaseID(balloonExplore, kbBaseGetMainID(cMyID));
   aiPlanSetVariableBool(balloonExplore, cExplorePlanDoLoops, 0, false);
   aiPlanSetActive(balloonExplore);
   
   xsDisableRule("balloonMonitor");
}

//==============================================================================
// envoyMonitor
//==============================================================================
rule envoyMonitor
inactive
minInterval 10
{
   if (cvOkToExplore == false)
   {
      return;
   }

   static int envoyMaintainPlanID = -1;
   if (envoyMaintainPlanID < 0)
   {
      envoyMaintainPlanID = createSimpleMaintainPlan(cUnitTypeEnvoy, 1, false, kbBaseGetMainID(cMyID));
   }

   int queryID = createSimpleUnitQuery(cUnitTypeEnvoy);
   int numResults = kbUnitQueryExecute(queryID);
   for (int i = 0; i < numResults; i++)
   {
      int envoyID = kbUnitQueryGetResult(queryID, i);
      int planID = kbUnitGetPlanID(envoyID);
      if (planID == -1 || (aiPlanGetType(planID) != cPlanExplore && aiPlanGetType(planID) != cPlanTransport))
      {
         int envoyExplorePlanID = aiPlanCreate("Envoy Explore", cPlanExplore);
         aiPlanSetDesiredPriority(envoyExplorePlanID, 99);
         aiPlanAddUnitType(envoyExplorePlanID, cUnitTypeEnvoy, 1, 1, 1);
         aiPlanAddUnit(envoyExplorePlanID, envoyID);
         aiPlanSetBaseID(envoyExplorePlanID, kbBaseGetMainID(cMyID));
         aiPlanSetVariableBool(envoyExplorePlanID, cExplorePlanDoLoops, 0, false);
         aiPlanSetActive(envoyExplorePlanID);
         aiPlanSetDestroyWhenNoUnitsLeft(envoyExplorePlanID);
      }
   }
}

//==============================================================================
// nativeScoutMonitor
//==============================================================================
rule nativeScoutMonitor
inactive
minInterval 10
{
   if (cvOkToExplore == false)
   {
      return;
   }

   static int nativeScoutMaintainPlanID = -1;
   if (nativeScoutMaintainPlanID < 0)
   {
      nativeScoutMaintainPlanID = createSimpleMaintainPlan(cUnitTypeNativeScout, 1, false, kbBaseGetMainID(cMyID));
   }

   int queryID = createSimpleUnitQuery(cUnitTypeNativeScout);
   int numResults = kbUnitQueryExecute(queryID);
   for (int i = 0; i < numResults; i++)
   {
      int nativeScoutID = kbUnitQueryGetResult(queryID, i);
      int planID = kbUnitGetPlanID(nativeScoutID);
      if (planID == -1 || (aiPlanGetType(planID) != cPlanExplore && aiPlanGetType(planID) != cPlanTransport))
      {
         int nativeScoutExplorePlanID = aiPlanCreate("Native Scout Explore", cPlanExplore);
         aiPlanSetDesiredPriority(nativeScoutExplorePlanID, 99);
         aiPlanAddUnitType(nativeScoutExplorePlanID, cUnitTypeNativeScout, 1, 1, 1);
         aiPlanAddUnit(nativeScoutExplorePlanID, nativeScoutID);
         aiPlanSetBaseID(nativeScoutExplorePlanID, kbBaseGetMainID(cMyID));
         aiPlanSetVariableBool(nativeScoutExplorePlanID, cExplorePlanDoLoops, 0, false);
         aiPlanSetActive(nativeScoutExplorePlanID);
         aiPlanSetDestroyWhenNoUnitsLeft(nativeScoutExplorePlanID);
      }
   }
}

//==============================================================================
// mongolScoutMonitor
// Very rare we see these units.
//==============================================================================
rule mongolScoutMonitor
inactive
minInterval 10
{
   // Create plan only when mongol scout available.
   if (kbUnitCount(cMyID, cUnitTypeypMongolScout) == 0)
   {
      return;
   }
   
   // Create explore plan.
   int mongolExplore = aiPlanCreate("Mongol Explore", cPlanExplore);
   aiPlanSetDesiredPriority(mongolExplore, 99);
   aiPlanAddUnitType(mongolExplore, cUnitTypeypMongolScout, 1, 1, 1);
   aiPlanSetBaseID(mongolExplore, kbBaseGetMainID(cMyID));
   aiPlanSetVariableBool(mongolExplore, cExplorePlanDoLoops, 0, false);
   aiPlanSetActive(mongolExplore);
   
   xsDisableRule("mongolScoutMonitor");
}

//==============================================================================
// chasquiMonitor
//==============================================================================
rule chasquiMonitor
inactive
minInterval 10
{
   if (cvOkToExplore == false)
   {
      return;
   }

   static int chasquiMaintainPlanID = -1;
   if (chasquiMaintainPlanID < 0)
   {
      chasquiMaintainPlanID = createSimpleMaintainPlan(cUnitTypedeChasqui, 1, false, kbBaseGetMainID(cMyID));
   }

   int queryID = createSimpleUnitQuery(cUnitTypedeChasqui);
   int numResults = kbUnitQueryExecute(queryID);
   for (int i = 0; i < numResults; i++)
   {
      int chasquiID = kbUnitQueryGetResult(queryID, i);
      int planID = kbUnitGetPlanID(chasquiID);
      if (planID == -1 || (aiPlanGetType(planID) != cPlanExplore && aiPlanGetType(planID) != cPlanTransport))
      {
         int chasquiExplorePlanID = aiPlanCreate("Chasqui Explore", cPlanExplore);
         aiPlanSetDesiredPriority(chasquiExplorePlanID, 99);
         aiPlanAddUnitType(chasquiExplorePlanID, cUnitTypedeChasqui, 1, 1, 1);
         aiPlanAddUnit(chasquiExplorePlanID, chasquiID);
         aiPlanSetBaseID(chasquiExplorePlanID, kbBaseGetMainID(cMyID));
         aiPlanSetVariableBool(chasquiExplorePlanID, cExplorePlanDoLoops, 0, false);
         aiPlanSetActive(chasquiExplorePlanID);
         aiPlanSetDestroyWhenNoUnitsLeft(chasquiExplorePlanID);
      }
   }
}