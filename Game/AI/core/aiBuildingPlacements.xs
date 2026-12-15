//==============================================================================
/* aiBuildingPlacements.xs

   This file is intended for any build plan setup logic.

*/
//==============================================================================

//==============================================================================
// getDockWaterPosition
//==============================================================================
vector getDockWaterPosition(vector mainBaseLocation = cInvalidVector)
{
   static int validVectors = -1;
   static vector lastMainBaseLocation = cInvalidVector;
   // We calculate once where we can build Docks, take 4 quadrants.
   if (validVectors == -1)
   {
      // Start with the navy vec, then add onto it.
      validVectors = xsArrayCreateVector(0, cInvalidVector, "Valid Dock vectors");
   }

   if (lastMainBaseLocation != mainBaseLocation)
   {
      debugBuildings("Analyzing valid Dock placement position for mainbase position: " + mainBaseLocation + ".");
      xsArrayResizeVector(validVectors, 0);

      int numValidVectors = 0;
      if (gNavyVec != cInvalidVector)
      {
         numValidVectors++;
         xsArrayResizeVector(validVectors, numValidVectors);
         xsArraySetVector(validVectors, numValidVectors - 1, gNavyVec);
         debugBuildings("We have a valid gNavyVec to add as an orientation position.");
      }
      vector frontVector = kbBaseGetFrontVector(cMyID, kbBaseGetMainID(cMyID));
      for (int iQuadrant = 0; iQuadrant < 4; iQuadrant++)
      {
         vector temp = cInvalidVector;
         if (iQuadrant == cBuildingPlacementPreferenceBack)
         {
            temp = xsVectorSet(xsVectorGetX(frontVector) * -1.0, 0.0, xsVectorGetZ(frontVector) * -1.0);
         }
         else if (iQuadrant == cBuildingPlacementPreferenceFront)
         {
            temp = frontVector;
         }
         else if (iQuadrant == cBuildingPlacementPreferenceLeft)
         {
            temp = xsVectorSet(xsVectorGetZ(frontVector) * -1.0, 0.0, xsVectorGetX(frontVector));
         }
         else if (iQuadrant == cBuildingPlacementPreferenceRight)
         {
            temp = xsVectorSet(xsVectorGetZ(frontVector), 0.0, xsVectorGetX(frontVector) * -1.0);
         }
         else
         {
            aiEchoWarning("Loop wrong.");
         }

         temp *= 100.0;
         temp = xsVectorSet(xsVectorGetX(mainBaseLocation) + xsVectorGetX(temp), 0.0, xsVectorGetZ(mainBaseLocation) + xsVectorGetZ(temp));
         // Clamp this vector.
         if (xsVectorGetX(temp) < 0.0)
         {
            xsVectorSetX(temp, 1.0);
         }
         else if (xsVectorGetX(temp) > kbGetMapXSize())
         {
            xsVectorSetX(temp, kbGetMapXSize() - 1.0);
         }
         if (xsVectorGetZ(temp) < 0.0)
         {
            xsVectorSetZ(temp, 1.0);
         }
         else if (xsVectorGetZ(temp) > kbGetMapZSize())
         {
            xsVectorSetZ(temp, kbGetMapZSize() - 1.0);
         }

         vector waterEdge = getWaterEdge(mainBaseLocation, temp, true);
         if (waterEdge == cInvalidVector)
         {
            debugBuildings("Could not find a water edge for quadrant: " + iQuadrant + ".");
            continue;
         }
         debugBuildings("Found water edge for quadrant: " + iQuadrant + " at " + waterEdge + ".");
         numValidVectors++;
         xsArrayResizeVector(validVectors, numValidVectors);
         xsArraySetVector(validVectors, numValidVectors - 1, waterEdge);
      }
   }

   int arraySize = xsArrayGetSize(validVectors);
   if (arraySize == 0)
   {
      return cInvalidVector;
   }
   if (arraySize == 1)
   {
      return xsArrayGetVector(validVectors, 0);
   }
   // Random position to vary Dock placement.
   int rand = aiRandInt(arraySize);
   return xsArrayGetVector(validVectors, rand);
}

//==============================================================================
// buildingPlacementFailedHandler
//==============================================================================
void buildingPlacementFailedHandler(int baseID = -1, int puid = -1)
{
   debugBuildings("!!!!!!!!!!!!!!");
   debugBuildings("Building placement for " + kbGetProtoUnitName(puid) + " failed inside base: " + baseID + ".");
   if (puid == gDockUnit)
   {
      return;
   }
   if ((puid == cUnitTypedeTorp) && (cMyCiv == cCivDESwedish))
   {
      int last = xsArrayGetSize(gTorpPositionsToAvoid);
      xsArrayResizeVector(gTorpPositionsToAvoid, last + 1);
      xsArraySetVector(gTorpPositionsToAvoid, last - 1, gTorpPosition);
      return;
   }
   if (puid == cUnitTypedeField)
   {
      int numberFullGranaries = xsArrayGetSize(gFullGranaries);
      for (i = 0; < numberFullGranaries)
      {
         int granaryID = xsArrayGetInt(gFullGranaries, i);
         if (granaryID == gFieldGranaryID)
         {
            break;
         }
         if (granaryID >= 0 && kbUnitGetPlayerID(granaryID) == cMyID)
         {
            continue;
         }
         xsArraySetInt(gFullGranaries, i, gFieldGranaryID);
         break;
      }
   }
   if (baseID < 0)
   {
      return;
   }
   
   if (baseID == kbBaseGetMainID(cMyID) && cvAllowedToIncreaseMainBaseSize == false)
   {
      return;
   }

   static int basesToAvoid = -1;
   static int lastExpansionTime = 0;
   bool expand = true;
   
   if (basesToAvoid < 0)
   {
      basesToAvoid = xsArrayCreateInt(10, -1, "Bases to avoid expanding");
   }
   
   for (i = 0; < 10)
   {
      if (xsArrayGetInt(basesToAvoid, i) == baseID)
      {
         expand = false;
         break;
      }
   }
   
   float newDistance = 0.0;
   if (expand == true)
   {
      vector baseLocation = kbBaseGetLocation(cMyID, baseID);
      int baseAreaGroup = kbAreaGroupGetIDByPosition(baseLocation);
      int numberAreas = kbAreaGetNumber();
      newDistance = kbBaseGetDistance(cMyID, baseID) + 10.0;
      if (newDistance >= 80.0)
      {
         for (j = 0; < 10)
         {
            if (xsArrayGetInt(basesToAvoid, j) == -1)
            {
               xsArraySetInt(basesToAvoid, baseID);
               break;
            }
         }
         debugBuildings("This base's size is already too big, don't expand further anymore.");
         debugBuildings("Don't expand this base.");
         return;
      }

      // Make sure new areas we cover are in the same area group.
      for (i = 0; < numberAreas)
      {
         vector location = kbAreaGetCenter(i);
         // Area too far away, don't care.
         if (distance(location, baseLocation) > newDistance)
         {
            continue;
         }
         // Area is in the same group as ours, don't care.
         if (kbAreaGroupGetIDByPosition(location) == baseAreaGroup)
         {
            continue;
         }
         // Area is not land, don't care.
         if (kbAreaGroupGetType(kbAreaGroupGetIDByPosition(location)) != cAreaGroupTypeLand)
         {
            continue;
         }
         // We would now expand to an area that's not accessible to us, don't expand.
         for (j = 0; < 10)
         {
            if (xsArrayGetInt(basesToAvoid, j) == -1)
            {
               xsArraySetInt(basesToAvoid, baseID);
               break;
            }
         }
         expand = false;
         break;
      }
   }
   
   if (expand == false)
   {
      debugBuildings("Don't expand this base.");
      return;
   }
   
   int time = xsGetTime();
   if ((time - lastExpansionTime) > 1 * 60 * 1000)
   {
      debugBuildings("Expanding base " + baseID + " to " + newDistance + ".");
      kbBaseSetPositionAndDistance(cMyID, baseID, baseLocation, newDistance);
      lastExpansionTime = time;
   }
}

//==============================================================================
// selectClosestBuildPlanPosition
// Find the closest location to the unit to build.
//==============================================================================
void selectClosestBuildPlanPosition(int planID = -1, int baseID = -1)
{
   aiPlanSetVariableBool(planID, cBuildPlanInfluenceAtBuilderPosition, 0, true);
   aiPlanSetVariableFloat(planID, cBuildPlanInfluenceBuilderPositionValue, 0, 100.0);    // 100m range.
   aiPlanSetVariableFloat(planID, cBuildPlanInfluenceBuilderPositionDistance, 0, 200.0); // 200 points max
   aiPlanSetVariableInt(planID, cBuildPlanInfluenceBuilderPositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff
   // Base ID.
   aiPlanSetBaseID(planID, baseID);
}

//==============================================================================
// selectShrineBuildPlanPosition
//==============================================================================
void selectShrineBuildPlanPosition(int planID = -1, int baseID = -1)
{
   if ((gDefenseReflexBaseID == kbBaseGetMainID(cMyID)) || // Don't try to be fancy with Shrines when we're under attack, we need pop.
      (aiGetGameStartingResources() == cGameStartingResourcesInfinite))
   {
      selectClosestBuildPlanPosition(planID, baseID);
      return;
   }
   
   static int huntableQuery = -1;
   static int closeHuntableQuery = -1;
   static int closeShrineQuery = -1;
   static int townCenterQuery = -1;
   static int closeTownCenterQuery = -1;
   
   if (huntableQuery < 0) // First run.
   {
      huntableQuery = kbUnitQueryCreate("Huntable query for Shrine placement");
      kbUnitQuerySetPlayerID(huntableQuery, 0);
      kbUnitQuerySetUnitType(huntableQuery, cUnitTypeHuntable);
      kbUnitQuerySetMaximumDistance(huntableQuery, 100.0);
      kbUnitQuerySetAscendingSort(huntableQuery, true);
      kbUnitQuerySetState(huntableQuery, cUnitStateAlive);
      
      closeHuntableQuery = kbUnitQueryCreate("Close huntable query for Shrine placement");
      kbUnitQuerySetPlayerID(closeHuntableQuery, 0);
      kbUnitQuerySetUnitType(closeHuntableQuery, cUnitTypeHuntable);
      kbUnitQuerySetMaximumDistance(closeHuntableQuery, 15.0);
      kbUnitQuerySetState(closeHuntableQuery, cUnitStateAlive);
      
      closeShrineQuery = kbUnitQueryCreate("Close Shrine query for Shrine placement");
      kbUnitQuerySetPlayerRelation(closeShrineQuery, cPlayerRelationAny);
      kbUnitQuerySetUnitType(closeShrineQuery, cUnitTypeAbstractShrine);
      kbUnitQuerySetMaximumDistance(closeShrineQuery, 25.0);
      kbUnitQuerySetState(closeShrineQuery, cUnitStateABQ);
      
      townCenterQuery = kbUnitQueryCreate("Town Center query for Shrine placement");
      kbUnitQuerySetPlayerID(townCenterQuery, -1);
      kbUnitQuerySetPlayerRelation(townCenterQuery, cPlayerRelationAllyExcludingSelf);
      kbUnitQuerySetUnitType(townCenterQuery, cUnitTypeAgeUpBuilding);
      kbUnitQuerySetState(townCenterQuery, cUnitStateABQ);
      
      closeTownCenterQuery = kbUnitQueryCreate("Close Town Center query for Shrine placement");
      kbUnitQuerySetPlayerID(closeTownCenterQuery, -1);
      kbUnitQuerySetPlayerRelation(closeTownCenterQuery, cPlayerRelationAllyExcludingSelf);
      kbUnitQuerySetUnitType(closeTownCenterQuery, cUnitTypeAgeUpBuilding);
      kbUnitQuerySetMaximumDistance(closeTownCenterQuery, 50.0);
      kbUnitQuerySetState(closeTownCenterQuery, cUnitStateABQ);
   }
   
   vector baseLocation = kbBaseGetLocation(cMyID, baseID);
   kbUnitQuerySetPosition(huntableQuery, baseLocation);
   kbUnitQueryResetResults(huntableQuery);
   int huntableCount = kbUnitQueryExecute(huntableQuery);
   debugBuildings("Shrine placement search found: " + huntableCount + " huntables");
   
   vector townCenterLocation = cInvalidVector;
   kbUnitQueryResetResults(townCenterQuery);
   int tcCount = kbUnitQueryExecute(townCenterQuery);
   int closeTownCenterCount = -1;
   debugBuildings("Shrine placement search found: " + tcCount + " Town Centers");
   
   vector huntLocation = cInvalidVector;
   bool goodPlaceFound = false;
   int closeHuntables = -1;
   int closeShrines = -1;
   bool closeTC = false;
   for (int i = 0; i < huntableCount; i++)
   {
      closeTC = false;
      kbUnitQueryResetResults(closeHuntableQuery);
      kbUnitQueryResetResults(closeShrineQuery);
      huntLocation = kbUnitGetPosition(kbUnitQueryGetResult(huntableQuery, i));
      
      kbUnitQuerySetPosition(closeHuntableQuery, huntLocation);
      kbUnitQuerySetPosition(closeShrineQuery, huntLocation);
      
      closeHuntables = kbUnitQueryExecuteOnQuery(closeHuntableQuery, huntableQuery);
      debugBuildings("Close herdables: " + closeHuntables);
      
      closeShrines = kbUnitQueryExecute(closeShrineQuery);
      debugBuildings("Close Shrines: " + closeShrines);
      
      if (closeHuntables > closeShrines * 4)
      {
         kbUnitQueryResetResults(closeTownCenterQuery);
         kbUnitQuerySetPosition(closeTownCenterQuery, huntLocation);
         closeTownCenterCount = kbUnitQueryExecuteOnQuery(closeTownCenterQuery, townCenterQuery);
         debugBuildings("Close Town Centers: " + closeTownCenterCount);
         
         for (int j = 0; j < closeTownCenterCount; j++)
         {
            // We've found all Town Centers that are within 50 meters of the hunt we found.
            // If that Town Center is within 50 meters of our base we've spawned very close and
            // will build the Shrine anyway. If it's not we don't build the Shrine to prevent stealing hunt.
            townCenterLocation = kbUnitGetPosition(kbUnitQueryGetResult(closeTownCenterQuery, j));
            if (distance(baseLocation, townCenterLocation) < 50.0)
            {
               closeTC = true;
               debugBuildings("Found a Town Center that's too close to the Shrine spot, won't build there");
               break;
            }
         }
         if (closeTC == false)
         {
            debugBuildings("Found a good place to build a shrine at: " + huntLocation);
            goodPlaceFound = true;
            break;
         }
      }
   }
   
   if (goodPlaceFound == true)
   {
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, huntLocation);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 30.0);
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, huntLocation);          // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 100.0);          // 100m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff
   }
   else
   {
      selectClosestBuildPlanPosition(planID, baseID);
   }
}

//==============================================================================
// selectTorpBuildPlanPosition
//==============================================================================
void selectTorpBuildPlanPosition(int planID = -1, int baseID = -1)
{
   if ((gDefenseReflexBaseID == kbBaseGetMainID(cMyID)) || // Don't try to be fancy with Torps when we're under attack, we need pop.
      (aiGetGameStartingResources() == cGameStartingResourcesInfinite))
   {
      selectClosestBuildPlanPosition(planID, baseID);
      return;
   }
   
   static int resourceQuery = -1;
   static int torpQuery = -1;
   
   if (resourceQuery < 0)
   {
      resourceQuery = kbUnitQueryCreate("Resource query for torp placement");
      kbUnitQuerySetPlayerID(resourceQuery, 0);
      kbUnitQuerySetPosition(resourceQuery, kbBaseGetLocation(cMyID, baseID));
      kbUnitQuerySetMaximumDistance(resourceQuery, kbBaseGetMaximumResourceDistance(cMyID, baseID));
      kbUnitQuerySetAscendingSort(resourceQuery, true);
      
      torpQuery = kbUnitQueryCreate("Torp query for torp placement");
      kbUnitQuerySetPlayerRelation(torpQuery, cPlayerRelationAny);
      kbUnitQuerySetUnitType(torpQuery, cUnitTypedeTorp);
   }
   
   int numberFound = 0;
   int numberTorps = kbUnitQueryExecute(torpQuery);
   vector position = cInvalidVector;
   int numberPositionsToAvoid = xsArrayGetSize(gTorpPositionsToAvoid);
   bool goodPlaceFound = false;
   bool isMine = false;
   int unitID = -1;
   int amount = 0;
   int resourceType = cResourceGold;
   int torpID = -1;
   vector positionToAvoid = cInvalidVector;
   
   // Search for mines first.
   kbUnitQuerySetUnitType(resourceQuery, cUnitTypeAbstractMine);
   numberFound = kbUnitQueryExecute(resourceQuery);
   
   for (i = 0; < numberFound)
   {
      unitID = kbUnitQueryGetResult(resourceQuery, i);
      position = kbUnitGetPosition(unitID);
      for (j = 0; < numberPositionsToAvoid - 1)
      {
         positionToAvoid = xsArrayGetVector(gTorpPositionsToAvoid, numberPositionsToAvoid - j - 1);
         if (position == positionToAvoid)
         {
            position = cInvalidVector;
            break;
         }
      }
      if (position == cInvalidVector)
      {
         continue;
      }
      amount = kbUnitGetResourceAmount(unitID, cResourceGold);
      for (j = 0; < numberTorps)
      {
         torpID = kbUnitQueryGetResult(torpQuery, j);
         if (distance(kbUnitGetPosition(torpID), position) >= 24.0)
         {
            continue;
         }
         amount = amount - 500;
      }
      if (amount < 500)
      {
         continue;
      }
      debugBuildings("Found good location to build torp at: " + position + " , resource: " + kbGetResourceName(resourceType));
      goodPlaceFound = true;
      isMine = true;
      break;
   }
   
   if (goodPlaceFound == false)
   {
      kbUnitQuerySetUnitType(resourceQuery, cUnitTypeResource);
      numberFound = kbUnitQueryExecute(resourceQuery);
      
      for (i = 0; < numberFound)
      {
         unitID = kbUnitQueryGetResult(resourceQuery, i);
         // ignore movable resources
         if (kbUnitIsType(unitID, cUnitTypeUnit) == true && kbUnitGetCurrentHitpoints(unitID) > 0.0)
         {
            continue;
         }
         if (kbUnitIsType(unitID, cUnitTypeAbstractMine) == true)
         {
            continue;
         }
         resourceType = cResourceFood;
         if (kbUnitIsType(unitID, cUnitTypeTree) == true)
         {
            resourceType = cResourceWood;
         }
         position = kbUnitGetPosition(unitID);
         for (j = 0; < numberPositionsToAvoid - 1)
         {
            positionToAvoid = xsArrayGetVector(gTorpPositionsToAvoid, numberPositionsToAvoid - j - 1);
            if (position == positionToAvoid)
            {
               position = cInvalidVector;
               break;
            }
         }
         if (position == cInvalidVector)
         {
            continue;
         }
         amount = kbGetAmountValidResourcesByLocation(position, resourceType, cAIResourceSubTypeEasy, 6.0);
         for (j = 0; < numberTorps)
         {
            torpID = kbUnitQueryGetResult(torpQuery, j);
            if (distance(kbUnitGetPosition(torpID), position) >= 20.0)
            {
               continue;
            }
            amount = amount - 500;
         }
         if (amount < 500)
         {
            continue;
         }
         debugBuildings("Found good location to build torp at: " + position + " , resource: " + kbGetResourceName(resourceType));
         goodPlaceFound = true;
         break;
      }
   }
   
   if (goodPlaceFound == true)
   {
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, position);
      if (isMine == true)
      {
         aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 7.99);
         aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionStep, 0, 0.25);
      }
      else
      {
         aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 5.99);
      }
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, position);              // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 100.0);          // 100m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff
      gTorpPosition = position;
   }
   else
   {
      selectClosestBuildPlanPosition(planID, baseID);
   }
}

//==============================================================================
// selectTribalMarketplaceBuildPlanPosition
//==============================================================================
bool selectTribalMarketplaceBuildPlanPosition(int planID = -1, int baseID = -1)
{
   static int mineQuery = -1;
   
   if (mineQuery < 0)
   {
      mineQuery = kbUnitQueryCreate("Mine query for Tribal Marketplace placement");
      kbUnitQuerySetPlayerID(mineQuery, 0);
      kbUnitQuerySetUnitType(mineQuery, cUnitTypeAbstractMine);
      kbUnitQuerySetMaximumDistance(mineQuery, 200.0);
      kbUnitQuerySetAscendingSort(mineQuery, true);
   }
   kbUnitQuerySetPosition(mineQuery, kbBaseGetLocation(cMyID, baseID));
   kbUnitQueryResetResults(mineQuery);
   int mineCount = kbUnitQueryExecute(mineQuery);
   int mineID = -1;
   vector location = cInvalidVector;
   bool goodPlaceFound = false;
   
   debugBuildings("Starting Tribal Marketplace placement search, found: " + mineCount + " mines");
   for (i = 0; < mineCount)
   {
      mineID = kbUnitQueryGetResult(mineQuery, i);
      location = kbUnitGetPosition(mineID);
      // Where should I build?
      if (getUnitCountByLocation(cUnitTypedeFurTrade, cPlayerRelationAny, cUnitStateABQ, location, 15.0) > 0)
      {
         continue;
      }
      goodPlaceFound = true;
      break;
   }
   
   if (goodPlaceFound == true)
   {
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, location);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 30.0);
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, location);              // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 100.0);          // 100m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff

      aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypedeFurTrade);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 10.0);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, -20.0);
      aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear);
      return true;
   }
   
   return false;
}

//==============================================================================
// selectFieldBuildPlanPosition
//==============================================================================
bool selectFieldBuildPlanPosition(int planID = -1, int baseID = -1)
{
   static int granaryQuery = -1;
   
   if (granaryQuery < 0)
   {
      granaryQuery = kbUnitQueryCreate("Granary query for field placement");
      kbUnitQuerySetPlayerID(granaryQuery, cMyID);
      kbUnitQuerySetUnitType(granaryQuery, cUnitTypeAbstractGranary);
      kbUnitQuerySetMaximumDistance(granaryQuery, 200.0);
      kbUnitQuerySetAscendingSort(granaryQuery, true);
   }
   kbUnitQuerySetPosition(granaryQuery, kbBaseGetLocation(cMyID, baseID));
   kbUnitQueryResetResults(granaryQuery);
   int granaryCount = kbUnitQueryExecute(granaryQuery);
   int granaryID = -1;
   vector location = cInvalidVector;
   bool goodPlaceFound = false;
   int size = xsArrayGetSize(gFullGranaries);
   debugBuildings("Starting Field placement search, found: " + granaryCount + " granaries");
   for (i = 0; < granaryCount)
   {
      granaryID = kbUnitQueryGetResult(granaryQuery, i);
      location = kbUnitGetPosition(granaryID);
      // Where should I build?
      if (getUnitCountByLocation(cUnitTypedeField, cMyID, cUnitStateABQ, location, 10.0) >= 8)
      {
         continue;
      }
      bool full = false;
      for (j = 0; < size)
      {
         if (granaryID == xsArrayGetInt(gFullGranaries, j))
         {
            full = true;
            break;
         }
      }
      if (full == true)
      {
         continue;
      }
      goodPlaceFound = true;
      break;
   }
   
   if (goodPlaceFound == true)
   {
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, location);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 10.0);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionStep, 0, 0.25);
      
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, location);              // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 100.0);          // 100m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff
      gFieldGranaryID = granaryID;
   }
   else
   {
      // Build another granary before building a field.
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeAbstractGranary);
      if (planID < 0)
      {
         planID = createSimpleBuildPlan(cUnitTypeAbstractGranary, 1, 70, false, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 60);
      }
      return (false);
   }
   
   return (true);
}

//==============================================================================
// selectBoostableFarmBuildPlanPosition
//==============================================================================
bool selectBoostableFarmBuildPlanPosition(int planID = -1, int baseID = -1)
{
   static int granaryQuery = -1;

   if (granaryQuery < 0)
   {
      granaryQuery = kbUnitQueryCreate("Granary query for field placement");
      kbUnitQuerySetPlayerID(granaryQuery, cMyID);
      kbUnitQuerySetUnitType(granaryQuery, cUnitTypeAbstractGranary);
      kbUnitQuerySetMaximumDistance(granaryQuery, 200.0);
      kbUnitQuerySetAscendingSort(granaryQuery, true);
   }
   kbUnitQuerySetPosition(granaryQuery, kbBaseGetLocation(cMyID, baseID));
   kbUnitQueryResetResults(granaryQuery);
   int granaryCount = kbUnitQueryExecute(granaryQuery);
   int granaryID = -1;
   vector location = cInvalidVector;
   bool goodPlaceFound = false;
   int size = xsArrayGetSize(gFullGranaries);
   debugBuildings("Starting Field placement search, found: " + granaryCount + " granaries");
   for (i = 0; < granaryCount)
   {
      granaryID = kbUnitQueryGetResult(granaryQuery, i);
      location = kbUnitGetPosition(granaryID);
      // Where should I build?
      if (getUnitCountByLocation(cUnitTypeAbstractFarm, cMyID, cUnitStateABQ, location, 10.0) >= 8)
      {
         continue;
      }
      bool full = false;
      for (j = 0; < size)
      {
         if (granaryID == xsArrayGetInt(gFullGranaries, j))
         {
            full = true;
            break;
         }
      }
      if (full == true)
      {
         continue;
      }
      goodPlaceFound = true;
      break;
   }

   if (goodPlaceFound == true)
   {
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, location);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 10.0);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionStep, 0, 0.25);

      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, location);              // Influence toward position
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 100.0);          // 100m range.
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);             // 200 points max
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff
      gFieldGranaryID = granaryID;
   }
   else
   {
      // Build another granary before building a field.
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypeAbstractGranary);
      if (planID < 0)
      {
         planID = createSimpleBuildPlan(cUnitTypeAbstractGranary, 1, 70, false, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
         aiPlanSetDesiredResourcePriority(planID, 60);
      }
      return (false);
   }
   
   return (true);
}

//==============================================================================
// selectMountainMonasteryBuildPlanPosition
// Only used for wagons that go via this code path.
//==============================================================================
void selectMountainMonasteryBuildPlanPosition(int planID = -1, int baseID = -1)
{
   static int mineQuery = -1;
   float maxDistance = kbBaseGetMaximumResourceDistance(cMyID, baseID);
   
   if (mineQuery < 0)
   {
      mineQuery = kbUnitQueryCreate("Mine query for mountain monastery placement");
      kbUnitQuerySetPlayerID(mineQuery, 0);
      kbUnitQuerySetUnitType(mineQuery, cUnitTypeAbstractMine);
      kbUnitQuerySetMaximumDistance(mineQuery, maxDistance);
      kbUnitQuerySetAscendingSort(mineQuery, true);
   }
   kbUnitQuerySetPosition(mineQuery, kbBaseGetLocation(cMyID, baseID));
   kbUnitQueryResetResults(mineQuery);
   int mineCount = kbUnitQueryExecute(mineQuery);
   int mineID = -1;
   vector location = cInvalidVector;
   bool goodPlaceFound = false;
   
   debugBuildings("Starting mountain monastery placement search, found: " + mineCount + " mines");
   for (i = 0; < mineCount)
   {
      mineID = kbUnitQueryGetResult(mineQuery, i);
      location = kbUnitGetPosition(mineID);
      // Where should I build?
      if (getUnitCountByLocation(cUnitTypedeMountainMonastery, cPlayerRelationAny, cUnitStateABQ, location, 5.0) > 0)
      {
         continue;
      }
      goodPlaceFound = true;
      break;
   }
   
   if (goodPlaceFound == true)
   {
      aiPlanSetVariableInt(planID, cBuildPlanSocketID, 0, mineID);
   }
   else
   {
      aiPlanSetBaseID(planID, baseID);
   }
}

//==============================================================================
// FARMING BOOSTER BUILDING SYSTEM
//
// COMPLETELY INDEPENDENT FROM THE GRANARY SYSTEM.
//
// For each civilization:
//
//    1. Determine which concrete building this civ should construct.
//    2. Use gEconUnit as the builder.
//    3. Search every building in farmingboosterBuildings.
//    4. If a Farming Booster exists within 40 units of a target, do nothing.
//    5. Otherwise create a Farming Booster build plan near that target.
//
//==============================================================================


//==============================================================================
// FARMING BOOSTER TARGET BUILDINGS
//
// These are the buildings that should have a Farming Booster near them.
//
// This list is shared by all civilizations.
//
//==============================================================================

int farmingboosterBuildings = -1;
int farmingboosterBuildingCount = 0;


//==============================================================================
// INITIALIZE FARMING BOOSTER TARGET BUILDINGS
//==============================================================================

void initializeFarmingBoosterBuildings()
{
   if (farmingboosterBuildings >= 0)
      return;


   farmingboosterBuildings = xsArrayCreateInt(
      16,
      -1,
      "Farming Booster Target Buildings");


   //===========================================================================
   // ADD TARGET BUILDING TYPES HERE
   //
   // Each individual building of these types becomes a possible target.
   //===========================================================================

   xsArraySetInt(
      farmingboosterBuildings,
      0,
      cUnitTypeMill);

   xsArraySetInt(
      farmingboosterBuildings,
      1,
      cUnitTypePlantation);
	  
   xsArraySetInt(
      farmingboosterBuildings,
      2,
      cUnitTypePlantedForest);


   //===========================================================================
   // NUMBER OF BUILDING TYPES IN THE ARRAY
   //===========================================================================

   farmingboosterBuildingCount = 3;
}


//==============================================================================
// GET FARMING BOOSTER BUILDING FOR CURRENT CIV
//
// IMPORTANT:
// These should be CONCRETE building unit types.
//
// Do NOT use an abstract unit type here.
//
// Return -1 for civilizations that don't use the system.
//==============================================================================

int getFarmingBoosterBuildingType()
{
   int buildingType = -1;


   if (cMyCiv == cCivRomanians)
   {
      buildingType = cUnitTypeRomanianPaintedMonastery;
   }


   return(buildingType);
}


//==============================================================================
// FARMING BOOSTER BUILD PLAN POSITION
//
// Completely independent of the Granary build-plan system.
//
// There is:
//    - No Hunt logic
//    - No first-building logic
//    - No Granary logic
//
// The building is simply encouraged to be constructed around the target
// building passed to this function.
//==============================================================================

void selectFarmingBoosterBuildPlanPosition(
   int planID = -1,
   int baseID = -1,
   int targetBuildingID = -1)
{
   if (planID < 0)
      return;


   //===========================================================================
   // USE MAIN BASE
   //===========================================================================

   aiPlanSetBaseID(
      planID,
      baseID);


   //===========================================================================
   // NO TARGET
   //===========================================================================

   if (targetBuildingID < 0)
      return;


   //===========================================================================
   // GET TARGET POSITION
   //===========================================================================

   vector targetPosition = kbUnitGetPosition(
      targetBuildingID);


   //===========================================================================
   // CENTER BUILD PLAN AROUND TARGET
   //===========================================================================

   aiPlanSetVariableVector(
      planID,
      cBuildPlanCenterPosition,
      0,
      targetPosition);


   aiPlanSetVariableFloat(
      planID,
      cBuildPlanCenterPositionDistance,
      0,
      40.0);


   //===========================================================================
   // INFLUENCE BUILD LOCATION TOWARD TARGET
   //===========================================================================

   aiPlanSetVariableVector(
      planID,
      cBuildPlanInfluencePosition,
      0,
      targetPosition);


   aiPlanSetVariableFloat(
      planID,
      cBuildPlanInfluencePositionDistance,
      0,
      30.0);


   aiPlanSetVariableFloat(
      planID,
      cBuildPlanInfluencePositionValue,
      0,
      200.0);


   aiPlanSetVariableInt(
      planID,
      cBuildPlanInfluencePositionFalloff,
      0,
      cBPIFalloffLinear);


   //===========================================================================
   // BUILDING SPACING
   //===========================================================================

   aiPlanSetVariableFloat(
      planID,
      cBuildPlanBuildingBufferSpace,
      0,
      10.0);
}


//==============================================================================
// FARMING BOOSTER BUILDING MONITOR
//
// Checks every target building every 5 seconds.
//
// If no Farming Booster exists within 40 units:
//
//    Create one Farming Booster build plan.
//
// The builder is ALWAYS gEconUnit for the current civilization.
//
//==============================================================================

rule farmingBoosterBuildingMonitor
inactive
minInterval 5
{
   //===========================================================================
   // VARIABLES
   //===========================================================================

   int farmingBoosterType = -1;

   int targetQuery = -1;
   int boosterQuery = -1;

   int targetTypeIndex = 0;
   int targetIndex = 0;
   int boosterIndex = 0;

   int targetType = -1;
   int targetBuildingID = -1;
   int boosterID = -1;

   int targetCount = 0;
   int nearbyBoosterCount = 0;

   int planID = -1;
   int planState = -1;

   int baseID = -1;

   bool boosterFound = false;


   //===========================================================================
   // GET CIV-SPECIFIC FARMING BOOSTER BUILDING
   //===========================================================================

   farmingBoosterType = getFarmingBoosterBuildingType();


   //===========================================================================
   // THIS CIV DOES NOT USE FARMING BOOSTERS
   //===========================================================================

   if (farmingBoosterType < 0)
      return;


   //===========================================================================
   // INITIALIZE TARGET BUILDING LIST
   //===========================================================================

   initializeFarmingBoosterBuildings();


   if (farmingboosterBuildingCount <= 0)
      return;


   //===========================================================================
   // CHECK FOR AN EXISTING FARMING BOOSTER BUILD PLAN
   //
   // IMPORTANT:
   //
   // We use the build-plan lookup only to determine whether the AI currently
   // has a build plan for THIS building type.
   //
   // If the plan disappears, the rule will be able to create another one on
   // a subsequent update.
   //===========================================================================

   planID = aiPlanGetIDByTypeAndVariableType(
      cPlanBuild,
      cBuildPlanBuildingTypeID,
      farmingBoosterType);


   if (planID >= 0)
   {
      planState = aiPlanGetState(
         planID);


      //=======================================================================
      // IF THE PLAN IS STILL ACTIVE, DON'T CREATE ANOTHER ONE
      //=======================================================================

      if (planState != cPlanStateDone &&
          planState != cPlanStateFailed)
      {
         return;
      }
   }


   //===========================================================================
   // FARMING BOOSTER QUERY
   //===========================================================================

   boosterQuery = kbUnitQueryCreate(
      "Farming Booster Query");


   kbUnitQuerySetPlayerID(
      boosterQuery,
      cMyID);


   kbUnitQuerySetUnitType(
      boosterQuery,
      farmingBoosterType);


   kbUnitQuerySetState(
      boosterQuery,
      cUnitStateAlive);


   //===========================================================================
   // SEARCH EVERY TARGET BUILDING TYPE
   //===========================================================================

   for (targetTypeIndex = 0;
        < farmingboosterBuildingCount)
   {
      targetType = xsArrayGetInt(
         farmingboosterBuildings,
         targetTypeIndex);


      if (targetType < 0)
         continue;


      //=======================================================================
      // TARGET BUILDING QUERY
      //=======================================================================

      targetQuery = kbUnitQueryCreate(
         "Farming Booster Target Query");


      kbUnitQuerySetPlayerID(
         targetQuery,
         cMyID);


      kbUnitQuerySetUnitType(
         targetQuery,
         targetType);


      kbUnitQuerySetState(
         targetQuery,
         cUnitStateAlive);


      kbUnitQueryResetResults(
         targetQuery);


      targetCount = kbUnitQueryExecute(
         targetQuery);


      //=======================================================================
      // CHECK EVERY INDIVIDUAL TARGET BUILDING
      //=======================================================================

      for (targetIndex = 0;
           < targetCount)
      {
         targetBuildingID = kbUnitQueryGetResult(
            targetQuery,
            targetIndex);


         if (targetBuildingID < 0)
            continue;


         //====================================================================
         // CHECK FOR FARMING BOOSTER WITHIN 40 UNITS
         //====================================================================

         kbUnitQuerySetPosition(
            boosterQuery,
            kbUnitGetPosition(
               targetBuildingID));


         kbUnitQuerySetMaximumDistance(
            boosterQuery,
            40.0);


         kbUnitQueryResetResults(
            boosterQuery);


         nearbyBoosterCount = kbUnitQueryExecute(
            boosterQuery);


         boosterFound = false;


         for (boosterIndex = 0;
              < nearbyBoosterCount)
         {
            boosterID = kbUnitQueryGetResult(
               boosterQuery,
               boosterIndex);


            if (boosterID >= 0)
            {
               boosterFound = true;
               break;
            }
         }


         //====================================================================
         // TARGET ALREADY HAS A FARMING BOOSTER
         //====================================================================

         if (boosterFound == true)
            continue;


         //====================================================================
         // CREATE FARMING BOOSTER BUILD PLAN
         //====================================================================

         planID = aiPlanCreate(
            "Farming Booster Build",
            cPlanBuild);


         if (planID < 0)
            return;


         //====================================================================
         // CONCRETE BUILDING TYPE
         //====================================================================

         aiPlanSetVariableInt(
            planID,
            cBuildPlanBuildingTypeID,
            0,
            farmingBoosterType);


         //====================================================================
         // BUILD PRIORITY
         //====================================================================

         aiPlanSetDesiredPriority(
            planID,
            70);


         //====================================================================
         // USE THE CURRENT CIV'S gEconUnit
         //
         // This is deliberately NOT civ-specific.
         //
         // Armenians -> their gEconUnit
         // Romanians -> their gEconUnit
         // Any future civ -> its gEconUnit
         //====================================================================

         aiPlanAddUnitType(
            planID,
            gEconUnit,
            1,
            1,
            1);


         //====================================================================
         // MAIN BASE
         //====================================================================

         baseID = kbBaseGetMainID(
            cMyID);


         //====================================================================
         // SET TARGETED BUILD LOCATION
         //====================================================================

         selectFarmingBoosterBuildPlanPosition(
            planID,
            baseID,
            targetBuildingID);


         //====================================================================
         // ACTIVATE
         //====================================================================

         aiPlanSetActive(
            planID,
            true);


         //====================================================================
         // ONLY CREATE ONE PLAN PER UPDATE
         //====================================================================

         return;
      }
   }
}

//==============================================================================
// selectUniversityBuildPlanPosition
// Only used for wagons that go via this code path.
//==============================================================================
bool selectUniversityBuildPlanPosition(int planID = -1, int baseID = -1)
{
   int queryID = createSimpleUnitQuery(cUnitTypedePalace, cMyID, cUnitStateAlive);
   int numPalaces = kbUnitQueryExecute(queryID);
   int numUniversities = kbUnitCount(cMyID, cUnitTypedeUniversity, cUnitStateAlive);
   // We base our University on unoccupied Palaces, if we don't have any, fail.
   if (numUniversities >= numPalaces)
   {
      return false;
   }
   debugBuildings("We have " + numPalaces + " to base our new University around.");
   for (int i = 0; i < numPalaces; i++)
   {
      int palaceID = kbUnitQueryGetResult(queryID, i);
      vector palacePosition = kbUnitGetPosition(palaceID);
      if (getUnitCountByLocation(cUnitTypedeUniversity, cMyID, cUnitStateABQ, palacePosition, 30.0) > 0)
      {
         continue;
      }
      debugBuildings("We're going to orient our University around Palace :" + palaceID + ".");
      // Basically create a location build plan next to the found Palace.
      aiPlanSetVariableVector(planID, cBuildPlanCenterPosition, 0, palacePosition);
      aiPlanSetVariableFloat(planID, cBuildPlanCenterPositionDistance, 0, 30.0);
      aiPlanSetVariableVector(planID, cBuildPlanInfluencePosition, 0, palacePosition);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionDistance, 0, 30.0);
      aiPlanSetVariableFloat(planID, cBuildPlanInfluencePositionValue, 0, 200.0);
      aiPlanSetVariableInt(planID, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear);
      return true;
   }
   return false;
}

//==============================================================================
// tcPlacedEventHandler
//==============================================================================
void tcPlacedEventHandler(int planID = -1)
{
   int state = aiPlanGetState(planID);
   
   switch (state)
   {
      case cPlanStateBuild:
      {
         if (cvOkToTaunt == true)
         {
            sendStatement(cPlayerRelationAllyExcludingSelf, cAICommPromptToAllyIWillBuildTC,
               kbBuildingPlacementGetResultPosition(aiPlanGetVariableInt(planID, cBuildPlanBuildingPlacementID, 0)));
         }
         break;
      }
   }
}

//==============================================================================
// selectTCBuildPlanPosition
//==============================================================================
void selectTCBuildPlanPosition(int buildPlan = -1, int baseID = -1)
{
   // We need to figure out where to put the new TC.  Start with the current main base as an anchor.
   // From that, check all gold mines within 100 meters and on the same area group.  For each, see if there
   // is a TC nearby, if not, do it.
   // If all gold mines fail, use the main base location and let it sort it out in the build plan, i.e. TCs repel, gold
   // attracts, etc.
   static int mineQuery = -1;
   if (mineQuery < 0)
   {
      mineQuery = kbUnitQueryCreate("Mine query for TC placement");
      kbUnitQuerySetPlayerID(mineQuery, 0);
      kbUnitQuerySetUnitType(mineQuery, cUnitTypeMine);
      kbUnitQuerySetMaximumDistance(mineQuery, 100.0);
      kbUnitQuerySetAscendingSort(mineQuery, true); // Ascending distance from initial location
   }
   kbUnitQuerySetPosition(mineQuery, kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID)));
   kbUnitQueryResetResults(mineQuery);
   int mineCount = kbUnitQueryExecute(mineQuery);
   int mineID = -1;
   vector loc = cInvalidVector;
   int mineAreaGroup = -1;
   int mainAreaGroup = kbAreaGroupGetIDByPosition(kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID)));
   bool found = false;
   debugBuildings("Starting TC placement search, found: " + mineCount + " mines");
   for (i = 0; < mineCount)
   { // Check each mine for a nearby TC, i.e. w/in 30 meters.
      mineID = kbUnitQueryGetResult(mineQuery, i);
      loc = kbUnitGetPosition(mineID);
      mineAreaGroup = kbAreaGroupGetIDByPosition(loc);
      if ((getUnitByLocation(cUnitTypeAgeUpBuilding, cPlayerRelationAny, cUnitStateABQ, loc, 30.0) < 0) &&
          // Not worth building a TC when there are too few tiles (ex. ceylon starting island).
          (mineAreaGroup == mainAreaGroup && getAreaGroupNumberTiles(mineAreaGroup) >= 2000))
      {
         debugBuildings("Found good mine at: " + loc);
         found = true;
         break;
      }
      else
      {
         debugBuildings("Ignoring mine at: " + loc);
      }
   }
   
   // If we found a mine without a nearby TC, use that mine's location.  If not, use the main base.
   if (found == false)
   {
      loc = kbBaseGetLocation(cMyID, baseID);
   }
   // If we have no main base (usually nomad start), and cannot find a mine for placement, just build at the covered
   // wagon position.
   if (loc == cInvalidVector)
   {
      if (aiPlanGetNumberNeededUnits(buildPlan, cUnitTypeCoveredWagon) > 0)
      {
         loc = kbUnitGetPosition(getUnit(cUnitTypeCoveredWagon));
      }
      else // No covered wagon? Find the hero or villager.
      {
         int unitID = getUnit(cUnitTypeHero, cMyID, cUnitStateAlive);
         if (unitID < 0)
         {
            unitID = getUnit(gEconUnit, cMyID, cUnitStateAlive);
         }
         loc = kbUnitGetPosition(unitID);
      }
   }
   
   gTCSearchVector = loc;
   
   // Instead of base ID or areas, use a center position and falloff.
   aiPlanSetVariableVector(buildPlan, cBuildPlanCenterPosition, 0, loc);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanCenterPositionDistance, 0, 50.00);
   
   // Add position influences for trees, gold, TCs.
   aiPlanSetNumberVariableValues(buildPlan, cBuildPlanInfluenceUnitTypeID, 4, true);
   aiPlanSetNumberVariableValues(buildPlan, cBuildPlanInfluenceUnitDistance, 4, true);
   aiPlanSetNumberVariableValues(buildPlan, cBuildPlanInfluenceUnitValue, 4, true);
   aiPlanSetNumberVariableValues(buildPlan, cBuildPlanInfluenceUnitFalloff, 4, true);
   
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeWood);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 0, 30.0);           // 30m range.
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 0, 10.0);              // 10 points per tree
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear); // Linear slope falloff

   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 1, cUnitTypeMine);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 1,
                          40.0);                                                          // 40 meter range for gold
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 1, 300.0);             // 300 points each
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 1, cBPIFalloffLinear); // Linear slope falloff

   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 2, cUnitTypeMine);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 2,
                          10.0);                                               // 10 meter inhibition to keep some space
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 2, -300.0); // -300 points each
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 2, cBPIFalloffNone); // Cliff falloff

   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 3, cUnitTypeAgeUpBuilding);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 3, 40.0);         // 40 meter inhibition around TCs.
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 3, -500.0);          // -500 points each
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 3, cBPIFalloffNone); // Cliff falloff

   // Weight it to prefer the general starting neighborhood
   aiPlanSetVariableVector(buildPlan, cBuildPlanInfluencePosition, 0, loc);          // Position influence for landing position
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluencePositionDistance, 0, 100.0); // 100m range.
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluencePositionValue, 0, 300.0);    // 300 points max
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear); // Linear slope falloff

   aiPlanSetActive(buildPlan);
   aiPlanSetEventHandler(buildPlan, cPlanEventStateChange, "tcPlacedEventHandler");
}

//==============================================================================
/* selectTowerBuildPlanPosition
   Placement algorithm is brain-dead simple.  Check a point that is mid-edge or a
   corner of a square around the base center.  Look for a nearby tower.  If none,
   do a tight build plan.  If there is one, try again.    If no luck, try a build
   plan that just avoids other towers.
*/
//==============================================================================
void selectTowerBuildPlanPosition(int buildPlan = -1, int baseID = -1)
{
   int towerBL = kbGetBuildLimit(cMyID, gTowerUnit);
   int numAttempts = 3 * towerBL / 2;
   vector testVec = cInvalidVector;
   static vector baseVec = cInvalidVector;
   static vector startingVec = cInvalidVector;
   int numTestVecs = 5 * towerBL / 4;
   float towerAngle = (2.0 * PI) / numTestVecs;
   // Mid- and corner-spots on a square with 'radius' spacingDistance, i.e. each side is 2 * spacingDistance.
   float spacingDistance = 24 * sin((PI - towerAngle) / 2.0) / sin(towerAngle);
   float exclusionRadius = spacingDistance / 2.0;
   
   static int towerSearch = -1;
   bool success = false;
   
   if ((startingVec == cInvalidVector) || (baseVec != kbBaseGetLocation(cMyID, baseID))) // Base changed.
   {
      baseVec = kbBaseGetLocation(cMyID, baseID); // Start with base location
      startingVec = baseVec;
      startingVec = xsVectorSetX(startingVec, xsVectorGetX(startingVec) + spacingDistance);
      startingVec = rotateByReferencePoint(baseVec, startingVec - baseVec, aiRandInt(360) / (180.0 / PI));
   }

   // Chance to build next to Docks to protect them.
   if (cDifficultyCurrent >= cDifficultyModerate && aiRandInt(2) == 1)
   {
      int dockQuery = createSimpleUnitQuery(gDockUnit, cMyID, cUnitStateABQ);
      int dockNumber = kbUnitQueryExecute(dockQuery);   
      vector dockPosition = cInvalidVector;

      for (j = 0; < dockNumber)
      {
         int dockID = kbUnitQueryGetResult(dockQuery, j);
         vector dockVec = kbUnitGetPosition(dockID);
         if (getUnitCountByLocation(gTowerUnit, cPlayerRelationAlly, cUnitStateABQ, dockVec, 20.0) == 0)
         {
            debugBuildings("Found Dock " + dockID + " to build a " + kbGetProtoUnitName(gTowerUnit) + " for.");
            // Figure out a land spot next to this Dock, do this by checking positions around the Dock.
            bool foundLand = false;
            vector tempVec = dockVec;
            int areaID = kbAreaGetIDByPosition(tempVec);
            if (kbAreaIsPassableByLand(areaID) == true)
            {
               foundLand = true;
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) + 10.0, 0.0, xsVectorGetZ(dockVec) + 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) + 10.0, 0.0, xsVectorGetZ(dockVec));
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) + 10.0, 0.0, xsVectorGetZ(dockVec) - 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec), 0.0, xsVectorGetZ(dockVec) - 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) - 10.0, 0.0, xsVectorGetZ(dockVec) - 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) - 10.0, 0.0, xsVectorGetZ(dockVec));
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec) - 10.0, 0.0, xsVectorGetZ(dockVec) + 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               tempVec = xsVectorSet(xsVectorGetX(dockVec), 0.0, xsVectorGetZ(dockVec) + 10.0);
               areaID = kbAreaGetIDByPosition(tempVec);
               debugBuildings("Testing: " + tempVec + ", areaID: " + areaID + ".");
               if (kbAreaIsPassableByLand(areaID) == true)
               {
                  foundLand = true;
               }
            }
            if (foundLand == false)
            {
               debugBuildings("Found no land at all next to this Dock?");
               continue;
            }
            aiPlanSetVariableVector(buildPlan, cBuildPlanCenterPosition, 0, tempVec);
            aiPlanSetVariableFloat(buildPlan, cBuildPlanCenterPositionDistance, 0, 20.00);

            aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 0, gDockUnit);
            aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 0, 20.0);
            aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 0, 100.0);
            aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear);

            aiPlanSetVariableFloat(buildPlan, cBuildPlanBuildingBufferSpace, 0, 0.0);
            return;
         }
         else
         {
            debugBuildings("There is already a " + kbGetProtoUnitName(gTowerUnit) + " close to Dock " + dockID + ".");
         }
      }
   }
   
   // Regular logic to place Towers in base.
   for (attempt = 0; < numAttempts)
   {
      testVec = rotateByReferencePoint(baseVec, startingVec - baseVec, towerAngle * aiRandInt(numTestVecs));
      debugBuildings("Testing tower location at: " + testVec);
      if (towerSearch < 0)
      { // init
         towerSearch = kbUnitQueryCreate("Tower placement search");
         kbUnitQuerySetPlayerRelation(towerSearch, cPlayerRelationAny);
         kbUnitQuerySetUnitType(towerSearch, gTowerUnit);
         kbUnitQuerySetState(towerSearch, cUnitStateABQ);
      }
      kbUnitQuerySetPosition(towerSearch, testVec);
      kbUnitQuerySetMaximumDistance(towerSearch, exclusionRadius);
      kbUnitQueryResetResults(towerSearch);
      if (kbUnitQueryExecute(towerSearch) < 1)
      { // Site is clear, use it.
         if (kbAreaGroupGetIDByPosition(testVec) == kbAreaGroupGetIDByPosition(kbBaseGetLocation(cMyID, baseID)))
         { // Make sure it's in the same areagroup.
            success = true;
            break;
         }
      }
   }
   
   // We have found a location (success == true) or we need to just do a brute force placement around the TC.
   if (success == false)
   {
      testVec = kbBaseGetLocation(cMyID, baseID);
   }
   
   // Instead of base ID or areas, use a center position and falloff.
   aiPlanSetVariableVector(buildPlan, cBuildPlanCenterPosition, 0, testVec);
   if (success == true)
   {
      aiPlanSetVariableFloat(buildPlan, cBuildPlanCenterPositionDistance, 0, exclusionRadius);
   }
   else
   {
      aiPlanSetVariableFloat(buildPlan, cBuildPlanCenterPositionDistance, 0, 50.0);
   }
   
   // Add position influence for nearby towers, this doesn't work when the allied tower is a different PUID.
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitTypeID, 0, gTowerUnit);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitDistance, 0, spacingDistance);
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluenceUnitValue, 0, -20.0);             // -20 points per tower
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear); // Linear slope falloff

   // Weight it to stay very close to center point.
   aiPlanSetVariableVector(buildPlan, cBuildPlanInfluencePosition, 0, testVec);// Position influence for landing position
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluencePositionDistance, 0, exclusionRadius); // 100m range.
   aiPlanSetVariableFloat(buildPlan, cBuildPlanInfluencePositionValue, 0, 10.0);               // 10 points for center
   aiPlanSetVariableInt(buildPlan, cBuildPlanInfluencePositionFalloff, 0, cBPIFalloffLinear);  // Linear slope falloff

   debugBuildings("Building a Tower at location: " + testVec);
}

//==============================================================================
// selectBuildPlanPosition
//==============================================================================
bool selectBuildPlanPosition(int planID = -1, int puid = -1, int baseID = -1)
{
   bool result = true;
   
   // Position.
   switch (puid)
   {
      case cUnitTypeypShrineJapanese:
      case cUnitTypeypWJToshoguShrine2:
      case cUnitTypeypWJToshoguShrine3:
      case cUnitTypeypWJToshoguShrine4:
      case cUnitTypeypWJToshoguShrine5:
      {
         selectShrineBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeTorp:
      {
         selectTorpBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeHouseAfrican:
      case cUnitTypeHouse:
      case cUnitTypeypVillage:
      case cUnitTypeypHouseIndian:
      case cUnitTypeManor:
      case cUnitTypeHouseEast:
      case cUnitTypeHouseMed:
      case cUnitTypeLonghouse:
      case cUnitTypeHouseAztec:
      case cUnitTypedeHouseInca:
      case cUnitTypeTeepee:
      {
         selectClosestBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypeOutpost:
      case cUnitTypeWarHut:
      case cUnitTypeNoblesHut:
      case cUnitTypedeIncaStronghold:
      case cUnitTypeMuiscaCercado:
      case cUnitTypedeTower:
      case cUnitTypeBlockhouse:
      case cUnitTypeypCastle:
      case cUnitTypeYPOutpostAsian:
      {
         selectTowerBuildPlanPosition(planID, baseID);
         break;
      }
      // Put these gathering buildings next to the TC.
      case cUnitTypeypBerryBuilding:
      case cUnitTypeypGroveBuilding:
      {
         aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypeAgeUpBuilding);
         aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 100.0);
         aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, 100.0);
         aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffLinear);
         aiPlanSetBaseID(planID, baseID);
         break;
      }
      case cUnitTypeDock:
      case cUnitTypeYPDockAsian:
      case cUnitTypedePort:
      {
         vector mainBaseLocation = kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID));
         if (mainBaseLocation == cInvalidVector)
         {
            return false;
         }
         vector waterLocation = getDockWaterPosition(mainBaseLocation);
         if (waterLocation == cInvalidVector)
         {
            debugBuildings("We have no valid " + kbGetProtoUnitName(gDockUnit) + " water location, can't build.");
            return false;
         }
         aiPlanSetVariableVector(planID, cBuildPlanDockPlacementPoint, 0, mainBaseLocation);
         aiPlanSetVariableVector(planID, cBuildPlanDockPlacementPoint, 1, waterLocation);
         break;
      }
      // High HP/Cheap cost at the front, to defend with.
      case cUnitTypeMarket:
      case cUnitTypeypTradeMarketAsian:
      case cUnitTypedeSejm:
      // This one needs to shoot, a lot.
      case cUnitTypedeMalteseGun:
      {
         aiPlanSetVariableInt(planID, cBuildPlanLocationPreference, 0, cBuildingPlacementPreferenceFront);
         aiPlanSetBaseID(planID, baseID);
         break;
      }
      case cUnitTypeTownCenter:
      {
         selectTCBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeFurTrade:
      {
         result = selectTribalMarketplaceBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeField:
      {
         // Returns false when we couldn't find a granary to build nearby, destroy the plan and wait for the granary
         // to be built.
         result = selectFieldBuildPlanPosition(planID, baseID);
         break;
      }
	  case cUnitTypeZuluKraal:
      {
         // Returns false when we couldn't find a granary to build nearby, destroy the plan and wait for the granary
         // to be built.
         result = selectBoostableFarmBuildPlanPosition(planID, baseID);
         break;
      }
	  case cUnitTypeZuluHerbalistMarket:
      {
         // Returns false when we couldn't find a granary to build nearby, destroy the plan and wait for the granary
         // to be built.
         result = selectBoostableFarmBuildPlanPosition(planID, baseID);
         break;
      }
	  case cUnitTypeRapaNuyVegetablePatch:
      {
         selectBoostableFarmBuildPlanPosition(planID, baseID);
         break;
      }
	  case cUnitTypeMoroccanMarket:
      {
         selectBoostableFarmBuildPlanPosition(planID, baseID);
         break;
      }
	  case cUnitTypeInuitIceFishingHole:
      {
         selectBoostableFarmBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeMountainMonastery:
      case cUnitTypedeAthosMonastery:
      {
         selectMountainMonasteryBuildPlanPosition(planID, baseID);
         break;
      }
      case cUnitTypedeGranary:
      {
         // In the base, and high buffer space because the Fields need to go behind it.
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
	  case cUnitTypeYorubaPlaza:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
      case cUnitTypeEgyptianTemple:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
	  case cUnitTypeZuluGranaryKraal:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
	  case cUnitTypeInspiringMoai:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
	  case cUnitTypeInuitFarm:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
	  case cUnitTypeCherokeeCampfire:
      {
         aiPlanSetBaseID(planID, baseID);
         aiPlanSetVariableFloat(planID, cBuildPlanBuildingBufferSpace, 0, 15.0);
         break;
      }
      // High value buildings / stuff we don't want to rebuild at the back.
      case cUnitTypeBank:
      case cUnitTypeFactory:
      case cUnitTypeypDojo:
      case cUnitTypedeCustomsHouse:
      case cUnitTypeCapitol:
      // Don't expose our herdables.
      case cUnitTypedeLivestockMarket:
      case cUnitTypeypSacredField:
      // Don't expose our villagers.
      case cUnitTypeCommunityPlaza:
      // Place our farming to the back.
      case cUnitTypeMill:
      case cUnitTypePlantation:
      case cUnitTypedeFolwark:
      case cUnitTypeypRicePaddy:
      case cUnitTypedeHacienda:
      case cUnitTypeFarm:
      // Useful Wonders to the back too.
      case cUnitTypeypWCConfucianAcademy2:
      case cUnitTypeypWCConfucianAcademy3:
      case cUnitTypeypWCConfucianAcademy4:
      case cUnitTypeypWCConfucianAcademy5:
      case cUnitTypeypWCPorcelainTower2:
      case cUnitTypeypWCPorcelainTower3:
      case cUnitTypeypWCPorcelainTower4:
      case cUnitTypeypWCPorcelainTower5:
      case cUnitTypeypWJGoldenPavillion2:
      case cUnitTypeypWJGoldenPavillion3:
      case cUnitTypeypWJGoldenPavillion4:
      case cUnitTypeypWJGoldenPavillion5:
      case cUnitTypeypWJShogunate2:
      case cUnitTypeypWJShogunate3:
      case cUnitTypeypWJShogunate4:
      case cUnitTypeypWJShogunate5:
      {
         aiPlanSetVariableInt(planID, cBuildPlanLocationPreference, 0, cBuildingPlacementPreferenceBack);
         // Base ID.
         aiPlanSetBaseID(planID, baseID);
         break;
      }
      case cUnitTypedePalace:
      {
         // Need these spaced a bit so we can put Universities close easier.
         if (cMyCiv == cCivDEHausa)
         {
            aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitTypeID, 0, cUnitTypedePalace);
            aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitDistance, 0, 30.0);
            aiPlanSetVariableFloat(planID, cBuildPlanInfluenceUnitValue, 0, -100.0);
            aiPlanSetVariableInt(planID, cBuildPlanInfluenceUnitFalloff, 0, cBPIFalloffNone);
         }
         else
         {
            aiPlanSetVariableInt(planID, cBuildPlanLocationPreference, 0, aiRandInt(4));
         }
         aiPlanSetBaseID(planID, baseID);
         break;
      }
      case cUnitTypedeUniversity:
      {
         // If we can't find a Palace to orient ourselves around we just go inside the base.
         if (selectUniversityBuildPlanPosition(planID, baseID) == false)
         {
            debugBuildings("Found no valid Palace to orient our University around, just place it inside the base.");
            aiPlanSetBaseID(planID, baseID);
         }
         break;
      }
      default:
      {
         int numMilitaryBuildings = xsArrayGetSize(gMilitaryBuildings);
         for (i = 0; < numMilitaryBuildings)
         {
            if (puid != xsArrayGetInt(gMilitaryBuildings, i))
            {
               continue;
            }
            // This is a military building, randomize placement.
            aiPlanSetVariableInt(planID, cBuildPlanLocationPreference, 0, aiRandInt(4));
            break;
         }
         aiPlanSetBaseID(planID, baseID);
         break;
      }
   }
   
   return result;
}

//==============================================================================
// findWagonToBuild
//==============================================================================
int findWagonToBuild(int puid = -1)
{
   debugBuildings("Looking for a Wagon to build: " + kbGetProtoUnitName(puid));
   
   // Safeguard against assigning Wagons to build plans for buildings in the next age because that will glitch out.
   if (kbProtoUnitAvailable(puid) == false)
   {
      debugBuildings(kbGetProtoUnitName(puid) + " isn't available in our age yet, don't assign a Wagon to it or it will bug out");
      return -1;
   }
   
   static int wagonQueryID = -1;
   int numberFound = 0;
   
   if (wagonQueryID < 0) // First run.
   {
      wagonQueryID = kbUnitQueryCreate("findWagonToBuild Unit Query");
   }
   
   // Define a query to get all matching units.
   if (wagonQueryID != -1)
   {
      kbUnitQueryResetResults(wagonQueryID);
      kbUnitQuerySetPlayerID(wagonQueryID, cMyID);
      kbUnitQuerySetUnitType(wagonQueryID, cUnitTypeAbstractWagon);
      kbUnitQuerySetState(wagonQueryID, cUnitStateAlive);
   }
   else
   {
      return -1;
   }
   
   numberFound = kbUnitQueryExecute(wagonQueryID);
   debugBuildings("We've found " + numberFound + " Wagons alive");
   
   for (i = 0; < numberFound)
   {
      int wagonID = kbUnitQueryGetResult(wagonQueryID, i);
      if (kbUnitGetPlanID(wagonID) >= 0)
      {
         continue; // Wagon already has a plan so don't mess with it.
      }
      int wagonUnitType = kbUnitGetProtoUnitID(wagonID);
      if ((wagonUnitType == cUnitTypedeHomesteadWagon) && (puid == gHouseUnit))
      {
         continue; // We don't want this wagon to be wasted on houses.
      }
      if (kbProtoUnitCanTrain(wagonUnitType, puid) == true)
      {
         debugBuildings("findWagonToBuild has found " + kbGetProtoUnitName(wagonUnitType) +
            " with ID: " + wagonID + " to build: " + kbGetProtoUnitName(puid));
         return wagonUnitType;
      }
   }
   
   debugBuildings("We couldn't find a Wagon to build: " + kbGetProtoUnitName(puid));
   return -1;
}

//==============================================================================
// addBuilderToPlan
//==============================================================================
bool addBuilderToPlan(int planID = -1, int puid = -1, int numberBuilders = 1)
{
   int numberFound = -1;
   int builderType = findWagonToBuild(puid);
   if (builderType >= 0)
   {
      aiPlanAddUnitType(planID, builderType, 1, 1, 1);
      return true;
   }
   
   if (puid == cUnitTypedeIncaStronghold)
   {
      int warChiefQueryID = createSimpleUnitQuery(cUnitTypedeIncaWarChief, cMyID, cUnitStateAlive);
      numberFound = kbUnitQueryExecute(warChiefQueryID);
      if (numberFound > 0)
      {
         aiPlanAddUnitType(planID, cUnitTypedeIncaWarChief, 1, 1, 1);
         aiPlanAddUnit(planID, kbUnitQueryGetResult(warChiefQueryID, 0));
         return true;
      }
      return false;
   }
   
   if (puid == cUnitTypeMuiscaCercado)
   {
      int mwarChiefQueryID = createSimpleUnitQuery(cUnitTypeMuiscaWarChief, cMyID, cUnitStateAlive);
      numberFound = kbUnitQueryExecute(mwarChiefQueryID);
      if (numberFound > 0)
      {
         aiPlanAddUnitType(planID, cUnitTypeMuiscaWarChief, 1, 1, 1);
         aiPlanAddUnit(planID, kbUnitQueryGetResult(mwarChiefQueryID, 0));
         return (true);
      }
      return (false);
   }
   
	if (puid == cUnitTypeMoroccanSaltMine)
    {
        aiPlanAddUnitType(planID, cUnitTypeMoroccanSaltCamel, 1, 1, 1);
        return(true); // Everything below this will be ignored
    }
	
	if (cMyCiv == cCivFinnish)
    {
	   if (puid == cUnitTypeSamiReindeerFarm)
		{
			aiPlanAddUnitType(planID, cUnitTypeSamiVillager, 1, 1, 1);
			return(true); // Everything below this will be ignored
		}
		
		if (puid == cUnitTypeCommunityPlaza)
		{
			aiPlanAddUnitType(planID, cUnitTypeSamiVillager, 1, 1, 1);
			return(true); // Everything below this will be ignored
		}
    }

   if (puid == cUnitTypedeCustomsHouse)
   {
      int explorerQueryID = createSimpleUnitQuery(cUnitTypeExplorer, cMyID, cUnitStateAlive);
      numberFound = kbUnitQueryExecute(explorerQueryID);
      if (numberFound > 0)
      {
         aiPlanAddUnitType(planID, cUnitTypeExplorer, 1, 1, 1);
         aiPlanAddUnit(planID, kbUnitQueryGetResult(explorerQueryID, 0));
         return true;
      }
      return false;
   }

   if (puid == cUnitTypedeMalteseGun)
   {
      int grandMasterQueryID = createSimpleUnitQuery(cUnitTypedeGrandMaster, cMyID, cUnitStateAlive);
      numberFound = kbUnitQueryExecute(grandMasterQueryID);
      if (numberFound > 0)
      {
         aiPlanAddUnitType(planID, cUnitTypedeGrandMaster, 1, 1, 1);
         aiPlanAddUnit(planID, kbUnitQueryGetResult(grandMasterQueryID, 0));
         return true;
      }
      return false;
   }

   bool foundBuilder = false;
   if (puid == cUnitTypeTownCenter || puid == cUnitTypedeSejm || puid == cUnitTypedePalace || puid == cUnitTypedeCommandery ||
       puid == cUnitTypedeCathedral)
   {
      
      // Not all heroes can construct Factories, find an alive one that can.
      int heroQueryID = createSimpleUnitQuery(cUnitTypeHero, cMyID, cUnitStateAlive);
      int numHeroes = kbUnitQueryExecute(heroQueryID);
      int validPUID = -1;
      for (int i = 0; i < numHeroes; i++)
      {
         int heroID = kbUnitQueryGetResult(heroQueryID, i);
         int heroPUID = kbUnitGetProtoUnitID(heroID);
         if (kbProtoUnitCanTrain(heroPUID, puid) == true)
         {
            validPUID = heroPUID;
            break;
         }
      }

      if (numberBuilders > 1)
      {
         if (validPUID != -1)
         {
            aiPlanAddUnitType(planID, validPUID, 1, 1, 1);
            numberBuilders -= 1;
            foundBuilder = true;
         }
         
         if (numberBuilders > 0 && gRevoltedAndCantBuild == false && puid != cUnitTypedeSejm)
         {
            aiPlanAddUnitType(planID, gEconUnit, numberBuilders, numberBuilders, numberBuilders);
            foundBuilder = true;
         }
      }
      else
      {
         numberBuilders = round(kbProtoUnitGetBuildPoints(puid) / 30.0);
         
         if (validPUID != -1)
         {
            aiPlanAddUnitType(planID, validPUID, 1, 1, 1);
            numberBuilders -= 1;
            foundBuilder = true;
         }
         
         if (numberBuilders > 0 && gRevoltedAndCantBuild == false && puid != cUnitTypedeSejm)
         {
            aiPlanAddUnitType(planID, gEconUnit, 1, numberBuilders, numberBuilders);
            foundBuilder = true;
         }
      }
   }
   else
   {
      int architectID = -1;
      
      if ((cMyCiv == cCivGermans) && (kbUnitCount(cMyID, cUnitTypeSettlerWagon, cUnitStateAlive) > 0))
      {
         builderType = cUnitTypeSettlerWagon;
         numberBuilders = (numberBuilders + 1) / 2;
      }
      // Use architects to build expensive stuffs which we don't usually need straight away.
      // Or for a Market in Exploration.
      else if (cMyCiv == cCivDEItalians)
      {
         if (puid == cUnitTypedeBasilica ||
            (kbUnitCostPerResource(puid, cResourceWood) + kbUnitCostPerResource(puid, cResourceGold) >= 400.0) ||
            (puid == gMarketUnit && kbGetAge() == cAge1))
         {
            int architectQuery = createSimpleUnitQuery(cUnitTypedeArchitect, cMyID, cUnitStateAlive);
            int numArchitects = kbUnitQueryExecute(architectQuery);
            for (i = 0; i < numArchitects; i++)
            {
               architectID = kbUnitQueryGetResult(architectQuery, i);
               if (kbUnitGetPlanID(architectID) >= 0 && aiPlanGetType(kbUnitGetPlanID(architectID)) != cPlanGather)
               {
                  architectID = -1;
                  continue;
               }
               break;
            }
         }
         if (architectID == -1)
         {
            // If we have no architects, fallback to villagers.
            builderType = gEconUnit;
         }
      }
      else
      {
         builderType = gEconUnit;
      }
      
      if (gRevoltedAndCantBuild == true && architectID == -1)
      {
         return false;
      }

      // When we are building a farm with villagers, build when gather plans start working on it.
      // AssertiveWall: Some civs like cowboys have combo buildings that still need to build
      if (puid != gHouseUnit && puid != gMarketUnit)
      {
         if ((puid == gFarmUnit || puid == gPlantationUnit || puid == cUnitTypedeFurTrade) && (architectID < 0))
         {
            if (puid != cUnitTypeFinnishRanch)
            {
               aiPlanSetVariableBool(planID, cBuildPlanDoneWhenFoundationPlaced, 0, true);
            }
         }
      }
      
      foundBuilder = true;
      if (architectID >= 0)
      {
         aiPlanAddUnitType(planID, cUnitTypedeArchitect, 1, 1, 1);
         aiPlanAddUnit(planID, architectID);
      }
      else if (numberBuilders > 1)
      {
         aiPlanAddUnitType(planID, builderType, numberBuilders, numberBuilders, numberBuilders);
      }
      else
      {
         numberBuilders = round(kbProtoUnitGetBuildPoints(puid) / 30.0);
         aiPlanAddUnitType(planID, builderType, 1, numberBuilders, numberBuilders);
      }
   }
   
   return foundBuilder;
}

//==============================================================================
// selectForwardBaseLocation
//==============================================================================
vector selectForwardBaseLocation()
{
   vector retVal = cInvalidVector;
   vector mainBaseVec = kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID));
   vector v = cInvalidVector; // Scratch variable for intermediate calcs.
   
   debugBuildings("Selecting forward base location");
   // Will be used to determine how far out we should put the fort on the line from our base to enemy TC.
   float distanceMultiplier = 0.5;
   float dist = 0.0;
   int enemyPlayer = aiGetMostHatedPlayerID();
   
   int enemyTC = getUnitByLocation(cUnitTypeAgeUpBuilding, enemyPlayer, cUnitStateABQ, mainBaseVec, 500.0);
   float radius = 0.0;
   vector vec = cInvalidVector;
   vector bestLoc = cInvalidVector;
   float bestDist = 0.0;
   int enemyBuildingQuery = createSimpleUnitQuery(cUnitTypeBuilding, cPlayerRelationEnemyNotGaia, cUnitStateABQ);
   int numberFound = kbUnitQueryExecute(enemyBuildingQuery);
   
   if (enemyTC < 0)
   {
      v = guessEnemyLocation(enemyPlayer);
      radius = 100.0;
      if (getUnitCountByLocation(cUnitTypeLogicalTypeBuildingsNotWalls, enemyPlayer, cUnitStateAlive, v, radius) == 0)
      {
         return cInvalidVector;
      }
   }
   else // Enemy TC found.
   {
      v = kbUnitGetPosition(enemyTC); // Vector from main base to enemy TC.
      radius = 50.0 + kbBaseGetDistance(enemyPlayer, kbUnitGetBaseID(enemyTC));
   }
   
   // Find the best location within 90 degrees.
   vec = xsVectorNormalize(mainBaseVec - v) * radius;
   for (i = 0; < 4)
   {
      vector tempLoc = rotateByReferencePoint(v, vec, aiRandFloat(0.0 - PI * 0.25, PI * 0.25));
      float maxDist = 1000.0;
      int areaID = kbAreaGetIDByPosition(tempLoc);
      // Ensure we are inside the map.
      if (areaID < 0)
      {
         continue;
      }
      if (kbAreaGetNumberTiles(areaID) == kbAreaGetNumberBlackTiles(areaID))
      {
         continue;
      }
      for (j = 0; < numberFound)
      {
         int buildingID = kbUnitQueryGetResult(enemyBuildingQuery, j);
         dist = distance(kbUnitGetPosition(buildingID), tempLoc);
         if (maxDist > dist)
         {
            maxDist = dist;
         }
      }
      if (bestDist < maxDist)
      {
         bestLoc = tempLoc;
         bestDist = maxDist;
      }
   }
   
   if (bestLoc != cInvalidVector)
   {
      retVal = bestLoc;
      // Now, make sure it's on the same areagroup, back up if it isn't.
      dist = distance(mainBaseVec, retVal);
      int mainAreaGroup = kbAreaGroupGetIDByPosition(mainBaseVec);
      vector delta = mainBaseVec - retVal;
      int step = 0;
      bool siteFound = false;
      
      delta *= 30.0 / xsVectorLength(delta);
      
      if (dist > 0.0)
      {
         for (step = 0; < 9)
         {
            debugBuildings("    " + retVal + " is in area group " + kbAreaGroupGetIDByPosition(retVal));
            siteFound = true;
            // Don't build too close to any enemy building.
            if (getUnitByLocation(cUnitTypeBuilding, cPlayerRelationEnemyNotGaia, cUnitStateABQ, retVal, 60.0) >= 0)
            {
               siteFound = false;
            }
            else if (mainAreaGroup != kbAreaGroupGetIDByPosition(retVal))
            {
               siteFound = false;
            }
            else
            { // DONE!
               debugBuildings("Good location found");
               break;
            }
            retVal = retVal + delta; // Move 1/10 of way back to main base, try again.
         }
      }
   }
   
   if (siteFound == false)
   {
      retVal = cInvalidVector;
   }
   debugBuildings("    New forward base location will be " + retVal);
   return retVal;
}