//==============================================================================
/* aiEconomy.xs

   This file is intended for economy related stuffs, such as gatherer
   management and resource building construction.

*/
//==============================================================================

//==============================================================================
// romanianBearGatherMonitor
// Keeps Romanian trained bears assigned to Romanian Circuses.
//==============================================================================
rule romanianBearGatherMonitor
inactive
minInterval 5
{
   static int bearGatherPlanID = -1;

   if (cMyCiv != cCivRomanians)
      return;

   if (kbBaseGetMainID(cMyID) < 0)
      return;

   int numberBears = kbUnitCount(cMyID, cUnitTypeRomaTrainedBear, cUnitStateAlive);
   int numberCircuses = kbUnitCount(cMyID, cUnitTypeRomanianCircus, cUnitStateAlive);

   if (numberBears <= 0 || numberCircuses <= 0)
      return;

   if (bearGatherPlanID < 0)
   {
      bearGatherPlanID = aiPlanCreate(
         "Romanian Bear Circus Gather",
         cPlanGather);

      aiPlanSetBaseID(
         bearGatherPlanID,
         kbBaseGetMainID(cMyID));

      // The Circus is a farm/plantation-style gathering site,
      // but the resource produced is XP.
      aiPlanSetVariableInt(
         bearGatherPlanID,
         cGatherPlanResourceUnitTypeFilter,
         0,
         cUnitTypeRomanianCircus);

      aiPlanSetVariableInt(
         bearGatherPlanID,
         cGatherPlanResourceType,
         0,
         cResourceXP);

      aiPlanSetVariableInt(
         bearGatherPlanID,
         cGatherPlanResourceSubType,
         0,
         cAIResourceSubTypeFarm);

      // Only trained bears can use this plan.
      aiPlanAddUnitType(
         bearGatherPlanID,
         cUnitTypeRomaTrainedBear,
         numberBears,
         numberBears,
         numberBears);

      aiPlanSetDesiredPriority(
         bearGatherPlanID,
         100);

      aiPlanSetActive(bearGatherPlanID);
   }
   else
   {
      aiPlanAddUnitType(
         bearGatherPlanID,
         cUnitTypeRomaTrainedBear,
         numberBears,
         numberBears,
         numberBears);
   }

   if (aiPlanGetState(bearGatherPlanID) == -1)
   {
      aiPlanDestroy(bearGatherPlanID);
      bearGatherPlanID = -1;
   }
}

//==============================================================================
// romanianPeasantMonitor
// Continuously trains Roma Peasants until their current build limit is reached.
//==============================================================================
rule romanianPeasantMonitor
inactive
minInterval 5
{
   if ((cMyCiv == cCivRomanians) == true)
   {
      int peasantBuildLimit = kbGetBuildLimit(cMyID, cUnitTypeRomaPeasant);

      int planID = aiPlanGetIDByTypeAndVariableType(
         cPlanBuild,
         cBuildPlanBuildingTypeID,
         cUnitTypeRomaPeasant);

      if ((planID < 0) &&
          (kbUnitCount(cMyID, cUnitTypeRomaPeasant, cUnitStateAlive) < peasantBuildLimit))
      {
         // Start a new Peasant.
         planID = createSimpleBuildPlan(
            cUnitTypeRomaPeasant,
            1,
            100,
            true,
            cEconomyEscrowID,
            kbBaseGetMainID(cMyID),
            1);

         aiPlanSetDesiredResourcePriority(planID, 100);
      }
   }
}

//==============================================================================
// BUILDING BOOSTER SYSTEM
//
// Each qualifying building gets one booster.
//
// Armenian:
//    cUnitTypeArmenianGrainCart
//
// Romanian:
//    cUnitTypeRomanianVardo
//
// Each building has:
//    Building ID
//    Booster ID
//    Build Plan ID
//    Moved flag
//
// A booster is moved ONCE to its assigned building.
//
//==============================================================================


//==============================================================================
// CONFIGURATION
//==============================================================================

int gBoosterBuildingTypes = -1;

int gBoosterBuildingTypeCount = 0;

int gBoosterMaxBuildingSlots = 64;

int gBoosterBuildPriority = 70;


//==============================================================================
// GET BOOSTER TYPE FOR CURRENT CIV
//==============================================================================

int getBuildingBoosterUnitType()
{
   int boosterType = -1;


   if (cMyCiv == cCivArmenians)
   {
      boosterType = cUnitTypeArmenianGrainCart;
   }
   else if (cMyCiv == cCivRomanians)
   {
      boosterType = cUnitTypeRomanianVardo;
   }


   return(boosterType);
}


//==============================================================================
// INITIALIZE BUILDING LIST
//
// EDIT THIS LIST.
//
//==============================================================================

void initializeBuildingBoosterTypes()
{
   if (gBoosterBuildingTypes >= 0)
      return;


   gBoosterBuildingTypes = xsArrayCreateInt(
      16,
      -1,
      "Booster Building Types");


   //===========================================================================
   // BUILDINGS TO BE OCCUPIED
   //===========================================================================

   xsArraySetInt(
      gBoosterBuildingTypes,
      0,
      cUnitTypeMill);

   xsArraySetInt(
      gBoosterBuildingTypes,
      1,
      cUnitTypePlantation);
	  
   xsArraySetInt(
      gBoosterBuildingTypes,
      2,
      cUnitTypeForestPlanter);


   //===========================================================================
   // NUMBER OF BUILDING TYPES ABOVE
   //===========================================================================

   gBoosterBuildingTypeCount = 3;
}


//==============================================================================
// BUILDING BOOSTER MONITOR
//==============================================================================

rule buildingBoosterMonitor
inactive
minInterval 2
{
   //===========================================================================
   // VARIABLES
   //===========================================================================

   int boosterType = -1;

   int buildingQuery = -1;
   int boosterQuery = -1;

   int buildingType = -1;
   int buildingTypeIndex = 0;
   int buildingIndex = 0;

   int buildingCount = 0;
   int boosterCount = 0;

   int buildingID = -1;
   int boosterID = -1;

   int slotIndex = 0;
   int searchIndex = 0;

   int freeSlot = -1;

   int planID = -1;
   int planState = -1;

   bool foundBuilding = false;
   bool foundBooster = false;
   bool buildingStored = false;
   bool boosterStored = false;


   //===========================================================================
   // DETERMINE BOOSTER TYPE
   //===========================================================================

   boosterType = getBuildingBoosterUnitType();


   if (boosterType < 0)
      return;


   //===========================================================================
   // INITIALIZE BUILDING LIST
   //===========================================================================

   initializeBuildingBoosterTypes();


   if (gBoosterBuildingTypeCount <= 0)
      return;


   //===========================================================================
   // PERSISTENT ARRAYS
   //===========================================================================

   static int storedBuildingIDs = -1;
   static int storedBoosterIDs = -1;
   static int storedPlanIDs = -1;
   static int storedMovedFlags = -1;


   if (storedBuildingIDs < 0)
   {
      storedBuildingIDs = xsArrayCreateInt(
         gBoosterMaxBuildingSlots,
         -1,
         "Booster Buildings");


      storedBoosterIDs = xsArrayCreateInt(
         gBoosterMaxBuildingSlots,
         -1,
         "Booster Units");


      storedPlanIDs = xsArrayCreateInt(
         gBoosterMaxBuildingSlots,
         -1,
         "Booster Plans");


      storedMovedFlags = xsArrayCreateInt(
         gBoosterMaxBuildingSlots,
         0,
         "Booster Moved Flags");
   }


   //===========================================================================
   // CREATE BOOSTER QUERY
   //===========================================================================

   boosterQuery = kbUnitQueryCreate(
      "Booster Unit Query");

   kbUnitQuerySetPlayerID(
      boosterQuery,
      cMyID);

   kbUnitQuerySetUnitType(
      boosterQuery,
      boosterType);

   kbUnitQuerySetState(
      boosterQuery,
      cUnitStateAlive);


   //===========================================================================
   // REGISTER EVERY QUALIFYING BUILDING
   //===========================================================================

   for (buildingTypeIndex = 0;
        < gBoosterBuildingTypeCount)
   {
      buildingType = xsArrayGetInt(
         gBoosterBuildingTypes,
         buildingTypeIndex);


      if (buildingType < 0)
         continue;


      buildingQuery = kbUnitQueryCreate(
         "Booster Building Query");


      kbUnitQuerySetPlayerID(
         buildingQuery,
         cMyID);


      kbUnitQuerySetUnitType(
         buildingQuery,
         buildingType);


      kbUnitQuerySetState(
         buildingQuery,
         cUnitStateAlive);


      kbUnitQueryResetResults(
         buildingQuery);


      buildingCount = kbUnitQueryExecute(
         buildingQuery);


      for (buildingIndex = 0;
           < buildingCount)
      {
         buildingID = kbUnitQueryGetResult(
            buildingQuery,
            buildingIndex);


         if (buildingID < 0)
            continue;


         //====================================================================
         // SEE IF BUILDING IS ALREADY REGISTERED
         //====================================================================

         buildingStored = false;


         for (searchIndex = 0;
              < gBoosterMaxBuildingSlots)
         {
            if (xsArrayGetInt(
               storedBuildingIDs,
               searchIndex) == buildingID)
            {
               buildingStored = true;
               break;
            }
         }


         if (buildingStored == true)
            continue;


         //====================================================================
         // FIND EMPTY SLOT
         //====================================================================

         freeSlot = -1;


         for (searchIndex = 0;
              < gBoosterMaxBuildingSlots)
         {
            if (xsArrayGetInt(
               storedBuildingIDs,
               searchIndex) < 0)
            {
               freeSlot = searchIndex;
               break;
            }
         }


         if (freeSlot < 0)
            continue;


         //====================================================================
         // REGISTER BUILDING
         //====================================================================

         xsArraySetInt(
            storedBuildingIDs,
            freeSlot,
            buildingID);


         xsArraySetInt(
            storedBoosterIDs,
            freeSlot,
            -1);


         xsArraySetInt(
            storedPlanIDs,
            freeSlot,
            -1);


         xsArraySetInt(
            storedMovedFlags,
            freeSlot,
            0);
      }
   }


   //===========================================================================
   // REMOVE BUILDINGS THAT NO LONGER EXIST
   //===========================================================================

   for (slotIndex = 0;
        < gBoosterMaxBuildingSlots)
   {
      buildingID = xsArrayGetInt(
         storedBuildingIDs,
         slotIndex);


      if (buildingID < 0)
         continue;


      foundBuilding = false;


      //=======================================================================
      // CHECK EVERY CONFIGURED BUILDING TYPE
      //=======================================================================

      for (buildingTypeIndex = 0;
           < gBoosterBuildingTypeCount)
      {
         buildingType = xsArrayGetInt(
            gBoosterBuildingTypes,
            buildingTypeIndex);


         if (buildingType < 0)
            continue;


         buildingQuery = kbUnitQueryCreate(
            "Booster Building Check Query");


         kbUnitQuerySetPlayerID(
            buildingQuery,
            cMyID);


         kbUnitQuerySetUnitType(
            buildingQuery,
            buildingType);


         kbUnitQuerySetState(
            buildingQuery,
            cUnitStateAlive);


         kbUnitQueryResetResults(
            buildingQuery);


         buildingCount = kbUnitQueryExecute(
            buildingQuery);


         for (buildingIndex = 0;
              < buildingCount)
         {
            if (kbUnitQueryGetResult(
               buildingQuery,
               buildingIndex) == buildingID)
            {
               foundBuilding = true;
               break;
            }
         }


         if (foundBuilding == true)
            break;
      }


      //=======================================================================
      // BUILDING IS GONE
      //=======================================================================

      if (foundBuilding == false)
      {
         xsArraySetInt(
            storedBuildingIDs,
            slotIndex,
            -1);


         xsArraySetInt(
            storedBoosterIDs,
            slotIndex,
            -1);


         xsArraySetInt(
            storedPlanIDs,
            slotIndex,
            -1);


         xsArraySetInt(
            storedMovedFlags,
            slotIndex,
            0);
      }
   }


   //===========================================================================
   // GET ALL CURRENT BOOSTERS
   //===========================================================================

   kbUnitQueryResetResults(
      boosterQuery);

   boosterCount = kbUnitQueryExecute(
      boosterQuery);


   //===========================================================================
   // VALIDATE EXISTING BOOSTER ASSIGNMENTS
   //===========================================================================

   for (slotIndex = 0;
        < gBoosterMaxBuildingSlots)
   {
      boosterID = xsArrayGetInt(
         storedBoosterIDs,
         slotIndex);


      if (boosterID < 0)
         continue;


      foundBooster = false;


      for (searchIndex = 0;
           < boosterCount)
      {
         if (kbUnitQueryGetResult(
            boosterQuery,
            searchIndex) == boosterID)
         {
            foundBooster = true;
            break;
         }
      }


      //=======================================================================
      // BOOSTER DIED
      //=======================================================================

      if (foundBooster == false)
      {
         xsArraySetInt(
            storedBoosterIDs,
            slotIndex,
            -1);


         xsArraySetInt(
            storedMovedFlags,
            slotIndex,
            0);
      }
   }


   //===========================================================================
   // CREATE ONE BUILD PLAN FOR EVERY EMPTY BUILDING SLOT
   //===========================================================================

   for (slotIndex = 0;
        < gBoosterMaxBuildingSlots)
   {
      buildingID = xsArrayGetInt(
         storedBuildingIDs,
         slotIndex);


      if (buildingID < 0)
         continue;


      // Building already has a booster.
      if (xsArrayGetInt(
         storedBoosterIDs,
         slotIndex) >= 0)
      {
         continue;
      }


      //=======================================================================
      // CHECK EXISTING PLAN
      //=======================================================================

      planID = xsArrayGetInt(
         storedPlanIDs,
         slotIndex);


      if (planID >= 0)
      {
         planState = aiPlanGetState(
            planID);


         // Still producing.
         if (planState != cPlanStateDone &&
             planState != cPlanStateFailed)
         {
            continue;
         }


         // Done or failed -- clear plan reference.
         xsArraySetInt(
            storedPlanIDs,
            slotIndex,
            -1);
      }


      //=======================================================================
      // CREATE ONE BOOSTER
      //=======================================================================

      planID = createSimpleBuildPlan(
         boosterType,
         1,
         gBoosterBuildPriority,
         true,
         cEconomyEscrowID,
         kbBaseGetMainID(cMyID),
         1);


      if (planID >= 0)
      {
         aiPlanSetDesiredResourcePriority(
            planID,
            gBoosterBuildPriority);


         xsArraySetInt(
            storedPlanIDs,
            slotIndex,
            planID);
      }
   }


   //===========================================================================
   // RE-QUERY BOOSTERS
   //===========================================================================

   kbUnitQueryResetResults(
      boosterQuery);

   boosterCount = kbUnitQueryExecute(
      boosterQuery);


   //===========================================================================
   // ASSIGN UNASSIGNED BOOSTERS
   //===========================================================================

   for (searchIndex = 0;
        < boosterCount)
   {
      boosterID = kbUnitQueryGetResult(
         boosterQuery,
         searchIndex);


      if (boosterID < 0)
         continue;


      //=======================================================================
      // IS THIS BOOSTER ALREADY ASSIGNED?
      //=======================================================================

      boosterStored = false;


      for (slotIndex = 0;
           < gBoosterMaxBuildingSlots)
      {
         if (xsArrayGetInt(
            storedBoosterIDs,
            slotIndex) == boosterID)
         {
            boosterStored = true;
            break;
         }
      }


      if (boosterStored == true)
         continue;


      //=======================================================================
      // FIND FIRST BUILDING WITHOUT A BOOSTER
      //=======================================================================

      freeSlot = -1;


      for (slotIndex = 0;
           < gBoosterMaxBuildingSlots)
      {
         if (xsArrayGetInt(
            storedBuildingIDs,
            slotIndex) >= 0 &&
            xsArrayGetInt(
               storedBoosterIDs,
               slotIndex) < 0)
         {
            freeSlot = slotIndex;
            break;
         }
      }


      if (freeSlot < 0)
         continue;


      //=======================================================================
      // ASSIGN BOOSTER TO BUILDING
      //=======================================================================

      xsArraySetInt(
         storedBoosterIDs,
         freeSlot,
         boosterID);


      xsArraySetInt(
         storedMovedFlags,
         freeSlot,
         0);
   }


   //===========================================================================
   // MOVE NEWLY ASSIGNED BOOSTERS
   //
   // THIS IS THE IMPORTANT PART.
   //
   // We use exactly the same movement mechanism that we already proved works
   // with multiple Grain Carts.
   //
   // Each slot can execute this ONCE.
   //===========================================================================

   for (slotIndex = 0;
        < gBoosterMaxBuildingSlots)
   {
      buildingID = xsArrayGetInt(
         storedBuildingIDs,
         slotIndex);


      boosterID = xsArrayGetInt(
         storedBoosterIDs,
         slotIndex);


      if (buildingID < 0)
         continue;


      if (boosterID < 0)
         continue;


      //=======================================================================
      // ALREADY MOVED
      //=======================================================================

      if (xsArrayGetInt(
         storedMovedFlags,
         slotIndex) == 1)
      {
         continue;
      }


      //=======================================================================
      // MOVE BOOSTER
      //
      // IMPORTANT:
      //
      // For this test we use the building position directly. AoE3 pathfinding
      // should prevent the unit from actually occupying the building's
      // collision footprint.
      //
      // Once this movement is confirmed working, we can add a precise offset
      // around the building.
      //=======================================================================

		vector buildingPosition = kbUnitGetPosition(
		   buildingID);

		vector boosterDestination = xsVectorSet(
		   xsVectorGetX(buildingPosition) + 3.5,
		   xsVectorGetY(buildingPosition),
		   xsVectorGetZ(buildingPosition) + 3.5);

		aiTaskUnitMove(
		   boosterID,
		   boosterDestination);


      //=======================================================================
      // NEVER MOVE THIS BOOSTER AGAIN
      //=======================================================================

      xsArraySetInt(
         storedMovedFlags,
         slotIndex,
         1);
   }
}

//==============================================================================
// getNumberPlanGatherers
//==============================================================================
int getNumberPlanGatherers(int resource = cResourceGold, int subType = cAIResourceSubTypeEasy)
{
   int numPlans = aiPlanGetActiveCount();
   int count = 0;
   
   for (i = 0; < numPlans)
   {
      int planID = aiPlanGetIDByActiveIndex(i);
      if (aiPlanGetType(planID) != cPlanGather)
      {
         continue;
      }
      if ((aiPlanGetVariableInt(planID, cGatherPlanResourceType, 0) != resource) ||
         (aiPlanGetVariableInt(planID, cGatherPlanResourceSubType, 0) != subType))
      {
         continue;
      }
      count  += aiPlanGetNumberWantedUnits(planID);
   }
   
   return count;
}

//==============================================================================
// crateMonitor
//==============================================================================
rule crateMonitor
inactive
group tcComplete
minInterval 5
{
   if (cvOkToGatherCrates == false)
   {
      return;
   }
   static int cratePlanID = -1;
   int totalNumCrates = -1;
   int closeNumCrates = -1;
   int gatherersWanted = -1;
   int planPriority = 89;
   vector mainBaseVec = cInvalidVector;
   
   // If we have a main base, count the number of crates in it.
   if (kbBaseGetMainID(cMyID) < 0)
   {
      return;
   }
   
   // Count available crates.
   totalNumCrates = kbUnitCount(cMyID, cUnitTypeAbstractResourceCrate, cUnitStateAlive) +
      kbUnitCount(0, cUnitTypeAbstractResourceCrate, cUnitStateAlive);
   
   mainBaseVec = kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID));
   // Focus on crates in our main base.
   if ((mainBaseVec != cInvalidVector) && (totalNumCrates >= 1))
   {
      closeNumCrates = getUnitCountByLocation(cUnitTypeAbstractResourceCrate, cMyID, cUnitStateAlive, mainBaseVec, 20.0) +
         getUnitCountByLocation(cUnitTypeAbstractResourceCrate, 0, cUnitStateAlive, mainBaseVec, 20.0);
   }
   
   if (closeNumCrates <= 0)
   {
      gatherersWanted = 1; // One gatherer if the crates are not close to our base.
      planPriority = 84;   // Lower priority as well.
   }
   else
   {
      totalNumCrates = closeNumCrates;
      gatherersWanted = (totalNumCrates + 3) / 3; // One gatherer plus one for each three crates, capped at five.
      if (gatherersWanted > 5)
      {
         gatherersWanted = 5;
      }
   }
   
   if (totalNumCrates <= 0)
   {
      gatherersWanted = 0;
   }
   
   if (cratePlanID < 0) // First run or after plan has gone invalid.
   {
      cratePlanID = aiPlanCreate("Main Base Crate", cPlanGather);
      aiPlanSetBaseID(cratePlanID, kbBaseGetMainID(cMyID));
      aiPlanSetVariableInt(cratePlanID, cGatherPlanResourceUnitTypeFilter, 0, cUnitTypeAbstractResourceCrate);
      aiPlanSetVariableInt(cratePlanID, cGatherPlanResourceType, 0, cAllResources);
      // aiPlanSetVariableInt(cratePlanID, cGatherPlanFindNewResourceTimeOut, 0, 20000);
      aiPlanAddUnitType(cratePlanID, gEconUnit, gatherersWanted, gatherersWanted, gatherersWanted);
      aiPlanSetDesiredPriority(cratePlanID, planPriority);
      aiPlanSetActive(cratePlanID);
      debugEconomy("Activated crate gather plan " + cratePlanID);
   }
   
   if (aiPlanGetState(cratePlanID) == -1)
   {
      debugEconomy("Crate gather plan " + cratePlanID + " is invalid");
      aiPlanDestroy(cratePlanID);
      cratePlanID = -1;
      return; // Set up a valid plan next run.
   }
   
   if (cMyCiv != cCivGermans)
   {
      aiPlanAddUnitType(cratePlanID, gEconUnit, gatherersWanted, gatherersWanted, gatherersWanted);
   }
   else
   {
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) > 0)
      {
         aiPlanAddUnitType(cratePlanID, gEconUnit, gatherersWanted, gatherersWanted, gatherersWanted);
         aiPlanAddUnitType(cratePlanID, cUnitTypeSettlerWagon, 0, 0, 0);
      }
      else
      {
         aiPlanAddUnitType(cratePlanID, gEconUnit, 0, 0, 0);
         aiPlanAddUnitType(cratePlanID, cUnitTypeSettlerWagon,
            (gatherersWanted + 1) / 2, (gatherersWanted + 1) / 2, (gatherersWanted + 1) / 2);
      }
   }
}

//==============================================================================
// getValidResourceAmount
//==============================================================================
float getValidResourceAmount(int resource = cResourceFood, float maxDistance = 80.0, bool searchAllAreaGroups = false)
{
   int mainBaseID = kbBaseGetMainID(cMyID);
   
   if (mainBaseID < 0)
   {
      return 0.0;
   }
   vector searchPosition = aiGetGatherCenterPositionOverride();
   if (searchPosition == cInvalidVector)
   {
      searchPosition = kbBaseGetLocation(cMyID, mainBaseID);
   }
   
   //int numGatherers = kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) +
   //                   kbUnitCount(cMyID, cUnitTypeSettlerWagon, cUnitStateAlive);
   int numberBases = kbBaseGetNumber(cMyID);
   int baseID = -1;
   int resourceAmount = 0;
   //float percentOnResource = xsArrayGetFloat(gRawResourcePercentages, resource);
   //int numResourceGatherers = percentOnResource * numGatherers;
   
   switch (resource)
   {
      case cResourceFood:
      {
         static int startingHuntAmount = -1;
         if (startingHuntAmount < 0)
         {
            if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
            {
               startingHuntAmount = kbGetAmountValidResourcesByLocation(searchPosition, cResourceFood, cAIResourceSubTypeHunt,
                  maxDistance, searchAllAreaGroups);
            }
            else
            {
               startingHuntAmount = 0;
            }
         }
         
         for (i = 0; < numberBases)
         {
            baseID = kbBaseGetIDByIndex(cMyID, i);
            if (kbBaseGetSettlement(cMyID, baseID) == false)
            {
               continue;
            }
            if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
            {
               resourceAmount += kbGetAmountValidResourcesByLocation(searchPosition, cResourceFood, cAIResourceSubTypeHunt,
                  maxDistance, searchAllAreaGroups);
            }
            // Don't count fruits unless we're Japanese, they're too slow compared to huntables.
            if ((startingHuntAmount == 0) || (gCountBerries == true))
            {
               resourceAmount += kbGetAmountValidResourcesByLocation(searchPosition, cResourceFood, cAIResourceSubTypeEasy,
                  maxDistance, searchAllAreaGroups);
            }
         }
         break;
      }
      case cResourceWood:
      {
         for (i = 0; < numberBases)
         {
            baseID = kbBaseGetIDByIndex(cMyID, i);
            if (kbBaseGetSettlement(cMyID, baseID) == false)
            {
               continue;
            }
            resourceAmount += kbGetAmountValidResourcesByLocation(searchPosition, cResourceWood, cAIResourceSubTypeEasy,
               maxDistance, searchAllAreaGroups);
         }
         break;
      }
      case cResourceGold:
      {
         if ((cMyCiv != cCivXPIroquois) && (cMyCiv != cCivXPSioux) && (cMyCiv != cCivInuitsMain) && (cMyCiv != cCivCharrua) && (cMyCiv != cCivCalusa))
         {
            for (i = 0; < numberBases)
            {
               baseID = kbBaseGetIDByIndex(cMyID, i);
               if (kbBaseGetSettlement(cMyID, baseID) == false)
               {
                  continue;
               }
               resourceAmount += kbGetAmountValidResourcesByLocation(searchPosition, cResourceGold, cAIResourceSubTypeEasy,
                  maxDistance, searchAllAreaGroups);
            }
         }
         else
         {
            static int mineQuery = -1;
            vector location = cInvalidVector;
            int mineCount = 0;
            int mineID = -1;
            // For natives we just go through each mine and count total resources.
            if (mineQuery < 0)
            {
               mineQuery = kbUnitQueryCreate("Mine query for resource check");
               kbUnitQuerySetPlayerID(mineQuery, 0);
               kbUnitQuerySetUnitType(mineQuery, cUnitTypeAbstractMine);
               kbUnitQuerySetAscendingSort(mineQuery, true); // Ascending distance from initial location.
            }
            
            kbUnitQuerySetMaximumDistance(mineQuery, maxDistance);
            
            for (i = 0; < numberBases)
            {
               baseID = kbBaseGetIDByIndex(cMyID, i);
               if (kbBaseGetSettlement(cMyID, baseID) == false)
               {
                  continue;
               }
               location = kbBaseGetLocation(cMyID, baseID);
               kbUnitQuerySetPosition(mineQuery, location);
               kbUnitQueryResetResults(mineQuery);
               mineCount = kbUnitQueryExecute(mineQuery);
               for (j = 0; < mineCount)
               {
                  mineID = kbUnitQueryGetResult(mineQuery, j);
                  if (searchAllAreaGroups == false)
                  {
                     if (kbAreaGroupGetIDByPosition(kbUnitGetPosition(mineID)) !=
                        kbAreaGroupGetIDByPosition(kbBaseGetLocation(cMyID, mainBaseID)))
                     {
                        continue;
                     }
                  }
                  resourceAmount = resourceAmount + kbUnitGetResourceAmount(mineID, cResourceGold);
               }
            }
         }
         
         /*if (civIsAsian() == true || civIsAfrican() == true)
            numFarms = gNumberGoldPaddies;
         else
            numFarms = kbUnitCount(cMyID, gPlantationUnit, cUnitStateAlive);
   
         numResourceGatherers = numResourceGatherers - numFarms * cMaxSettlersPerPlantation;*/
         break;
      }
   }
   
   return resourceAmount;
}


//==============================================================================
// getValidResourceInfo
//==============================================================================
class ValidResourceInfo
{
   float amount = 0.0;
   int numEstimatedGatherers = 0;
   int amountPerGatherer = 0;
};

ValidResourceInfo getValidResourceInfo(int resource = cResourceFood, float maxDistance = 80.0, bool searchAllAreaGroups = false)
{
   ValidResourceInfo result;
   int numGatherers = kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) +
      kbUnitCount(cMyID, cUnitTypeSettlerWagon, cUnitStateAlive);
   float percentOnResource = xsArrayGetFloat(gRawResourcePercentages, resource);
   
   result.amount = getValidResourceAmount(resource, maxDistance, searchAllAreaGroups);
   result.numEstimatedGatherers = percentOnResource * numGatherers;
   if (result.numEstimatedGatherers > 0)
   {
      result.amountPerGatherer = result.amount / result.numEstimatedGatherers;
   }
   else
   {
      result.amountPerGatherer = result.amount;
   }
   return result;
}

//==============================================================================
// handleExcessResources
// When we can satisfy all our plans resource requirements, do something to keep resource balanced.
//==============================================================================
bool handleExcessResources()
{
   float goldAmount = kbResourceGet(cResourceGold);
   float woodAmount = kbResourceGet(cResourceWood);
   float foodAmount = kbResourceGet(cResourceFood);
   int age = kbGetAge();
   bool inAgeTransition = agingUp();
   
   if (inAgeTransition == true)
   {
      age++;
   }
   
   if (age == cAge1 && gAgeUpResearchPlan < 0)
   {
      xsArraySetFloat(gExtraResourceNeeds, cResourceGold, 0.0);
      xsArraySetFloat(gExtraResourceNeeds, cResourceWood, 0.0);
      xsArraySetFloat(gExtraResourceNeeds, cResourceFood, 800.0);
      
      return true;
   }
   else if (age == cAge2 && inAgeTransition == true)
   {
      int ageUpPolitician = -1;
      int flags = 0;
      float goldValue = 0.0;
      float woodValue = 0.0;
      float foodValue = 0.0;
      
      if (aiPlanGetType(gAgeUpResearchPlan) == cPlanBuild)
      {
         ageUpPolitician = aiPlanGetVariableInt(gAgeUpResearchPlan, cBuildPlanBuildingTypeID, 0);
         ageUpPolitician = kbProtoUnitGetAssociatedTech(ageUpPolitician);
      }
      else
      {
         ageUpPolitician = aiPlanGetVariableInt(gAgeUpResearchPlan, cResearchPlanTechID, 0);
      }
      
      flags = kbTechGetHCCardFlags(ageUpPolitician);
      goldValue = kbTechGetHCCardValuePerResource(ageUpPolitician, cResourceGold);
      woodValue = kbTechGetHCCardValuePerResource(ageUpPolitician, cResourceWood);
      foodValue = kbTechGetHCCardValuePerResource(ageUpPolitician, cResourceFood);
      
      if (btRushBoom > 0.0)
      {
         // Any politician delivering gold and wood
         if ((goldValue >= 100.0 && woodValue < 100.0 && foodValue < 100.0) ||
            (goldValue < 100.0 && woodValue >= 100.0 && foodValue < 100.0))
         {
            xsArraySetFloat(gExtraResourceNeeds, cResourceGold, 0.0);
            xsArraySetFloat(gExtraResourceNeeds, cResourceWood, 0.0);
            xsArraySetFloat(gExtraResourceNeeds, cResourceFood, 600.0);
         }
         else // For everything else, gather wood to prepare for immediate building construction after aging up.
         {
            xsArraySetFloat(gExtraResourceNeeds, cResourceGold, 0.0);
            xsArraySetFloat(gExtraResourceNeeds, cResourceWood, 400.0);
            xsArraySetFloat(gExtraResourceNeeds, cResourceFood, 0.0);
         }
      }
      else
      {
         // keep gathering food for FF.
         xsArraySetFloat(gExtraResourceNeeds, cResourceGold, 0.0);
         xsArraySetFloat(gExtraResourceNeeds, cResourceWood, 0.0);
         xsArraySetFloat(gExtraResourceNeeds, cResourceFood, 800.0);
      }
      
      return true;
   }
   else if ((age < cAge4) && (gAgeUpResearchPlan < 0))
   {
      // start gathering resources for age up.
      float ageUpGoldNeeded = 1000.0;
      float ageUpFoodNeeded = 1200.0;
      
      if (age == cAge3)
      {
         ageUpGoldNeeded = 1200.0;
         ageUpFoodNeeded = 2000.0;
      }
      
      if (goldAmount < ageUpGoldNeeded)
      {
         xsArraySetFloat(gExtraResourceNeeds, cResourceGold, goldAmount - ageUpGoldNeeded);
      }
      xsArraySetFloat(gExtraResourceNeeds, cResourceWood, 0.0);
      if (foodAmount < ageUpFoodNeeded)
      {
         xsArraySetFloat(gExtraResourceNeeds, cResourceFood, foodAmount - ageUpFoodNeeded);
      }
      return true;
   }

   debugEconomy("***** WARNING: UNHANDLED EXCESS RESOURCES *****");
   
   return false;
}

//==============================================================================
/* updateResourceDistribution

   Predict our resource needs based on plan costs and resource crates we are going
   to ship.
*/
//==============================================================================
void updateResourceDistribution(bool force = false)
{
   float planGoldNeeded = 0.0;
   float planWoodNeeded = 0.0;
   float planFoodNeeded = 0.0;
   float totalPlanGoldNeeded = 0.0;
   float totalPlanWoodNeeded = 0.0;
   float totalPlanFoodNeeded = 0.0;
   float goldAmount = 0.0;
   float woodAmount = 0.0;
   float foodAmount = 0.0;
   float goldNeeded = 0.0;
   float woodNeeded = 0.0;
   float foodNeeded = 0.0;
   float totalNeeded = 0.0;
   int planID = -1;
   int trainUnitType = -1;
   int trainCount = 0;
   int numPlans = aiPlanGetActiveCount();
   int planType = -1;
   bool reserveForVillagers = false;
   bool reserveForFishingBoats = false;
   float goldReservedRate = 0.0;
   float woodReservedRate = 0.0;
   float foodReservedRate = 0.0;
   float goldPercentage = 0.0;
   float woodPercentage = 0.0;
   float foodPercentage = 0.0;
   float lastGoldPercentage = aiGetResourcePercentage(cResourceGold);
   float lastWoodPercentage = aiGetResourcePercentage(cResourceWood);
   float lastFoodPercentage = aiGetResourcePercentage(cResourceFood);
   int planPri = 50;
   int highestPri = 50;
   int highestPriPlanID = -1;
   static int lastHighestPriPlanID = -1;
   float highestPriPlanGoldNeeded = 0.0;
   float highestPriPlanWoodNeeded = 0.0;
   float highestPriPlanFoodNeeded = 0.0;
   int numberSendingCards = aiHCGetNumberSendingCards();
   int cardIndex = -1;
   int cardFlags = 0;
   int crateQuery = createSimpleUnitQuery(cUnitTypeAbstractResourceCrate, cMyID, cUnitStateAlive);
   int numberCrates = kbUnitQueryExecute(crateQuery);
   int crateID = -1;
   float handicap = kbGetPlayerHandicap(cMyID);
   float cost = 0.0;
   float trainPoints = 0.0;
   int numberBuildingsWanted = 0;
   static int lastChangeTime = 0;
   int time = xsGetTime();
   
   aiSetResourceGathererPercentageWeight(cRGPScript, 1.0);
   aiSetResourceGathererPercentageWeight(cRGPCost, 0.0);
   debugEconomy("updateResourceDistribution(): number plans=" + numPlans);
   for (i = 0; < numPlans)
   {
      planID = aiPlanGetIDByActiveIndex(i);
      planType = aiPlanGetType(planID);
      planPri = aiPlanGetDesiredResourcePriority(planID);
      if (planType == cPlanTrain)
      {
         trainUnitType = aiPlanGetVariableInt(planID, cTrainPlanUnitType, 0);
         trainCount = aiPlanGetVariableInt(planID, cTrainPlanNumberToMaintain, 0);
         if (trainUnitType == gEconUnit)
         {
            // Ottomans train villager automatically.
            if ((cMyCiv != cCivOttomans || (gRevolutionType & cRevolutionEconomic) == cRevolutionEconomic) &&
               kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) < trainCount && kbGetPop() < kbGetPopCap())
            {
               // Reserve gather rate so we always have Villager training at each Town Center
               reserveForVillagers = true;
            }
            continue;
         }
         if (trainUnitType == gFishingUnit)
         {
            if ((gRevolutionType == 0 || (gRevolutionType & cRevolutionEconomic) == cRevolutionEconomic) &&
               kbUnitCount(cMyID, gFishingUnit, cUnitStateABQ) < trainCount && kbGetPop() < kbGetPopCap())
            {
               reserveForFishingBoats = true;
            }
            continue;
         }
      }
      if (planType == cPlanTrain || planType == cPlanBuild || planType == cPlanBuildWall || planType == cPlanResearch ||
         planType == cPlanRepair)
      {
         planGoldNeeded = aiPlanGetFutureNeedsCostPerResource(planID, cResourceGold);
         planWoodNeeded = aiPlanGetFutureNeedsCostPerResource(planID, cResourceWood);
         planFoodNeeded = aiPlanGetFutureNeedsCostPerResource(planID, cResourceFood);
         totalPlanGoldNeeded += planGoldNeeded;
         totalPlanWoodNeeded += planWoodNeeded;
         totalPlanFoodNeeded += planFoodNeeded;
         if (planPri > highestPri)
         {
            highestPri = planPri;
            highestPriPlanID = planID;
            highestPriPlanGoldNeeded = planGoldNeeded;
            highestPriPlanWoodNeeded = planWoodNeeded;
            highestPriPlanFoodNeeded = planFoodNeeded;
         }
         debugEconomy("updateResourceDistribution(): name=" + aiPlanGetName(planID) + ", needed=(" +
            planGoldNeeded + ", " + planWoodNeeded + ", " + planFoodNeeded + ")");
      }
   }
   
   // Additional build plan demands because we only queue up 1 building of each type at a time.
   if (cvOkToBuild == true)
   {
      if (cMyCiv != cCivXPSioux)
      {
         // House.
         numberBuildingsWanted = ((10 + 5 * kbGetAge()) - (kbGetPopCap() - kbGetPop()) - 1) / kbProtoUnitGetPopCap(gHouseUnit);
         if (numberBuildingsWanted > 0)
         {
            planWoodNeeded = numberBuildingsWanted * kbUnitCostPerResource(gHouseUnit, cResourceWood);
            totalPlanWoodNeeded += planWoodNeeded;
            debugEconomy("updateResourceDistribution(): additional houses=" + numberBuildingsWanted + ", needed=(0.0, " +
               planWoodNeeded + ", 0.0)");
         }
      }
   }
   
   goldAmount = kbResourceGet(cResourceGold);
   woodAmount = kbResourceGet(cResourceWood);
   foodAmount = kbResourceGet(cResourceFood);
   
   // Add resource amount of sending cards from HC.
   for (i = 0; < numberSendingCards)
   {
      cardIndex = aiHCGetSendingCardIndex(i);
      cardFlags = aiHCDeckGetCardFlags(gDefaultDeck, cardIndex);
      if ((cardFlags & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate)
      {
         goldAmount = goldAmount + aiHCDeckGetCardValuePerResource(gDefaultDeck, cardIndex, cResourceGold) * handicap;
         woodAmount = woodAmount + aiHCDeckGetCardValuePerResource(gDefaultDeck, cardIndex, cResourceWood) * handicap;
         foodAmount = foodAmount + aiHCDeckGetCardValuePerResource(gDefaultDeck, cardIndex, cResourceFood) * handicap;
      }
   }
   
   // Add resource amount of crates we have now.
   for (i = 0; < numberCrates)
   {
      crateID = kbUnitQueryGetResult(crateQuery, i);
      goldAmount += kbUnitGetResourceAmount(crateID, cResourceGold) * handicap;
      woodAmount += kbUnitGetResourceAmount(crateID, cResourceWood) * handicap;
      foodAmount += kbUnitGetResourceAmount(crateID, cResourceFood) * handicap;
   }
   
   debugEconomy("updateResourceDistribution(): total=(" + totalPlanGoldNeeded + ", " + totalPlanWoodNeeded + ", " +
      totalPlanFoodNeeded + "), amount=(" + goldAmount + ", " + woodAmount + ", " + foodAmount + ")");
   
   // If we don't have enough resources for our highest priority plan, limit other plans' resource needs to prioritize
   // the plan first.
   float actualGoldRate = aiGetActualGatherRate(cResourceGold);
   float actualWoodRate = aiGetActualGatherRate(cResourceWood);
   float actualFoodRate = aiGetActualGatherRate(cResourceFood);
   bool ignoreChange = false;
   
   if (highestPriPlanID == lastHighestPriPlanID)
   {
      if (goldAmount < highestPriPlanGoldNeeded || woodAmount < highestPriPlanWoodNeeded ||
         foodAmount < highestPriPlanFoodNeeded)
      {
         if (time - lastChangeTime < 60000)
         {
            debugEconomy("updateResourceDistribution(): Ignoring resource distribution change until we have enough resources for " +
               aiPlanGetName(planID));
            ignoreChange = true;
         }
         // If one minute passed, make sure we have gatherers on the resource we need.
         else if ((goldAmount >= highestPriPlanGoldNeeded || actualGoldRate > 0.0) &&
            (woodAmount >= highestPriPlanWoodNeeded || actualWoodRate > 0.0) &&
            (foodAmount >= highestPriPlanFoodNeeded || actualFoodRate > 0.0))
         {
            debugEconomy("updateResourceDistribution(): Ignoring resource distribution change until we have enough resources for " +
               aiPlanGetName(planID));
            ignoreChange = true;
         }
         else
         {
            // Reset last highest pri plan so we won't be blocked by change time threshold checks.
            lastHighestPriPlanID = -1;
         }
      }
   }
   
   if (((goldAmount + actualGoldRate * 60.0) < highestPriPlanGoldNeeded ||
      (woodAmount + actualWoodRate * 60.0) < highestPriPlanWoodNeeded ||
      (foodAmount + actualFoodRate * 60.0) < highestPriPlanFoodNeeded) &&
      ignoreChange == false)
   {
      float ratio = kbUnitCount(cMyID, gEconUnit, cUnitStateAlive) +
         2 * kbUnitCount(cMyID, cUnitTypeSettlerWagon, cUnitStateAlive);
      ratio = ratio * handicap;
      
      // 1 minute income of the most needed resource gather rate
      if (goldAmount < highestPriPlanGoldNeeded)
      {
         if ((cMyCiv == cCivXPIroquois) || (cMyCiv == cCivXPSioux) || (cMyCiv == cCivInuitsMain) || (cMyCiv == cCivCharrua) || (cMyCiv == cCivCalusa))
         {
            if (gTimeForPlantations == true)
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, gPlantationUnit) * 0.5;
            }
            else
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypedeFurTrade) * 0.5;
            }
         }
         else
         {
            if (gTimeForPlantations == true)
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, gPlantationUnit, cResourceGold) * 0.5;
            }
            else
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeAbstractMine) * 0.5;
            }
         }
      }
      else if (woodAmount < highestPriPlanWoodNeeded)
      {
         if (gTimeForWoodBuildings == true)
         {
            ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, gWoodUnit, cResourceWood) * 0.5;
         }
         else
         {
            ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeTree) * 0.5;
         }
      }
      else
      {
         if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
         {
            if (gTimeToFarm == true)
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, gFarmUnit, cResourceFood) * 0.5;
            }
            else
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeypBerryBuilding) * 0.5;
            }
         }
         else
         {
            if (gTimeToFarm == true)
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, gFarmUnit, cResourceFood) * 0.5;
            }
            else
            {
               ratio = ratio * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeHuntable) * 0.5;
            }
         }
      }
      ratio = ratio / (totalPlanGoldNeeded + totalPlanWoodNeeded + totalPlanFoodNeeded);
      
      totalPlanGoldNeeded = highestPriPlanGoldNeeded + ratio * (totalPlanGoldNeeded - highestPriPlanGoldNeeded);
      totalPlanWoodNeeded = highestPriPlanWoodNeeded + ratio * (totalPlanWoodNeeded - highestPriPlanWoodNeeded);
      totalPlanFoodNeeded = highestPriPlanFoodNeeded + ratio * (totalPlanFoodNeeded - highestPriPlanFoodNeeded);
      debugEconomy("Prioritizing resource gathering for plan " + aiPlanGetName(highestPriPlanID));
   }
   else
   {
      highestPriPlanID = -1;
   }
   
   goldNeeded = totalPlanGoldNeeded - goldAmount;
   woodNeeded = totalPlanWoodNeeded - woodAmount;
   foodNeeded = totalPlanFoodNeeded - foodAmount;
   
   debugEconomy("Resource needed, gold=" + goldNeeded + ", wood=" + woodNeeded + ", food=" + foodNeeded);
   
   xsArraySetFloat(gResourceNeeds, cResourceGold, goldNeeded);
   xsArraySetFloat(gResourceNeeds, cResourceWood, woodNeeded);
   xsArraySetFloat(gResourceNeeds, cResourceFood, foodNeeded);
   
   if (reserveForVillagers == true)
   {
      // reserve gather rate so we always have villager training at each town center
      // TODO: this needs to be more consistent in exploration age for villagers costing non food.
      if (gRevolutionType == 0 || (gRevolutionType & cRevolutionEconomic) == cRevolutionEconomic)
      {
         trainPoints = kbUnitGetTrainPoints(gEconUnit);
         
         cost = kbUnitCostPerResource(gEconUnit, cResourceFood);
         
         if (cMyCiv == cCivRussians)
         {
            cost = cost * 3.0;
         }
         if (cost > 0.0)
         {
            if (foodNeeded > -2.0 * cost)
            {
               foodReservedRate = foodReservedRate + (cost / trainPoints);
            }
            else if (foodNeeded > -1.0 * cost)
            {
               foodReservedRate = foodReservedRate + (foodNeeded + cost) / (0.0 - cost) * (cost / trainPoints);
            }
         }
         else
         {
            cost = kbUnitCostPerResource(gEconUnit, cResourceWood);
            if (cost > 0.0)
            {
               if (woodNeeded > -2.0 * cost)
               {
                  woodReservedRate = woodReservedRate + (cost / trainPoints);
               }
               else if (woodNeeded > -1.0 * cost)
               {
                  woodReservedRate = woodReservedRate + (woodNeeded + cost) / (0.0 - cost) * (cost / trainPoints);
               }
            }
            else
            {
               cost = kbUnitCostPerResource(gEconUnit, cResourceGold);
               if (cost > 0.0)
               {
                  if (goldNeeded > -2.0 * cost)
                  {
                     goldReservedRate = goldReservedRate + (cost / trainPoints);
                  }
                  else if (goldNeeded > -1.0 * cost)
                  {
                     goldReservedRate = goldReservedRate + (goldNeeded + cost) / (0.0 - cost) * (cost / trainPoints);
                  }
               }
            }
         }
      }
   }
   if (reserveForFishingBoats == true)
   {
      trainPoints = kbUnitGetTrainPoints(gFishingUnit);
      cost = kbUnitCostPerResource(gFishingUnit, cResourceWood);
      if (woodNeeded > -2.0 * cost)
      {
         woodReservedRate = woodReservedRate + (cost / trainPoints);
      }
      else if (woodNeeded > -1.0 * cost)
      {
         woodReservedRate = woodReservedRate + (woodNeeded + cost) / (0.0 - cost) * (cost / trainPoints);
      }
   }
   // Reserve for houses in age2.
   if (kbGetAge() == cAge2 && (kbGetPopCap() - kbGetPop()) < 40)
   {
      trainPoints = kbUnitGetTrainPoints(gHouseUnit);
      cost = 10.0 * kbUnitCostPerResource(gHouseUnit, cResourceWood) / kbProtoUnitGetPopCap(gHouseUnit);
      if (woodNeeded > -2.0 * cost)
      {
         woodReservedRate = woodReservedRate + (cost / trainPoints);
      }
      else if (woodNeeded > -1.0 * cost)
      {
         woodReservedRate = woodReservedRate + (woodNeeded + cost) / (0.0 - cost) * (cost / trainPoints);
      }
   }
   
   
   if (cvOkToGatherFood == false || (gMarketBuySellTypes & (1 << cMarketBuyFoodWithGold)) != 0)
   {
      foodReservedRate = 0.0;
   }
   if (cvOkToGatherWood == false || (gMarketBuySellTypes & (1 << cMarketBuyWoodWithGold)) != 0)
   {
      woodReservedRate = 0.0;
   }
   if (cvOkToGatherGold == false || (gMarketBuySellTypes & (1 << cMarketSellFoodForGold)) != 0)
   {
      goldReservedRate = 0.0;
   }
   if (cvOkToGatherGold == false || (gMarketBuySellTypes & (1 << cMarketSellWoodForGold)) != 0)
   {
      goldReservedRate = 0.0;
   }
   
   aiSetReservedGatherRate(cResourceGold, goldReservedRate);
   aiSetReservedGatherRate(cResourceWood, woodReservedRate);
   aiSetReservedGatherRate(cResourceFood, foodReservedRate);
   debugEconomy("updateResourceDistribution(): reserved rate=("+goldReservedRate+", "+woodReservedRate+", "+foodReservedRate+")");
   
   if (goldNeeded < 0.0)
   {
      goldNeeded = 0.0;
   }
   if (woodNeeded < 0.0)
   {
      woodNeeded = 0.0;
   }
   if (foodNeeded < 0.0)
   {
      foodNeeded = 0.0;
   }
   
   if (cvOkToGatherGold == false)
   {
      goldNeeded = 0.0;
      totalPlanGoldNeeded = 0.0;
   }
   if (cvOkToGatherWood == false)
   {
      woodNeeded = 0.0;
      totalPlanWoodNeeded = 0.0;
   }
   if (cvOkToGatherFood == false)
   {
      foodNeeded = 0.0;
      totalPlanFoodNeeded = 0.0;
   }
   
   totalNeeded = goldNeeded + woodNeeded + foodNeeded;
   gExcessResources = false;
   
   if (totalNeeded > 0.0)
   {
      goldPercentage = goldNeeded / totalNeeded;
      woodPercentage = woodNeeded / totalNeeded;
      foodPercentage = foodNeeded / totalNeeded;
   }
   else
   {
      goldPercentage = 0.334;
      woodPercentage = 0.333;
      foodPercentage = 0.333;
   }
   
   xsArraySetFloat(gRawResourcePercentages, cResourceGold, goldPercentage);
   xsArraySetFloat(gRawResourcePercentages, cResourceWood, woodPercentage);
   xsArraySetFloat(gRawResourcePercentages, cResourceFood, foodPercentage);
   
   // We have enough resource for our plans
   if (totalNeeded <= 0.0)
   {
      if (totalNeeded == 0.0)
      {
         bool excessResources = handleExcessResources();
         
         if (excessResources == true)
         {
            goldNeeded = xsArrayGetFloat(gResourceNeeds, cResourceGold) + xsArrayGetFloat(gExtraResourceNeeds, cResourceGold);
            woodNeeded = xsArrayGetFloat(gResourceNeeds, cResourceWood) + xsArrayGetFloat(gExtraResourceNeeds, cResourceWood);
            foodNeeded = xsArrayGetFloat(gResourceNeeds, cResourceFood) + xsArrayGetFloat(gExtraResourceNeeds, cResourceFood);
            
            // Do we at least have 1 resource not enough in stock?
            if (goldNeeded > 0.0 || woodNeeded > 0.0 || foodNeeded > 0.0)
            {
               if (goldNeeded > 0.0)
               {
                  goldNeeded = 0.0;
               }
               if (woodNeeded > 0.0)
               {
                  woodNeeded = 0.0;
               }
               if (foodNeeded > 0.0)
               {
                  foodNeeded = 0.0;
               }
               
               totalNeeded = goldNeeded + woodNeeded + foodNeeded;
               debugEconomy("Extra resource needed, gold=" + goldNeeded + ", wood=" + woodNeeded + ", food=" + foodNeeded);
               
               excessResources = false;
            }
         }
         else
         {
            // Unhandled situation, nothing can be done now to prevent us from having excess resources.
            excessResources = true;
         }
         
         if (excessResources == true)
         {
            // We have excess resources, don't move around until we have resources in demand.
            gExcessResources = true;
            ignoreChange = true;
         }
      }
   }
   
   // recalculate resource needed when market buy sell is enabled.
   if (gMarketBuySellTypes != 0)
   {
      if ((gMarketBuySellTypes & (1 << cMarketBuyFoodWithGold)) != 0 || (gMarketBuySellTypes & (1 << cMarketBuyWoodWithGold)) != 0)
      {
         // amount of gold needed to buy for food.
         float goldNeededForFood = 0.0;
         float goldNeededForWood = 0.0;
         float totalGoldNeededForBuying = 0.0;
         
         if ((gMarketBuySellTypes & (1 << cMarketBuyFoodWithGold)) != 0)
         {
            goldNeededForFood = foodNeeded * aiGetMarketBuyCost(cResourceFood) / 100.0;
            foodNeeded = 0.0;
         }
         if ((gMarketBuySellTypes & (1 << cMarketBuyWoodWithGold)) != 0)
         {
            goldNeededForWood = woodNeeded * aiGetMarketBuyCost(cResourceWood) / 100.0;
            woodNeeded = 0.0;
         }
         
         totalGoldNeededForBuying = goldNeeded + goldNeededForFood + goldNeededForWood;
         if (totalGoldNeededForBuying > 0.0)
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyFoodWithGold, goldNeededForFood / totalGoldNeededForBuying);
            xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyWoodWithGold, goldNeededForWood / totalGoldNeededForBuying);
         }
         else
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyFoodWithGold, 0.0);
            xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyWoodWithGold, 0.0);
         }
         
         goldNeeded = totalGoldNeededForBuying;
         woodNeeded = 0.0;
         totalNeeded = goldNeeded + foodNeeded;
      }
      else if ((gMarketBuySellTypes & (1 << cMarketSellFoodForGold)) != 0)
      {
         // amount of food needed to sell for gold.
         float foodNeededForGold = goldNeeded / aiGetMarketSellCost(cResourceFood) * 100.0;
         float totalFoodNeededForSelling = foodNeeded + foodNeededForGold;
         
         if (totalFoodNeededForSelling > 0.0)
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketSellFoodForGold, foodNeededForGold / totalFoodNeededForSelling);
         }
         else
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketSellFoodForGold, 0.0);
         }
         
         foodNeeded = totalFoodNeededForSelling;
         goldNeeded = 0.0;
         totalNeeded = woodNeeded + foodNeeded;
      }
      else if ((gMarketBuySellTypes & (1 << cMarketSellWoodForGold)) != 0)
      {
         // amount of wood needed to sell for gold.
         float woodNeededForGold = goldNeeded / aiGetMarketSellCost(cResourceWood) * 100.0;
         float totalWoodNeededForSelling = woodNeeded + woodNeededForGold;
         
         if (totalWoodNeededForSelling > 0.0)
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketSellWoodForGold, woodNeededForGold / totalWoodNeededForSelling);
         }
         else
         {
            xsArraySetFloat(gMarketBuySellPercentages, cMarketSellWoodForGold, 0.0);
         }
         
         woodNeeded = totalWoodNeededForSelling;
         goldNeeded = 0.0;
         totalNeeded = woodNeeded + foodNeeded;
      }
   }
   else
   {
      xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyFoodWithGold, 0.0);
      xsArraySetFloat(gMarketBuySellPercentages, cMarketBuyWoodWithGold, 0.0);
      xsArraySetFloat(gMarketBuySellPercentages, cMarketSellFoodForGold, 0.0);
      xsArraySetFloat(gMarketBuySellPercentages, cMarketSellWoodForGold, 0.0);
   }
   
   if (totalNeeded > 0.0)
   {
      goldPercentage = goldNeeded / totalNeeded;
      woodPercentage = woodNeeded / totalNeeded;
      foodPercentage = foodNeeded / totalNeeded;
   }
   else
   {
      goldPercentage = 0.334;
      woodPercentage = 0.333;
      foodPercentage = 0.333;
   }
   
   float goldError = goldPercentage - lastGoldPercentage;
   float woodError = woodPercentage - lastWoodPercentage;
   float foodError = foodPercentage - lastFoodPercentage;
   
   float actualGoldError = goldError;
   float actualWoodError = woodError;
   float actualFoodError = foodError;
   
   // If we didn't change percentages for a while, check against actual resource percentages, calculated by the internal solver.
   if (time - lastChangeTime >= 20 * 1000)
   {
      actualGoldError = goldPercentage - aiGetActualResourcePercentage(cResourceGold);
      actualWoodError = woodPercentage - aiGetActualResourcePercentage(cResourceWood);
      actualFoodError = foodPercentage - aiGetActualResourcePercentage(cResourceFood);
   }
   
   // sum of resource percentage errors over the past few runs, if we are over gathering certain resources
   // these values will surely become larger otherwise it should not increase overtime when our resource percentages are ideal.
   static float goldIntegral = 0.0;
   static float woodIntegral = 0.0;
   static float foodIntegral = 0.0;
   
   goldIntegral += (goldError + actualGoldError) / 2.0;
   woodIntegral += (woodError + actualWoodError) / 2.0;
   foodIntegral += (foodError + actualFoodError) / 2.0;
   
   debugEconomy("updateResourceDistribution(): resource percentage=(" + lastGoldPercentage + ", " + lastWoodPercentage + ", " +
      lastFoodPercentage + ")");
   debugEconomy("updateResourceDistribution(): resource percentage error=(" + goldError + ", " + woodError + ", " +
      foodError + ")");
   debugEconomy("updateResourceDistribution(): actual resource percentage error=(" + actualGoldError + ", " + actualWoodError + ", " +
      actualFoodError + ")");
   debugEconomy("updateResourceDistribution(): resource percentage integral=(" + goldIntegral + ", " + woodIntegral + ", " +
      foodIntegral + ")");
   
   // TODO: other possible ways to reduce resource percentage changes, such as not changing military production unit types too
   // often.
   if (ignoreChange == false)
   {
      float absError = abs(goldError) + abs(woodError) + abs(foodError);
      float actualAbsError = abs(actualGoldError) + abs(actualWoodError) + abs(actualFoodError);
      
      // Pick the larger one.
      if (absError < actualAbsError)
      {
         absError = actualAbsError;
      }
      
      float absIntegral = abs(goldIntegral) + abs(woodIntegral) + abs(foodIntegral);
      
      int changeTimeThreshold = 30;
      
      // When we need more resource types, it usually indicates our distribution is more stable, thus we could increase the time
      // threshold for changing.
      if (goldPercentage > 0.0)
      {
         changeTimeThreshold += 30;
      }
      if (woodPercentage > 0.0)
      {
         changeTimeThreshold += 30;
      }
      if (foodPercentage > 0.0)
      {
         changeTimeThreshold += 30;
      }
      if (changeTimeThreshold < 120)
      {
         changeTimeThreshold = 60;
      }
      
      int changeFlags = 0;
      const int cChangeFlagTooSoon = 1;
      const int cChangeFlagLowDemand = 2;
      const int cChangeFlagSmallError = 4;
      
      if (time - lastChangeTime < changeTimeThreshold * 1000 &&
         (highestPriPlanID < 0 || highestPriPlanID == lastHighestPriPlanID) && absIntegral < 8.0)
      {
         changeFlags |= cChangeFlagTooSoon;
      }
      
      // Avoid ignoring change when we need a certain resource, but previously not.
      if ((goldPercentage == 0.0 || lastGoldPercentage > 0.0) &&
         (woodPercentage == 0.0 || lastWoodPercentage > 0.0) && (foodPercentage == 0.0 || lastFoodPercentage > 0.0))
      {
         // Avoid tasking villagers around if we are on low demand.
         if ((actualGoldRate * changeTimeThreshold >= goldNeeded) && (actualWoodRate * changeTimeThreshold >= woodNeeded) &&
            (actualFoodRate * changeTimeThreshold >= foodNeeded))
         {
            changeFlags |= cChangeFlagLowDemand;
         }
         
         // When we are over gathering a certain resource also ignore this check.
         if (absError < 0.5 && absIntegral < 8.0)
         {
            changeFlags |= cChangeFlagSmallError;
         }
      }
      
      // Let's not move around in a minute unless there are urgent plans or large errors.
      if ((changeFlags & cChangeFlagTooSoon) != 0 && (changeFlags & cChangeFlagSmallError) != 0)
      {
         debugEconomy("updateResourceDistribution(): Avoid changing resource distribution too soon, last change time="+(lastChangeTime / 1000)+
            ", highestPriPlan="+highestPriPlanID);
         ignoreChange = true;
      }
      // Avoid tasking villagers around if we are on low demand.
      else if ((changeFlags & cChangeFlagLowDemand) != 0)
      {
         debugEconomy("updateResourceDistribution(): Ignoring resource distribution change due to low demand");
         ignoreChange = true;
      }
      // Avoid ignoring change when we need a certain resource, but previously not.
      // When we are over gathering a certain resource also ignore this check.
      else if ((changeFlags & cChangeFlagSmallError) != 0)
      {
         debugEconomy("updateResourceDistribution(): Ignoring small resource distribution change, absolute error =" + absError +
            ", integral=" + absIntegral);
         ignoreChange = true;
      }
      
   }
   
   if (goldPercentage > woodPercentage && goldPercentage > foodPercentage)
   {
      if (woodPercentage > foodPercentage)
      { // gold > wood > food
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 79;
            gGatherPlanPriorityBerry = 78;
            gGatherPlanPriorityMill = 80;
         }
         else
         {
            gGatherPlanPriorityHunt = 80;
            gGatherPlanPriorityBerry = 79;
            gGatherPlanPriorityMill = 78;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 81;
		   gGatherPlanPriorityWood = 80;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 80;
		   gGatherPlanPriorityWood = 81;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 82;
            gGatherPlanPriorityEstate = 83;
         }
         else
         {
            gGatherPlanPriorityMine = 83;
            gGatherPlanPriorityEstate = 82;
         }
         gGatherPlanPriorityFish = 19;
         gGatherPlanPriorityWhale = 20;
      }
      else
      { // gold > food > wood
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 80;
            gGatherPlanPriorityBerry = 79;
            gGatherPlanPriorityMill = 81;
         }
         else
         {
            gGatherPlanPriorityHunt = 81;
            gGatherPlanPriorityBerry = 80;
            gGatherPlanPriorityMill = 79;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 78;
		   gGatherPlanPriorityWood = 77;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 77;
		   gGatherPlanPriorityWood = 78;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 82;
            gGatherPlanPriorityEstate = 83;
         }
         else
         {
            gGatherPlanPriorityMine = 83;
            gGatherPlanPriorityEstate = 82;
         }
         gGatherPlanPriorityFish = 19;
         gGatherPlanPriorityWhale = 20;
      }
   }
   else if (woodPercentage > foodPercentage)
   {
      if (goldPercentage > foodPercentage)
      { // wood > gold > food
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 79;
            gGatherPlanPriorityBerry = 78;
            gGatherPlanPriorityMill = 80;
         }
         else
         {
            gGatherPlanPriorityHunt = 80;
            gGatherPlanPriorityBerry = 79;
            gGatherPlanPriorityMill = 78;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 83;
		   gGatherPlanPriorityWood = 81;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 81;
		   gGatherPlanPriorityWood = 83;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 81;
            gGatherPlanPriorityEstate = 82;
         }
         else
         {
            gGatherPlanPriorityMine = 82;
            gGatherPlanPriorityEstate = 81;
         }
         gGatherPlanPriorityFish = 19;
         gGatherPlanPriorityWhale = 20;
      }
      else
      { // wood > food > gold
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 81;
            gGatherPlanPriorityBerry = 80;
            gGatherPlanPriorityMill = 82;
         }
         else
         {
            gGatherPlanPriorityHunt = 82;
            gGatherPlanPriorityBerry = 81;
            gGatherPlanPriorityMill = 80;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 83;
		   gGatherPlanPriorityWood = 81;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 81;
		   gGatherPlanPriorityWood = 83;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 78;
            gGatherPlanPriorityEstate = 79;
         }
         else
         {
            gGatherPlanPriorityMine = 79;
            gGatherPlanPriorityEstate = 78;
         }
         gGatherPlanPriorityFish = 20;
         gGatherPlanPriorityWhale = 19;
      }
   }
   else
   {
      if (goldPercentage > woodPercentage)
      { // food > gold > wood
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 82;
            gGatherPlanPriorityBerry = 81;
            gGatherPlanPriorityMill = 83;
         }
         else
         {
            gGatherPlanPriorityHunt = 83;
            gGatherPlanPriorityBerry = 82;
            gGatherPlanPriorityMill = 81;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 78;
		   gGatherPlanPriorityWood = 77;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 77;
		   gGatherPlanPriorityWood = 78;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 79;
            gGatherPlanPriorityEstate = 80;
         }
         else
         {
            gGatherPlanPriorityMine = 80;
            gGatherPlanPriorityEstate = 79;
         }
         gGatherPlanPriorityFish = 20;
         gGatherPlanPriorityWhale = 19;
      }
      else
      { // food > wood > gold
         if (gPrioritizeFarms == true)
         {
            gGatherPlanPriorityHunt = 82;
            gGatherPlanPriorityBerry = 81;
            gGatherPlanPriorityMill = 83;
         }
         else
         {
            gGatherPlanPriorityHunt = 83;
            gGatherPlanPriorityBerry = 82;
            gGatherPlanPriorityMill = 81;
         }
		if (gPrioritizeWoodBuildings == true)
		{
		   gGatherPlanPriorityWoodBuilding = 80;
		   gGatherPlanPriorityWood = 79;
		}
		else
		{
		   gGatherPlanPriorityWoodBuilding = 79;
		   gGatherPlanPriorityWood = 80;
		}
         if (gPrioritizeEstates == true)
         {
            gGatherPlanPriorityMine = 78;
            gGatherPlanPriorityEstate = 79;
         }
         else
         {
            gGatherPlanPriorityMine = 79;
            gGatherPlanPriorityEstate = 78;
         }
         gGatherPlanPriorityFish = 20;
         gGatherPlanPriorityWhale = 19;
      }
   }

   if (ignoreChange == false || force == true)
   {
      aiSetResourcePercentage(cResourceGold, false, goldPercentage);
      aiSetResourcePercentage(cResourceWood, false, woodPercentage);
      aiSetResourcePercentage(cResourceFood, false, foodPercentage);
      aiNormalizeResourcePercentages(); // Set them to 1.0 total, just in case these don't add up.*/
      debugEconomy("updateResourceDistribution(): resource percentage=(" + goldPercentage + ", " + woodPercentage + ", " +
         foodPercentage + ")");
      debugEconomy("updateResourceDistribution(): resource needed=(" + goldNeeded + ", " + woodNeeded + ", " + foodNeeded + ")");
      
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceGold, xsArrayGetInt(gAdjustBreakdownAttempts, cResourceGold) + 1);
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceWood, xsArrayGetInt(gAdjustBreakdownAttempts, cResourceWood) + 1);
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceFood, xsArrayGetInt(gAdjustBreakdownAttempts, cResourceFood) + 1);
      
      goldIntegral = 0.0;
      woodIntegral = 0.0;
      foodIntegral = 0.0;
      
      lastChangeTime = time;
   }
   
   lastHighestPriPlanID = highestPriPlanID;
}

//==============================================================================
/* rule resourceManager

   Watch the resource balance, buy/sell imbalanced resources as needed.

   In initial build phase (first 5 Houses?) sell all food, buy wood with
   any gold.  Later, look for imbalances.
*/
//==============================================================================
rule resourceManager
inactive
minInterval 10
{
   bool goAgain = false;         // Set this flag if we do a buy or sell and want to quickly evaluate
   static bool fastMode = false; // Set this flag if we enter high-speed mode, clear it on leaving
   int time = xsGetTime();

   if (aiResourceIsLocked(cResourceGold) == true)
   {
      debugEconomy("Gold is locked");
      if (fastMode == true)
      {
         // We need to slow down.
         xsSetRuleMinIntervalSelf(10);
         debugEconomy("Resource manager going to slow mode");
         fastMode = false;
      }
      return;
   }
   
   if (kbGetAge() > cAge1)
   { // See if we have a critical shortage of anything
      float totalResources = kbResourceGet(cResourceFood) + kbResourceGet(cResourceWood) + kbResourceGet(cResourceGold);
      if (totalResources > 1000.0)
      {  // Don't request tribute if we're short on everything, just for imbalances.  And skip age 1, since we'll have
         // zero gold and mucho food.
         int mostNeededResource = getMostNeededResource();
         if (xsArrayGetFloat(gResourceNeeds, mostNeededResource) > 1000.0)
         {
            static int lastHumanTributeRequestTime = 0;
            static int lastComputerTributeRequestTime = 0;
            int statement = cAICommPromptToAllyRequestFood;
            
            if (mostNeededResource == cResourceWood)
            {
               statement = cAICommPromptToAllyRequestWood;
            }
            else if (mostNeededResource == cResourceGold)
            {
               statement = cAICommPromptToAllyRequestCoin;
            }
            
            for (int player = 1; player <= cNumberPlayers; player++)
            {
               if (kbIsPlayerAlly(player) == false || player == cMyID)
               {
                  continue;
               }
               if (kbIsPlayerHuman(player) == true)
               {
                  // Don't request tribute too often from human players.
                  if ((time - lastHumanTributeRequestTime) <= 5 * 60 * 1000 ||
                     (time - gLastTribSentTime) <= 2 * 60 * 1000)
                  {
                     continue;
                  }
                  lastHumanTributeRequestTime = time;
               }
               else
               {
                  if ((time - lastComputerTributeRequestTime) <= 2 * 60 * 1000)
                  {
                     continue;
                  }
                  lastComputerTributeRequestTime = time;
               }
               
               sendStatement(player, statement);
            }
         }
      }
   }
   
   if (kbUnitCount(cMyID, gMarketUnit, cUnitStateAlive) > 0)
   {
      // Actively buy and sell resources when we have no other way to get these resources.
      static float lastTotalGoldAmount = 0.0;
      static float lastTotalWoodAmount = 0.0;
      static float lastTotalFoodAmount = 0.0;
      float totalAmount = 0.0;
      
      if ((gMarketBuySellTypes & (1 << cMarketBuyFoodWithGold)) != 0 && aiResourceIsLocked(cResourceFood) == false)
      {
         totalAmount = kbTotalResourceGet(cResourceGold);
         // Percentage of gold to buy for food.
         if ((totalAmount - lastTotalGoldAmount) * xsArrayGetFloat(gMarketBuySellPercentages, cMarketBuyFoodWithGold) >=
            aiGetMarketBuyCost(cResourceFood))
         {
            aiBuyResourceOnMarket(cResourceFood);
            lastTotalGoldAmount = totalAmount;
            debugEconomy("Buying 100 food");
            goAgain = true;
         }
      }
      
      if (goAgain == false && (gMarketBuySellTypes & (1 << cMarketBuyWoodWithGold)) != 0 && aiResourceIsLocked(cResourceWood) == false)
      {
         totalAmount = kbTotalResourceGet(cResourceGold);
         // Percentage of gold to buy for wood.
         if ((totalAmount - lastTotalGoldAmount) * xsArrayGetFloat(gMarketBuySellPercentages, cMarketBuyWoodWithGold) >=
            aiGetMarketBuyCost(cResourceWood))
         {
            aiBuyResourceOnMarket(cResourceWood);
            lastTotalGoldAmount = totalAmount;
            debugEconomy("Buying 100 wood");
            goAgain = true;
         }
      }
      
      if (goAgain == false && (gMarketBuySellTypes & (1 << cMarketSellFoodForGold)) != 0 && aiResourceIsLocked(cResourceGold) == false)
      {
         totalAmount = kbTotalResourceGet(cResourceFood);
         // Percentage of wood to sell for gold.
         if ((totalAmount - lastTotalFoodAmount) * xsArrayGetFloat(gMarketBuySellPercentages, cMarketSellFoodForGold) >=
            (10000.0 / aiGetMarketSellCost(cResourceFood)))
         {
            aiSellResourceOnMarket(cResourceFood);
            lastTotalFoodAmount = totalAmount;
            debugEconomy("Selling 100 food");
            goAgain = true;
         }
      }
      
      if (goAgain == false && (gMarketBuySellTypes & (1 << cMarketSellWoodForGold)) != 0 && aiResourceIsLocked(cResourceGold) == false)
      {
         totalAmount = kbTotalResourceGet(cResourceWood);
         // Percentage of wood to sell for gold.
         if ((totalAmount - lastTotalWoodAmount) * xsArrayGetFloat(gMarketBuySellPercentages, cMarketSellWoodForGold) >=
            (10000.0 / aiGetMarketSellCost(cResourceWood)))
         {
            aiSellResourceOnMarket(cResourceWood);
            lastTotalWoodAmount = totalAmount;
            debugEconomy("Selling 100 wood");
            goAgain = true;
         }
      }
      
      // Normal imbalance rules apply.
      if ((goAgain == false) && (aiResourceIsLocked(cResourceGold) == false))
      {
         if (xsArrayGetFloat(gResourceNeeds, cResourceFood) < -1000.0 && xsArrayGetFloat(gResourceNeeds, cResourceGold) > 100.0 &&
            aiResourceIsLocked(cResourceFood) == false)
         {
            aiSellResourceOnMarket(cResourceFood);
            xsArraySetFloat(gResourceNeeds, cResourceFood, xsArrayGetFloat(gResourceNeeds, cResourceFood) + 100.0);
            xsArraySetFloat(gResourceNeeds, cResourceGold, xsArrayGetFloat(gResourceNeeds, cResourceGold) -
               aiGetMarketSellCost(cResourceFood));
            debugEconomy("Selling 100 food");
            goAgain = true;
         }
         if (xsArrayGetFloat(gResourceNeeds, cResourceWood) < -1000.0 && xsArrayGetFloat(gResourceNeeds, cResourceGold) > 100.0 &&
            aiResourceIsLocked(cResourceWood) == false)
         {
            aiSellResourceOnMarket(cResourceWood);
            xsArraySetFloat(gResourceNeeds, cResourceWood, xsArrayGetFloat(gResourceNeeds, cResourceWood) + 100.0);
            xsArraySetFloat(gResourceNeeds, cResourceGold, xsArrayGetFloat(gResourceNeeds, cResourceGold) -
               aiGetMarketSellCost(cResourceWood));
            debugEconomy("Selling 100 wood");
            goAgain = true;
         }
         
         if (xsArrayGetFloat(gResourceNeeds, cResourceGold) < -1000.0)
         {
            if (xsArrayGetFloat(gResourceNeeds, cResourceFood) > 100.0 && aiResourceIsLocked(cResourceFood) == false)
            {
               aiBuyResourceOnMarket(cResourceFood);
               xsArraySetFloat(gResourceNeeds, cResourceGold, xsArrayGetFloat(gResourceNeeds, cResourceGold) + 100.0);
               xsArraySetFloat(gResourceNeeds,cResourceFood, xsArrayGetFloat(gResourceNeeds, cResourceFood) -
                  aiGetMarketBuyCost(cResourceFood));
               debugEconomy("Buying 100 food");
               goAgain = true;
            }
            else if (xsArrayGetFloat(gResourceNeeds, cResourceWood) > 100.0 && aiResourceIsLocked(cResourceWood) == false)
            {
               aiBuyResourceOnMarket(cResourceWood);
               xsArraySetFloat(gResourceNeeds, cResourceGold, xsArrayGetFloat(gResourceNeeds, cResourceGold) + 100.0);
               xsArraySetFloat(gResourceNeeds, cResourceWood, xsArrayGetFloat(gResourceNeeds, cResourceWood) -
                  aiGetMarketBuyCost(cResourceWood));
               debugEconomy("Buying 100 wood");
               goAgain = true;
            }
         }
      }
   }
   
   if ((goAgain == true) && (fastMode == false))
   {
      // We need to set fast mode.
      xsSetRuleMinIntervalSelf(1);
      debugEconomy("Going to fast mode");
      fastMode = true;
   }
   if ((goAgain == false) && (fastMode == true))
   {
      // We need to slow down.
      xsSetRuleMinIntervalSelf(10);
      debugEconomy("Resource manager going to slow mode");
      fastMode = false;
   }
}

//==============================================================================
// rule startFishing
//==============================================================================
rule startFishing
inactive
minInterval 15
{
   if (cvOkToFish == false)
   {
      return;
   }
   debugEconomy("--- Running rule startFishing ---");

   static int fishQuery = -1;
   int fishID = -1;
   int fishAreaGroup = -1;
   int navyVecAreaGroup = kbAreaGroupGetIDByPosition(gNavyVec);
   
   if (fishQuery < 0) // First Run.
   {
      fishQuery = kbUnitQueryCreate("fish query");
      kbUnitQuerySetPlayerID(fishQuery, 0);
      kbUnitQuerySetUnitType(fishQuery, cUnitTypeAbstractFish);
      kbUnitQuerySetState(fishQuery, cUnitStateAlive);
      kbUnitQuerySetPosition(fishQuery, gNavyVec);
      kbUnitQuerySetMaximumDistance(fishQuery, 100.0);
      kbUnitQuerySetAscendingSort(fishQuery, true);
   }
   kbUnitQueryResetResults(fishQuery);
   
   if (kbUnitQueryExecute(fishQuery) > 0)
   {
      fishID = kbUnitQueryGetResult(fishQuery, 0); // Get the nearest fish to the gNavyVec.
   }
   if (fishID >= 0)
   {
      fishAreaGroup = kbAreaGroupGetIDByPosition(kbUnitGetPosition(fishID));
   }
   if ((fishID >= 0) && (fishAreaGroup == navyVecAreaGroup))
   {
      debugEconomy("Found fish with ID: " + fishID + " at position: " + kbUnitGetPosition(fishID));
   }
   else
   {
      debugEconomy("No fish found near " + gNavyVec + ", don't start fishing yet");
      return; // No fish near enough, keep looking.
   }
   
   debugEconomy("Creating maintain plan for fishing boats");
   // We make a plan to maintain 0 fishing boats, fishManager actually decides when we really start fishing.
   gFishingBoatMaintainPlan = createSimpleMaintainPlan(gFishingUnit, 0, true, kbBaseGetMainID(cMyID), 1);
   
   xsEnableRule("fishManager");
   xsDisableRule("startFishing");
}

//==============================================================================
// fishManager
// Updates fishing boat maintain plan.
//==============================================================================
rule fishManager
inactive
minInterval 30
{
   if (cvOkToFish == false)
   {
      return;
   }
   debugEconomy("--- Running rule fishManager ---");

   if (gTimeToFish == false)
   {
      // Don't fish until age2 transition.
      if (kbGetAge() < cAge2 && agingUp() == false)
      {
         return;
      }
      static int timeToFish = -1;
      if (timeToFish == -1)
      {
         if (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000)
         {
            debugEconomy("A longer treaty is active, start instantly fishing.");
            timeToFish = 0;
         }
         else if (btRushBoom < 0.0 && aiRandInt(5) <= 1)
         {
            debugEconomy("We're boom orientated and rolled correctly, start instantly fishing.");
            timeToFish = 0;
         }
         else
         {
            // Default is 5 minutes before we start fishing. If we're rushing it's 10 minutes, if we're booming it's instant!
            timeToFish = 300 + (300 * btRushBoom);
            timeToFish *= 1000;
         }
      }
      if (xsGetTime() < timeToFish)
      {
         debugEconomy("We will start fishing at: " + turnNumberIntoTimeDisplay(timeToFish) + ".");
         return;
      }
      else
      {
         debugEconomy("We will start fishing now!");
         gTimeToFish = true;
      }
   }
   
   int fishingBoatQuery = createSimpleUnitQuery(gFishingUnit, cMyID, cUnitStateAlive);
   kbUnitQuerySetActionType(fishingBoatQuery, cActionTypeIdle);
   int numberFound = kbUnitQueryExecute(fishingBoatQuery);
   
   static int idleIterationCount = 0;
   if (numberFound > 1) // We have idle boats indicating we don't know what to use them for so don't train more.
   {
      idleIterationCount++;
      debugEconomy("We've had idle Fishing Ships for count: " + idleIterationCount + ".");
      if (idleIterationCount >= 6)
      {
         debugEconomy("We have had idle Fishing Boats for too long, delete them.");
         for (int i = 0; i < numberFound; i++)
         {
            aiTaskUnitDelete(kbUnitQueryGetResult(fishingBoatQuery, i));
         }
         idleIterationCount = 0;
      }
      aiPlanSetVariableInt(gFishingBoatMaintainPlan, cTrainPlanNumberToMaintain, 0, 0);
      return;
   }
   else
   {
      idleIterationCount = 0;
   }
   
   if (kbUnitCount(cMyID, gDockUnit, cUnitStateAlive) < 1)
   {
      aiPlanSetVariableInt(gFishingBoatMaintainPlan, cTrainPlanNumberToMaintain, 0, 0);
      return;
   }
   
   static float maxDistance = 80.0;
   const int cMaxFishingBoats = 30;
   int numberFishingBoats = kbUnitCount(cMyID, gFishingUnit, cUnitStateABQ);
   int numberFoodFishingBoats = kbGetAmountValidResourcesByLocation(gNavyVec,
      cResourceFood, cAIResourceSubTypeFish, maxDistance) / 400.0;
   int numberGoldFishingBoats = getUnitCountByLocation(cUnitTypeAbstractWhale, 0, cUnitStateAny, gNavyVec, maxDistance) * 4;
   
   if ((numberFishingBoats > numberFoodFishingBoats) || (numberFishingBoats > numberGoldFishingBoats))
   {
      maxDistance = maxDistance + 30.0;
      return;
   }
   
   if (numberFishingBoats < numberFoodFishingBoats)
   {
      numberFishingBoats = numberFoodFishingBoats;
   }
   if (numberFishingBoats < numberGoldFishingBoats)
   {
      numberFishingBoats = numberGoldFishingBoats;
   }
   if (numberFishingBoats > cMaxFishingBoats)
   {
      numberFishingBoats = cMaxFishingBoats;
   }
   
   if ((gStartOnDifferentIslands == true) && (numberFishingBoats < 1))
   {
      numberFishingBoats = 1; // Train at least 1 Fishing Boat on these maps to explore.
   }
   if (cvMaxFishingPop >= 0)
   {
      numberFishingBoats = cvMaxFishingPop;
   }

   aiPlanSetVariableInt(gFishingBoatMaintainPlan, cTrainPlanNumberToMaintain, 0, numberFishingBoats);
   aiPlanSetDesiredResourcePriority(gFishingBoatMaintainPlan, 70);
}

//==============================================================================
// addMillBuildPlan
//==============================================================================
void addMillBuildPlan()
{
   int numberToBuild = 1;
   
   if (gFarmUnit == cUnitTypedeField)
   {
      numberToBuild = 4;
   }
   
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gFarmUnit, true) >= 0)
   {
      return;
   }
   
   // Also need to check queued plans.
   if (numberToBuild > 1 && aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gFarmUnit, false) >= 0)
   {
      return;
   }
   
   if (gFarmFoodTactic >= 0)
   {
      // We have enough Rice Paddies / Fields.
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
         (kbUnitCount(cMyID, gFarmUnit, cUnitStateABQ) - 1) * cMaxSettlersPerFarm)
      {
         return;
      }
   }
   else
   {
      // We have enough Mills.
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
         kbUnitCount(cMyID, gFarmUnit, cUnitStateABQ) * cMaxSettlersPerFarm)
      {
         return;
      }
   }
   
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      return;
   }
   
   createSimpleBuildPlan(gFarmUnit, numberToBuild, 70, true, cEconomyEscrowID, mainBaseID, 1);
}

//==============================================================================
// addFarmFolwark
//==============================================================================
void addFarmFolwark()
{
   int folwarkID = getUnit(cUnitTypedeFolwark);
   if (folwarkID == -1)
   {
      debugEconomy("We currently have no Folwark alive, can't transform it into a farming variant either.");
      return;
   }
   debugEconomy("We will try and transform Folwark " + folwarkID + " into a farming variant.");
   int planID = createProtoUnitCommandResearchPlan(cProtoUnitCommanddeFolwarkUpgradeFarm, folwarkID);
   aiPlanSetVariableInt(planID, cResearchPlanTransformToPUID, 0, cUnitTypedeFolwarkFarm);
}

//==============================================================================
// removeFarmFolwark
//==============================================================================
void removeFarmFolwark()
{
   int planID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanProtoUnitCommandID, cProtoUnitCommanddeFolwarkUpgradeFarm);
   if (planID >= 0)
   {
      debugEconomy("Deleting Folwark to Farm plan with ID: " + planID + ".");
      aiPlanDestroy(planID);
   }
}

//==============================================================================
// addPlantationBuildPlan
//==============================================================================
void addPlantationBuildPlan()
{
   int numberToBuild = 1;
   
   if (gPlantationUnit == cUnitTypedeField)
   {
      numberToBuild = 4;
   }
   
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gPlantationUnit, true) >= 0)
   {
      return;
   }
   
   // Also need to check queued plans.
   if (numberToBuild > 1 && aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gPlantationUnit, false) >= 0)
   {
      return;
   }
   
   if (gFarmGoldTactic >= 0)
   {
      // We have enough Rice Paddies.
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
         (kbUnitCount(cMyID, gPlantationUnit, cUnitStateABQ) - 1) * cMaxSettlersPerPlantation)
      {
         return;
      }
   }
   else
   {
      // We have enough Plantations.
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
         kbUnitCount(cMyID, gPlantationUnit, cUnitStateABQ) * cMaxSettlersPerPlantation)
      {
         return;
      }
   }
   
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      return;
   }
   createSimpleBuildPlan(gPlantationUnit, numberToBuild, 70, true, cEconomyEscrowID, mainBaseID, 1);
}

//==============================================================================
// addWoodBuildingBuildPlan
//==============================================================================
void addWoodBuildingBuildPlan(void)
{
   int numberToBuild = 1;

   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gWoodUnit, true) >= 0)
   {
      return;
   }

   // Also need to check queued plans.
   if (numberToBuild > 1 && aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gWoodUnit, false) >= 0)
   {
      return;
   }

   if (gFarmWoodTactic >= 0)
   {
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
         (kbUnitCount(cMyID, gWoodUnit, cUnitStateABQ) - 1) * cMaxSettlersPerWoodBuilding)
      {
         return;
      }
   }
   else
   {
      if (kbUnitCount(cMyID, gEconUnit, cUnitStateABQ) <
          kbUnitCount(cMyID, gWoodUnit, cUnitStateABQ) * cMaxSettlersPerWoodBuilding)
      {
         return;
      }
   }

   createSimpleBuildPlan(gWoodUnit, numberToBuild, 70, true, cEconomyEscrowID, kbBaseGetMainID(cMyID), 1);
}

//==============================================================================
// addTribalMarketplaceBuildPlan
//==============================================================================
void addTribalMarketplaceBuildPlan()
{
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, cUnitTypedeFurTrade) >= 0)
   {
      return;
   }
   
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID == -1)
   {
      return;
   }
   int buildPlanID = createSimpleBuildPlan(cUnitTypedeFurTrade, 1, 70, true, cEconomyEscrowID, mainBaseID, 1);
   aiPlanSetDesiredResourcePriority(buildPlanID, 60); // above average but below villager production.
}

//==============================================================================
// removeMillBuildPlan
//==============================================================================
void removeMillBuildPlan()
{
   int numberToBuild = 1;
   
   if (gFarmUnit == cUnitTypedeField)
   {
      numberToBuild = 4;
   }
   
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gFarmUnit) >= 0)
   {
      return;
   }
   
   int planID = -1;
   int numPlans = 0;
   
   if (numberToBuild == 1)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gFarmUnit);
      if (planID >= 0 && aiPlanGetState(planID) != cPlanStateBuild)
      {
         aiPlanDestroy(planID);
      }
   }
   else
   {
      numPlans = aiPlanGetActiveCount();
      for (i = 0; < numPlans)
      {
         planID = aiPlanGetIDByActiveIndex(i);
         if (aiPlanGetType(planID) != cPlanBuild || aiPlanGetState(planID) == cPlanStateBuild)
         {
            continue;
         }
         if (aiPlanGetVariableInt(planID, cBuildPlanBuildingTypeID, 0) != gFarmUnit)
         {
            continue;
         }
         aiPlanDestroy(planID);
      }
   }
}

//==============================================================================
// removePlantationBuildPlan
//==============================================================================
void removePlantationBuildPlan()
{
   int numberToBuild = 1;
   
   if (gPlantationUnit == cUnitTypedeField)
   {
      numberToBuild = 4;
   }
   
   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gPlantationUnit) >= 0)
   {
      return;
   }
   
   int planID = -1;
   int numPlans = 0;
   
   if (numberToBuild == 1)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gPlantationUnit);
      if (planID >= 0 && aiPlanGetState(planID) != cPlanStateBuild)
      {
         aiPlanDestroy(planID);
      }
   }
   else
   {
      numPlans = aiPlanGetActiveCount();
      for (i = 0; < numPlans)
      {
         planID = aiPlanGetIDByActiveIndex(i);
         if (aiPlanGetType(planID) != cPlanBuild || aiPlanGetState(planID) == cPlanStateBuild)
         {
            continue;
         }
         if (aiPlanGetVariableInt(planID, cBuildPlanBuildingTypeID, 0) != gPlantationUnit)
         {
            continue;
         }
         aiPlanDestroy(planID);
      }
   }
}

//==============================================================================
// removeWoodBuildingBuildPlan
//==============================================================================
void removeWoodBuildingBuildPlan(void)
{
   int numberToBuild = 1;

   if (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gWoodUnit) >= 0)
   {
      return;
   }

   int planID = -1;
   int numPlans = 0;

   if (numberToBuild == 1)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gWoodUnit);
      if (planID >= 0 && aiPlanGetState(planID) != cPlanStateBuild)
      {
         aiPlanDestroy(planID);
      }
   }
   else
   {
      numPlans = aiPlanGetActiveCount();
      for (i = 0; < numPlans)
      {
         planID = aiPlanGetIDByActiveIndex(i);
         if (aiPlanGetType(planID) != cPlanBuild || aiPlanGetState(planID) == cPlanStateBuild)
         {
            continue;
         }
         if (aiPlanGetVariableInt(planID, cBuildPlanBuildingTypeID, 0) != gWoodUnit)
         {
            continue;
         }
         aiPlanDestroy(planID);
      }
   }
}

//==============================================================================
// updateFoodBreakdown
//==============================================================================
void updateFoodBreakdown()
{
   if (cvOkToGatherFood == false)
   {
      gGatherPlanNumHuntPlans = 0;
      gGatherPlanNumBerryPlans = 0;
      gGatherPlanNumMillPlans = 0;
      gGatherPlanNumFishPlans = 0;
      return;
   }
   
   // Return when we run out of attempts.
   // We still need to update when there are idle villagers to assign them to new gather plans.
   int attempts = xsArrayGetInt(gAdjustBreakdownAttempts, cResourceFood);
   if (attempts <= 0)
   {
      if (getNumberIdleVillagers(true) < 3)
      {
         return;
      }
   }
   else
   {
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceFood, attempts - 1);
   }
   
   int numberMills = 0;
   
   if (gFarmFoodTactic >= 0)
   {
      // We only make sure the tactic is correct for fully built farms.
      numberMills = kbUnitCount(cMyID, gFarmUnit, cUnitStateBuilding) +
         getUnitCountByTactic(gFarmUnit, cMyID, cUnitStateAlive, gFarmFoodTactic);
   }
   else
   {
      numberMills = kbUnitCount(cMyID, gFarmUnit, cUnitStateABQ);
   }
   
   // Get an estimate for the number of food gatherers.
   // Figure out how many mill plans that should be, and how many villagers will be farming.
   // Look at how many hunt plans we'd have, and see if that's a reasonable number.
   
   int numFarmGatherers = getNumberPlanGatherers(cResourceFood, cAIResourceSubTypeFarm);
   int numHuntBerryGatherers = getNumberPlanGatherers(cResourceFood, cAIResourceSubTypeHunt) +
      getNumberPlanGatherers(cResourceFood, cAIResourceSubTypeEasy);
   float foodPercentage = aiGetResourcePercentage(cResourceFood);
   float actualFoodPercentage = aiGetActualResourcePercentage(cResourceFood);
   // Can we max out the farms?
   if ((foodPercentage > 0.0 || actualFoodPercentage > 0.0 || xsArrayGetFloat(gRawResourcePercentages, cResourceFood) > 0.0) &&
      (numFarmGatherers >= (numberMills * cMaxSettlersPerFarm) ||
      (numFarmGatherers >= (numberMills * cMaxSettlersPerFarm - 3) && numHuntBerryGatherers > 0)))
   {
      if (gTimeToFarm == true)
      {
         // If we don't have enough mills, and we need to farm, and we're not building one, build one.
         if (cMyCiv == cCivDEPolish)
         {
            addFarmFolwark();
         }
         else
         {
            addMillBuildPlan();
         }
      }
   }
   else
   {
      // We can't fill the farms.
      if (foodPercentage == 0.0)
      {
         if (cMyCiv == cCivDEPolish)
         {
            removeFarmFolwark();
         }
         else
         {
            removeMillBuildPlan();
         }
      }
   }
   
   // Anything greater than 0 means we allow gatherers on the associated resource breakdown.
   gGatherPlanNumHuntPlans = 1;
   gGatherPlanNumBerryPlans = 1;
   gGatherPlanNumMillPlans = 1;
   if (kbUnitCount(cMyID, cUnitTypeAbstractFishingBoat, cUnitStateABQ) > 0 && cvOkToFish == true)
   {
      gGatherPlanNumFishPlans = 1;
   }
   else
   {
      gGatherPlanNumFishPlans = 0;
   }
}

//==============================================================================
// updateWoodBreakdown
//==============================================================================
void updateWoodBreakdown()
{
   if (cvOkToGatherWood == false)
   {
      gGatherPlanNumWoodPlans = 0;
      gGatherPlanNumWoodBuildingPlans = 0;
      return;
   }

   // Don't create resource breakdowns for invalid bases.
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID < 0)
   {
      return;
   }

   // Return when we run out of attempts.
   // We still need to update when there are idle villagers to assign them to new gather plans.
   int attempts = xsArrayGetInt(gAdjustBreakdownAttempts, cResourceWood);
   if (attempts <= 0)
   {
      if (getNumberIdleVillagers(false) < 3)
      {
         return;
      }
   }
   else
   {
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceWood, attempts - 1);
   }

   int numberWoodBuildings = 0;
   int numWoodGatherers = aiGetNumberDesiredGatherers(cResourceWood);
   int numWoodBuildingGatherers = getNumberPlanGatherers(cResourceWood, cAIResourceSubTypeFarm);
   int numTreeGatherers = getNumberPlanGatherers(cResourceWood, cAIResourceSubTypeEasy);
   // We didn't supply enough plans to get the desired resource percentage.
   float woodPercentage = aiGetResourcePercentage(cResourceWood);
   float actualWoodPercentage = aiGetActualResourcePercentage(cResourceWood);

   if (gFarmWoodTactic >= 0)
   {
      // We only make sure the tactic is correct for fully built farms.
      numberWoodBuildings = kbUnitCount(cMyID, gWoodUnit, cUnitStateBuilding) +
                     getUnitCountByTactic(gWoodUnit, cMyID, cUnitStateAlive, gFarmWoodTactic);
   }
   else
   {
      numberWoodBuildings = kbUnitCount(cMyID, gWoodUnit, cUnitStateABQ);
   }

   if ((woodPercentage > 0.0 || actualWoodPercentage > 0.0 || xsArrayGetFloat(gRawResourcePercentages, cResourceWood) > 0.0) &&
       (numWoodBuildingGatherers >= (numberWoodBuildings * cMaxSettlersPerWoodBuilding) ||
        (numWoodBuildingGatherers >= (numberWoodBuildings * cMaxSettlersPerWoodBuilding - 3) &&
         numTreeGatherers > 0))) // Can we max out the farms?
   {
      if (gTimeForWoodBuildings == true)
      {
         addWoodBuildingBuildPlan(); // If we don't have enough plantations, and we need to farm, and we're not building
                                   // one, build one.
      }
   }
   else
   { // We can't fill the Estates.
      if (woodPercentage == 0.0)
      {
         removeWoodBuildingBuildPlan();
      }
   }

   // Anything greater than 0 means we allow gatherers on the associated resource breakdown.
   gGatherPlanNumWoodPlans = 1;
   gGatherPlanNumWoodBuildingPlans = 1;
}

//==============================================================================
// updateGoldBreakdown
//==============================================================================
void updateGoldBreakdown()
{
   if (cvOkToGatherGold == false)
   {
      gGatherPlanNumMinePlans = 0;
      gGatherPlanNumEstatePlans = 0;
      gGatherPlanNumWhalePlans = 0;
      return;
   }
   
   // Don't create resource breakdowns for invalid bases.
   int mainBaseID = kbBaseGetMainID(cMyID);
   if (mainBaseID < 0)
   {
      return;
   }
   
   // Return when we run out of attempts.
   // We still need to update when there are idle villagers to assign them to new gather plans.
   int attempts = xsArrayGetInt(gAdjustBreakdownAttempts, cResourceGold);
   if (attempts <= 0)
   {
      if (getNumberIdleVillagers(false) < 3)
      {
         return;
      }
   }
   else
   {
      xsArraySetInt(gAdjustBreakdownAttempts, cResourceGold, attempts - 1);
   }
   
   int numberPlants = 0;
   int numGoldGatherers = aiGetNumberDesiredGatherers(cResourceGold);
   int numPlantGatherers = getNumberPlanGatherers(cResourceGold, cAIResourceSubTypeFarm);
   int numMineGatherers = getNumberPlanGatherers(cResourceGold, cAIResourceSubTypeEasy);
   // We didn't supply enough plans to get the desired resource percentage.
   float goldPercentage = aiGetResourcePercentage(cResourceGold);
   float actualGoldPercentage = aiGetActualResourcePercentage(cResourceGold);
   
   if (gFarmGoldTactic >= 0)
   {
      // We only make sure the tactic is correct for fully built farms.
      numberPlants = kbUnitCount(cMyID, gPlantationUnit, cUnitStateBuilding) +
         getUnitCountByTactic(gPlantationUnit, cMyID, cUnitStateAlive, gFarmGoldTactic);
   }
   else
   {
      numberPlants = kbUnitCount(cMyID, gPlantationUnit, cUnitStateABQ);
   }
   
   if ((goldPercentage > 0.0 || actualGoldPercentage > 0.0 || xsArrayGetFloat(gRawResourcePercentages, cResourceGold) > 0.0) &&
      (numPlantGatherers >= (numberPlants * cMaxSettlersPerPlantation) ||
      (numPlantGatherers >= (numberPlants * cMaxSettlersPerPlantation - 3) &&
      numMineGatherers > 0))) // Can we max out the farms?
   {
      if (gTimeForPlantations == true)
      {
         addPlantationBuildPlan(); // If we don't have enough plantations, and we need to farm, and we're not building
                                   // one, build one.
      }
   }
   else
   { // We can't fill the Estates.
      if (goldPercentage == 0.0)
      {
         removePlantationBuildPlan();
      }
   }
   
   if ((cMyCiv == cCivXPIroquois) || (cMyCiv == cCivXPSioux) || (cMyCiv == cCivInuitsMain) || (cMyCiv == cCivCharrua) || (cMyCiv == cCivCalusa))
   {
      int numTribalMarketplace = kbUnitCount(cMyID, cUnitTypedeFurTrade, cUnitStateABQ);
      const int cMaxSettlersPerTribalMarketplace = 10;
      if ((goldPercentage > 0.0 || actualGoldPercentage > 0.0 || xsArrayGetFloat(gRawResourcePercentages, cResourceGold) > 0.0) &&
         (numTribalMarketplace == 0 || numMineGatherers >= (numTribalMarketplace * cMaxSettlersPerTribalMarketplace - 5)))
      {
         addTribalMarketplaceBuildPlan();
      }
   }
   
   // Anything greater than 0 means we allow gatherers on the associated resource breakdown.
   gGatherPlanNumMinePlans = 1;
   gGatherPlanNumEstatePlans = 1;
   if (kbUnitCount(cMyID, cUnitTypeAbstractFishingBoat, cUnitStateABQ) > 0)
   {
      gGatherPlanNumWhalePlans = 1;
   }
   else
   {
      gGatherPlanNumWhalePlans = 0;
   }
}

//==============================================================================
// updateResourceBreakdowns
//==============================================================================
rule updateResourceBreakdowns
inactive
group tcComplete
minInterval 29
{
   static int executionCount = 0;
   int mainBaseID = kbBaseGetMainID(cMyID);
   
   switch (executionCount)
   {
      case 0:
      {
         updateFoodBreakdown();
         xsSetRuleMinIntervalSelf(1);
         break;
      }
      case 1:
      {
         updateWoodBreakdown();
         break;
      }
      case 2:
      {
         updateGoldBreakdown();
         xsSetRuleMinIntervalSelf(29);
         
         // Update resource breakdowns in one go to reduce chance villagers move around in a short timespan.
         if (mainBaseID >= 0)
         {
            // Food.
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeEasy, gGatherPlanNumBerryPlans,
               gGatherPlanPriorityBerry, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeHunt, gGatherPlanNumHuntPlans,
               gGatherPlanPriorityHunt, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeFarm, gGatherPlanNumMillPlans,
               gGatherPlanPriorityMill, 1.0, mainBaseID, 999.0);
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeFish, gGatherPlanNumFishPlans,
               gGatherPlanPriorityFish, 1.0, mainBaseID, 999.0);
            
            // Wood.
            aiSetResourceBreakdown(cResourceWood, cAIResourceSubTypeEasy, gGatherPlanNumWoodPlans,
               gGatherPlanPriorityWood, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceWood, cAIResourceSubTypeFarm, gGatherPlanNumWoodBuildingPlans,
               gGatherPlanPriorityWoodBuilding, 1.0, mainBaseID, 999.0);
            
            // Gold.
            aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeEasy, gGatherPlanNumMinePlans,
               gGatherPlanPriorityMine, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeFarm, gGatherPlanNumEstatePlans,
               gGatherPlanPriorityEstate, 1.0, mainBaseID, 999.0);
            aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeFish, gGatherPlanNumWhalePlans,
               gGatherPlanPriorityWhale, 1.0, mainBaseID, 999.0);
         }
         break;
      }
   }
   
   executionCount = (executionCount + 1) % 3;
}

//==============================================================================
// initResourceBreakdowns
//==============================================================================
void initResourceBreakdowns()
{
   // Set initial gatherer percentages.
   aiSetResourcePercentage(cResourceFood, false, 1.0);
   aiSetResourcePercentage(cResourceWood, false, 0.0);
   aiSetResourcePercentage(cResourceGold, false, 0.0);
   
   if (cMyCiv == cCivDutch)
   {
      aiSetResourcePercentage(cResourceFood, false, 0.0);
      aiSetResourcePercentage(cResourceGold, false, 1.0);
   }
   else if (cMyCiv == cCivIndians)
   {
      aiSetResourcePercentage(cResourceFood, false, 0.0);
      aiSetResourcePercentage(cResourceWood, false, 1.0);
   }
   
   // Set up the initial resource breakdowns.
   int mainBaseID = kbBaseGetMainID(cMyID);
   bool hasFishingBoats = kbUnitCount(cMyID, cUnitTypeAbstractFishingBoat, cUnitStateAlive) > 0;
   
   if (mainBaseID >= 0) // Don't bother if we don't have a main base
   {
      if (cvOkToGatherFood == true)
      {
         if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
         {
            // All on easy hunting food at start
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeEasy, 0, 49, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeHunt, 1, 49, 1.0, mainBaseID);
         }
         else
         {
            // All on easy food at start
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeEasy, 1, 49, 1.0, mainBaseID);
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeHunt, 0, 49, 1.0, mainBaseID);
         }
         aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeHerdable, 0, 24, 0.0, mainBaseID);
         aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeHuntAggressive, 0, 49, 0.0, mainBaseID);
         if (hasFishingBoats == true)
         {
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeFish, 1, 49, 0.0, mainBaseID);
         }
         else
         {
            aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeFish, 0, 49, 0.0, mainBaseID);
         }
         aiSetResourceBreakdown(cResourceFood, cAIResourceSubTypeFarm, 0, 51, 0.0, mainBaseID);
      }
      if (cvOkToGatherWood == true)
      {
         aiSetResourceBreakdown(cResourceWood, cAIResourceSubTypeEasy, 1, 50, 1.0, mainBaseID);
      }
      if (cvOkToGatherGold == true)
      {
         aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeEasy, 1, 55, 1.0, mainBaseID);
         if (hasFishingBoats == true)
         {
            aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeFish, 1, 49, 0.0, mainBaseID);
         }
         else
         {
            aiSetResourceBreakdown(cResourceGold, cAIResourceSubTypeFish, 0, 49, 0.0, mainBaseID);
         }
      }
   }
   
   // Create a crate gather plan fast so we can deal with the initial crates.
   if (civIsAfrican() == false)
   {
      crateMonitor();
   }
}

//==============================================================================
// initResourceBreakdownsDelay
// Delay resource breakdowns until Cherry Orchard is built.
//==============================================================================
rule initResourceBreakdownsDelay
inactive
highFrequency
{
   if (kbUnitCount(cMyID, cUnitTypeypBerryBuilding, cUnitStateAlive) < 1)
   {
      return;
   }
   initResourceBreakdowns();
   xsDisableRule("initResourceBreakdownsDelay");
}

//==============================================================================
// earlySlaughterMonitor
//==============================================================================
rule earlySlaughterMonitor
inactive
highFrequency
{
   if (cvOkToGatherFood == false)
   {
      return;
   }
   
   static int cattleID = -1;
   if (cattleID < 0)
   {
      vector loc = kbUnitGetPosition(getUnit(cUnitTypeAgeUpBuilding, cMyID, cUnitStateABQ));
      if (loc != cInvalidVector)
      {
         cattleID = getUnitByLocation(cUnitTypedeAutoSangaCattle, cPlayerRelationAny, cUnitStateAny, loc, 10.0);
         if (cattleID < 0)
         {
            cattleID = getUnitByLocation(cUnitTypedeAutoZebuCattle, cPlayerRelationAny, cUnitStateAny, loc, 10.0);
         }
         if (cattleID < 0)
         {
            debugEconomy("Couldn't find the starting cattle at all!");
            xsDisableRule("earlySlaughterMonitor");
            return;
         }
      }
      else
      {
         return;
      }
   }
   
   static int planID = -1;
   if (planID < 0)
   {
      planID = aiPlanCreate("Early cattle slaughter plan", cPlanReserve);
      aiPlanAddUnitType(planID, gEconUnit, 5, 5, 5);
      aiPlanSetDesiredPriority(planID, 95);
      aiPlanSetActive(planID);
      int queryID = createSimpleUnitQuery(gEconUnit);
      int numVills = kbUnitQueryExecute(queryID);
      for (iVillager = 0; iVillager < numVills && iVillager < 5; iVillager++)
      {
         aiPlanAddUnit(planID, kbUnitQueryGetResult(queryID, iVillager));
      }
   }
   
   if (kbUnitGetResourceAmount(cattleID, cResourceFood) < 1.0)
   {
      // We need to make sure the unitAI doesn't start killing the other cattle too, force a cancelling of the gather action.
      loc = kbUnitGetPosition(getUnit(cUnitTypeAgeUpBuilding, cMyID, cUnitStateABQ));
      for (i = 0; < aiPlanGetNumberUnits(planID))
      {
         int workerUnitID = aiPlanGetUnitByIndex(planID, i);
         aiTaskUnitMove(workerUnitID, loc);
      }
      aiPlanDestroy(planID);
      xsDisableRule("earlySlaughterMonitor");
   }
   else
   {
      // Don't spam commands, kbUnitGetTargetUnitID isn't so reliably apparently.
      static int lastCheckTime = 0;
      int time = xsGetTime();
      if (lastCheckTime == 0 || time > lastCheckTime + 3000)
      {
        lastCheckTime = time;
         for (i = 0; < aiPlanGetNumberUnits(planID))
         {
            workerUnitID = aiPlanGetUnitByIndex(planID, i);
            if (kbUnitGetTargetUnitID(workerUnitID) != cattleID)
            {
               aiTaskUnitWork(workerUnitID, cattleID);
            }
         }
      }
   }
}

//==============================================================================
// updateResources
//==============================================================================
void updateResources()
{
   int mainBaseID = kbBaseGetMainID(cMyID);
   float newMaxDistance = 0.0;
   static bool isBlacklistEnabled = false;
   
   if (mainBaseID < 0)
   {
      return;
   }

   float maxDistance = aiGetMaxGatherRangeOverride();
   if (maxDistance == -1.0)
   {
      maxDistance = kbBaseGetMaximumResourceDistance(cMyID, mainBaseID);
   }

   // When we are gathering natural resources over this distance, start farming.
   const float cFarmNaturalResourceDistance = 25.0;
   // Max distance to gather natural resources.
   const float cMaxNaturalResourceDistance = 45.0;
   int time = xsGetTime();
   int numberFarms = 0;
   int numberPlants = 0;
   int numberWoodBuildings = 0;
   
   if (time <= 5000)
   {
      return;
   }
   
   gResourceCanExceedMaxDistance = 0;
   
   ValidResourceInfo foodInfo = getValidResourceInfo(cResourceFood, maxDistance, gResourceSearchAllAreaGroups);
   ValidResourceInfo woodInfo = getValidResourceInfo(cResourceWood, maxDistance, gResourceSearchAllAreaGroups);
   ValidResourceInfo goldInfo = getValidResourceInfo(cResourceGold, maxDistance, gResourceSearchAllAreaGroups);
   
   debugEconomy("Per gatherer:   Food " + foodInfo.amountPerGatherer + ", Wood " + woodInfo.amountPerGatherer +
      ", Gold " + goldInfo.amountPerGatherer);
   debugEconomy("Estimated gatherers:   Food " + foodInfo.numEstimatedGatherers + ", Wood " +
      woodInfo.numEstimatedGatherers + ", Gold " + goldInfo.numEstimatedGatherers);
   debugEconomy("Resource Amount:   Food " + foodInfo.amount + ", Wood " + woodInfo.amount + ", Gold " + goldInfo.amount);
   
   gLowOnResources = false;
   gDepletedResources = 0;
   gMarketBuySellTypes = 0;
   
   if (time > 120000)
   {
      if ((foodInfo.amountPerGatherer < cMinResourcePerGatherer) ||
         (woodInfo.amountPerGatherer < cMinResourcePerGatherer) ||
         (goldInfo.amountPerGatherer < cMinResourcePerGatherer))
      {
         if (gResourceSearchAllAreaGroups == true)
         {
            gLowOnResources = true;
         }
         else if (gIslandMap == true)
         {
            // Starting from next time, considering resources on other islands.
            gResourceSearchAllAreaGroups = true;
            return;
         }
         
         // When we run out of resources, but have no farms to gather from, allow exceeding max resource distance.
         if (maxDistance >= cMaxNaturalResourceDistance)
         {
            if (foodInfo.amountPerGatherer < (cMinResourcePerGatherer / 2))
            {
               if (gTimeToFarm == true)
               {
                  // Avoid setting the depleted resources flag if we have any farm foundations.
                  // This will eventually turn off food gathering which can bug out the AI.
                  // The bit flag should only be set when we have absolutely no way to gather food.
                  numberFarms = kbUnitCount(cMyID, gFarmUnit, cUnitStateABQ);
               }
               if (numberFarms == 0)
               {
                  // Check for fishing.
                  if (gTimeToFish == false || kbUnitCount(0, cUnitTypeAbstractFish, cUnitStateAny) == 0)
                  {
                     gDepletedResources |= 1 << cResourceFood;
                  }
                  gResourceCanExceedMaxDistance |= cResourceCanExceedMaxDistanceFood;
               }
            }
            if (woodInfo.amountPerGatherer < (cMinResourcePerGatherer / 2))
            {
               if (gTimeForWoodBuildings == true)
               {
				      // Avoid setting the depleted resources flag if we have any farm foundations.
				      // This will eventually turn off food gathering which can bug out the AI.
                  // The bit flag should only be set when we have absolutely no way to gather food.
				  numberWoodBuildings = kbUnitCount(cMyID, gWoodUnit, cUnitStateABQ);
               }
            }
            if (goldInfo.amountPerGatherer < (cMinResourcePerGatherer / 2))
            {
               if (gTimeForPlantations == true)
               {
                  // Avoid setting the depleted resources flag if we have any estate foundations.
                  // This will eventually turn off gold gathering which can bug out the AI.
                  // The bit flag should only be set when we have absolutely no way to gather gold.
                  numberPlants = kbUnitCount(cMyID, gPlantationUnit, cUnitStateABQ);
               }
               if (numberPlants == 0)
               {
                  // Check for whaling.
                  if (gTimeToFish == false || kbUnitCount(0, cUnitTypeAbstractWhale, cUnitStateAny) == 0)
                  {
                     gDepletedResources |= 1 << cResourceGold;
                  }
                  gResourceCanExceedMaxDistance |= cResourceCanExceedMaxDistanceGold;
               }
            }
            
            if (gDepletedResources != 0 && (kbUnitCount(cMyID, gMarketUnit, cUnitStateAlive) > 0))
            {
               // Determine which resources to buy/sell.
               if ((gDepletedResources & (1 << cResourceFood)) != 0 && (gDepletedResources & (1 << cResourceGold)) == 0 &&
                  xsArrayGetFloat(gResourceNeeds, cResourceFood) > 0.0)
               {  // Buy 100 food with gold.
                     gMarketBuySellTypes |= 1 << cMarketBuyFoodWithGold;
                  debugEconomy("***** We are out of food, enable selling gold for food");
               }
               
               if ((gDepletedResources & (1 << cResourceWood)) != 0 && (gDepletedResources & (1 << cResourceGold)) == 0 &&
                  xsArrayGetFloat(gResourceNeeds, cResourceWood) > 0.0)
               {  // Buy 100 wood with gold.
                     gMarketBuySellTypes |= 1 << cMarketBuyWoodWithGold;
                  debugEconomy("***** We are out of wood, enable selling gold for wood");
               }
               
               if ((gDepletedResources & (1 << cResourceGold)) != 0 && xsArrayGetFloat(gResourceNeeds, cResourceGold) > 0.0)
               {
                  // Decide whether to sell food or wood for gold.
                  float foodSellValue = 0.0;
                  float woodSellValue = 0.0;
                  
                  if ((gDepletedResources & (1 << cResourceFood)) == 0)
                  {
                     // TODO: what about fishing?
                     foodSellValue = aiGetMarketSellCost(cResourceFood);
                     if (gTimeToFarm == true)
                     {
                        foodSellValue *= kbProtoUnitGetGatherRate(gEconUnit, gFarmUnit, cResourceFood);
                     }
                     else if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
                     {
                        foodSellValue *= kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeBerryBush);
                     }
                     else
                     {
                        foodSellValue *= kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeHuntable);
                     }
                  }
                  
                  if ((gDepletedResources & (1 << cResourceWood)) == 0)
                  {
                     woodSellValue = aiGetMarketSellCost(cResourceWood) * kbProtoUnitGetGatherRate(gEconUnit, cUnitTypeTree);
                  }
                  
                  if (foodSellValue > 0.0 || woodSellValue > 0.0)
                  {
                     gMarketBuySellTypes |= 1 << (foodSellValue >= woodSellValue ? cMarketSellFoodForGold : cMarketSellWoodForGold);
                     debugEconomy("***** We are out of gold, enable selling "+(foodSellValue >= woodSellValue ? "food" : "wood")+" for gold.");
                  }
               }
            }
         }
         
         // Increase max distance.
         newMaxDistance = maxDistance + 5.0;
         if ((gResourceCanExceedMaxDistance != 0) && (newMaxDistance > cMaxNaturalResourceDistance))
         {
            newMaxDistance = cMaxNaturalResourceDistance;
         }
         kbBaseSetMaximumResourceDistance(cMyID, mainBaseID, newMaxDistance);
      }
   }
   
   // After 10 minutes into the game, check for resources to blacklist every 60 seconds.
   if ((time > 540000) && (isBlacklistEnabled == false))
   {
      isBlacklistEnabled = true;
      xsEnableRule("blacklistResourceMonitor");
      debugEconomy("Enabling blacklistResourceMonitor");
   }
   
   // We ran out of resources pretty early, find a new base
   /*if (gLowOnResources == true)
      {
      if (xsIsRuleEnabled("findNewBase") == false)
         xsEnableRule("findNewBase");
   }*/
   if ((gTimeToFarm == false) && (time > 120000) &&
      (foodInfo.amountPerGatherer < cMinResourcePerGatherer || maxDistance >= cFarmNaturalResourceDistance))
   {
      // Check within farming distance again as max distance can be increased by other resources running out.
      ValidResourceInfo farmInfo = getValidResourceInfo(cResourceFood, cFarmNaturalResourceDistance, gResourceSearchAllAreaGroups);
      if (farmInfo.amountPerGatherer < cMinResourcePerGatherer && foodInfo.amountPerGatherer < cMinResourcePerGatherer * 2)
      {
         if ((gCountBerries == false) /*&& (time < 10 * 60 * 1000)*/)
         {
            // Count berries if we decided to farm early.
            gCountBerries = true;
            debugEconomy("We are running out of food resource, berries will now be counted for natural resources remaining.");
            // Call this again to grab the info with berries considered.
            farmInfo = getValidResourceInfo(cResourceFood, cFarmNaturalResourceDistance, gResourceSearchAllAreaGroups);
         }
         
         if ((gCountBerries == true) && (farmInfo.amountPerGatherer < cMinResourcePerGatherer))
         {
            gTimeToFarm = true;
            debugEconomy("It's time to start farming, maxDistance="+maxDistance+
               ", natural_resource_amount="+farmInfo.amount+", estimated_gatherers="+
               farmInfo.numEstimatedGatherers+", amount_per_gatherer="+farmInfo.amountPerGatherer+
               ", food_per_gatherer="+foodInfo.amountPerGatherer);
         }
      }
   }
   else if ((gTimeToFarm == true) && (gPrioritizeFarms == false))
   {
      // We are in the transition phase, only prioritize farms when amount per gatherer starts running really low.
      if (foodInfo.amountPerGatherer < (cMinResourcePerGatherer / 4))
      {
         gPrioritizeFarms = true;
         debugEconomy("We are almost running out of food, switching to farming completely, natural_resource_amount="+foodInfo.amount+", estimated_gatherers="+
            foodInfo.numEstimatedGatherers+", amount_per_gatherer="+foodInfo.amountPerGatherer);
      }
   }
   
   if ((gTimeForPlantations == false) &&
      (goldInfo.amountPerGatherer < cMinResourcePerGatherer || maxDistance >= cFarmNaturalResourceDistance) &&
      (civIsAsian() == true || civIsAfrican() == true || kbGetAge() >= cAge3))
   {
      // Check within farming distance again as max distance can be increased by other resources running out.
      ValidResourceInfo estateInfo = getValidResourceInfo(cResourceGold, cFarmNaturalResourceDistance, gResourceSearchAllAreaGroups);
      if (estateInfo.amountPerGatherer < cMinResourcePerGatherer && goldInfo.amountPerGatherer < cMinResourcePerGatherer * 2)
      {
         gTimeForPlantations = true;
         debugEconomy("It's time to start using estates, maxDistance="+maxDistance+
            ", natural_resource_amount="+estateInfo.amount+", estimated_gatherers="+
            estateInfo.numEstimatedGatherers+", amount_per_gatherer="+estateInfo.amountPerGatherer+
            ", gold_per_gatherer="+goldInfo.amountPerGatherer);
      }
   }
   else if ((gTimeForPlantations == true) && (gPrioritizeEstates == false))
   {
      // We are in the transition phase, only prioritize estates when amount per gatherer starts running really low.
      if (goldInfo.amountPerGatherer < (cMinResourcePerGatherer / 4))
      {
         gPrioritizeEstates = true;
         debugEconomy("We are almost running out of gold, switching to farming completely, natural_resource_amount="+goldInfo.amount+", estimated_gatherers="+
            goldInfo.numEstimatedGatherers+", amount_per_gatherer="+goldInfo.amountPerGatherer);
      }
   }
   
   if ((gTimeForWoodBuildings == false) &&
       (woodInfo.amountPerGatherer < cMinResourcePerGatherer || maxDistance >= cFarmNaturalResourceDistance) && kbGetAge() >= cAge3)
   {
      // Check within farming distance again as max distance can be increased by other resources running out.
      ValidResourceInfo woodbuildingInfo = getValidResourceInfo(cResourceWood, cFarmNaturalResourceDistance, gResourceSearchAllAreaGroups);
      if (woodbuildingInfo.amountPerGatherer < cMinResourcePerGatherer && woodInfo.amountPerGatherer < cMinResourcePerGatherer * 2)
      {
         gTimeForWoodBuildings = true;
         debugEconomy("It's time to start using estates, maxDistance="+maxDistance+
            ", natural_resource_amount="+woodbuildingInfo.amount+", estimated_gatherers="+
            woodbuildingInfo.numEstimatedGatherers+", amount_per_gatherer="+woodbuildingInfo.amountPerGatherer+
            ", wood_per_gatherer="+woodInfo.amountPerGatherer);
      }
   }
   else if ((gTimeForWoodBuildings == true) && (gPrioritizeWoodBuildings == false))
   {
      // We are in the transition phase, only prioritize estates when amount per gatherer starts running really low.
      if (woodInfo.amountPerGatherer < (cMinResourcePerGatherer / 4))
      {
         gPrioritizeWoodBuildings = true;
         debugEconomy("We are almost running out of gold, switching to farming completely, natural_resource_amount="+woodInfo.amount+", estimated_gatherers="+
            woodInfo.numEstimatedGatherers+", amount_per_gatherer="+woodInfo.amountPerGatherer);
      }
   }
   
   if ((gTimeToFish == false) && (gGoodFishingMap == true) && (time > 5000) &&
      (foodInfo.amountPerGatherer < 1.5 * cMinResourcePerGatherer || goldInfo.amountPerGatherer < 1.5 * cMinResourcePerGatherer))
   {
      gTimeToFish = true;
      debugEconomy("It's time to start fishing, maxDistance="+maxDistance);
      debugEconomy("food_natural_resource_amount="+foodInfo.amount+", food_estimated_gatherers="+
         foodInfo.numEstimatedGatherers+", food_amount_per_gatherer="+foodInfo.amountPerGatherer);
      debugEconomy("gold_natural_resource_amount="+goldInfo.amount+", gold_estimated_gatherers="+
         goldInfo.numEstimatedGatherers+", gold_amount_per_gatherer="+goldInfo.amountPerGatherer);
   }
}

//==============================================================================
// blacklistResourceMonitor
//
// Break apart from updateResources as it could take a lot of time to go through
// all resources on large maps.
//==============================================================================
rule blacklistResourceMonitor
inactive
minInterval 60
{
   static vector mainBaseLocation = cInvalidVector;
   static ValidResourceInfo foodInfo;
   static ValidResourceInfo woodInfo;
   static ValidResourceInfo goldInfo;
   static int currentResourceIndex = 0;
   static int numResources = 0;
   
   // Initialize variables in the first run.
   if (currentResourceIndex == 0)
   {
      int mainBaseID = kbBaseGetMainID(cMyID);
      float maxDistance = kbBaseGetMaximumResourceDistance(cMyID, mainBaseID);
      
      mainBaseLocation = kbBaseGetLocation(cMyID, mainBaseID);
      foodInfo = getValidResourceInfo(cResourceFood, maxDistance, gResourceSearchAllAreaGroups);
      woodInfo = getValidResourceInfo(cResourceWood, maxDistance, gResourceSearchAllAreaGroups);
      goldInfo = getValidResourceInfo(cResourceGold, maxDistance, gResourceSearchAllAreaGroups);
      numResources = kbResourceGetNumber();
   }
   
   int resourceID = -1;
   int resourceType = -1;
   int resourceSubType = -1;
   bool blacklisted = false;
   const int cNumResourcesPerUpdate = 64;
   int startResourceIndex = currentResourceIndex;
   int endResourceIndex = currentResourceIndex + cNumResourcesPerUpdate;
   
   if (endResourceIndex >= numResources)
   {
      endResourceIndex = numResources;
      
      // Reset resource index and rule interval.
      currentResourceIndex = 0;
      
      int interval = 60 - numResources / cNumResourcesPerUpdate;
      if (interval < 30)
      {
         interval = 30;
      }
      xsSetRuleMinIntervalSelf(interval);
   }
   else
   {
      currentResourceIndex = endResourceIndex;
      xsSetRuleMinIntervalSelf(1);
   }
   
   // go through all resources, blacklist any too close to enemy bases.
   for (i = startResourceIndex; i < endResourceIndex; i++)
   {
      resourceID = kbResourceGetIDByIndex(i);
      resourceType = kbResourceGetType(resourceID);
      resourceSubType = kbResourceGetSubType(resourceID);
      
      // Allow all fish and whales on the map for now.
      if (resourceSubType == cAIResourceSubTypeFarm || resourceSubType == cAIResourceSubTypeFish)
      {
         continue;
      }
      
      blacklisted = false;
      
      bool checkDistanceToEnemy = true;
      
      // If we have no resources to gather, don't blacklist.
      // TODO: this check does not work when once we have access to resources previoulsy blacklisted.
      switch (resourceType)
      {
         case cResourceFood:
         {
            if ((gResourceCanExceedMaxDistance & cResourceCanExceedMaxDistanceFood) != 0 && foodInfo.amountPerGatherer == 0 &&
               (resourceSubType == cAIResourceSubTypeHunt || resourceSubType == cAIResourceSubTypeEasy))
            {
               checkDistanceToEnemy = false;
            }
            break;
         }
         case cResourceWood:
         {
            if ((gResourceCanExceedMaxDistance & cResourceCanExceedMaxDistanceWood) != 0 && woodInfo.amountPerGatherer == 0 &&
               resourceSubType == cAIResourceSubTypeEasy)
            {
               checkDistanceToEnemy = false;
            }
            break;
         }
         case cResourceGold:
         {
            if ((gResourceCanExceedMaxDistance & cResourceCanExceedMaxDistanceGold) != 0 && goldInfo.amountPerGatherer == 0 &&
               resourceSubType == cAIResourceSubTypeEasy)
            {
               checkDistanceToEnemy = false;
            }
            break;
         }
      }
      
      if (checkDistanceToEnemy == true)
      {
         int unitID = kbResourceGetUnit(resourceID, 0);
         if (unitID >= 0)
         {
            vector location = kbUnitGetPosition(unitID);
            int baseID = kbFindClosestBase(cPlayerRelationEnemy, location);
            // Closer to enemy base than our main base?
            if (xsVectorLength(location - mainBaseLocation) > xsVectorLength(location - kbBaseGetLocation(kbBaseGetOwner(baseID), baseID)))
            {
               blacklisted = true;
               debugEconomy("Blacklisting resource " + resourceID + " at " + location);
            }
         }
      }
      
      kbResourceSetBlacklisted(resourceID, blacklisted);
   }
}

//==============================================================================
/* econMaster

   Performs top-level economic analysis and direction.   Generally called
   by the econMasterRule, it can be called directly for special-event processing.
   EconMasterRule calls it with default parameters, directing it to do a full
   reanalysis.
*/
//==============================================================================
void econMaster(int mode = -1, int value = -1)
{
   static int lastUpdateTime = 0;
   int time = xsGetTime();
   
   // These functions can be called less frequently than updateResourceDistribution().
   if (time - lastUpdateTime >= 30000)
   {
      // Monitor main base supply of food and gold, activate farming and plantations when resources run low
      updateResources();
      
      lastUpdateTime = time;
   }
   
   // Maintain list of possible future econ bases, prioritize them
   // updateEconSiteList(); // TODO
   
   // Evaluate active base status...are all bases still usable?  Adjust if not.
   // evaluateBases();        // TODO
   
   // Set desired gatherer ratios.  Spread them out per base, set per-base
   // resource breakdowns.
   // updateGatherers();
   
   updateResourceDistribution();
}

//==============================================================================
/* econMasterRule

   This rule calls the econMaster() function on a regular basis. The
   function is separate so that it may be called with a parameter for
   unscheduled processing based on unexpected events.
*/
//==============================================================================
rule econMasterRule
inactive
minInterval 10
{
   econMaster();
}

//==============================================================================
// slaughterMonitor
//==============================================================================
rule slaughterMonitor
inactive
minInterval 15
{
   if (cvOkToGatherFood == false)
   {
      return;
   }
   
   static int slaughterPlanID = -1;
   int numCattle = -1;
   int gatherersWanted = -1;
   vector mainBaseVec = cInvalidVector;
   int time = xsGetTime();
   
   // Don't slaughter cattle early on.
   if ((time < 900000) &&
        ((time < 500000) || ((gTimeToFarm == false) && (kbUnitCount(cMyID, cUnitTypeFarm, cUnitStateAlive) <= 0) &&
                             (kbUnitCount(cMyID, cUnitTypeLivestockPen, cUnitStateAlive) <= 0) &&
                             (kbUnitCount(cMyID, cUnitTypeypVillage, cUnitStateAlive) <= 0))))
   {
      return;
   }
   
   // If we have a main base, count the number of herdables in it
   if (kbBaseGetMainID(cMyID) < 0)
   {
      return;
   }
   
   mainBaseVec = kbBaseGetLocation(cMyID, kbBaseGetMainID(cMyID));
   numCattle = getUnitCountByLocation(cUnitTypeHerdable, cPlayerRelationAny, cUnitStateAny, mainBaseVec, 60.0);
   
   if (numCattle <= 0)
   {
      gatherersWanted = 0;
   }
   else
   {
      gatherersWanted = 2;
   }
   
   if (slaughterPlanID < 0) // First run or our plan went invalid.
   {
      slaughterPlanID = aiPlanCreate("Cattle slaughter", cPlanGather);
      aiPlanSetBaseID(slaughterPlanID, kbBaseGetMainID(cMyID));
      aiPlanSetVariableInt(slaughterPlanID, cGatherPlanResourceUnitTypeFilter, 0, cUnitTypeHerdable);
      aiPlanSetVariableInt(slaughterPlanID, cGatherPlanResourceType, 0, cAllResources);
      // 2-4 gatherers if there is cattle.
      aiPlanAddUnitType(slaughterPlanID, gEconUnit, gatherersWanted, gatherersWanted, 2 * gatherersWanted);
      aiPlanSetDesiredPriority(slaughterPlanID, 86);
      aiPlanSetActive(slaughterPlanID);
      debugEconomy("Activated cattle slaughter plan " + slaughterPlanID);
   }
   else
   {
      // 2-4 gatherers if there is cattle
      aiPlanAddUnitType( slaughterPlanID, gEconUnit, gatherersWanted, gatherersWanted, 2 * gatherersWanted);
   }
   
   if (aiPlanGetState(slaughterPlanID) == -1)
   {
      debugEconomy("Cattle gather plan " + slaughterPlanID + " is invalid");
      aiPlanDestroy(slaughterPlanID); // Create a new one next run.
      slaughterPlanID = -1;
   }
}

//==============================================================================
// reInitGatherers
//==============================================================================
rule reInitGatherers
inactive
group tcComplete
minInterval 11
{
   econMaster();
   updateFoodBreakdown(); // Reinit each gatherer breakdown in case initial pass didn't yet have proper "actual"
                          // assignments.
   updateWoodBreakdown();
   updateGoldBreakdown();
   xsDisableRule("reInitGatherers");
}

//==============================================================================
// herdMonitor
//==============================================================================
rule herdMonitor
inactive
minInterval 20 // This interval is referenced in African only logic.
{
   // Activated when a livestock pen is being built.  Wait for completion, and then
   // move the herd plan to the livestock pen.
   if (civIsNative() == true)
   {
      if (kbUnitCount(cMyID, cUnitTypeFarm, cUnitStateAlive) > 0)
      {
         aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingTypeID, 0, cUnitTypeFarm);
         aiPlanSetVariableBool(gHerdPlanID, cHerdPlanUseMultipleBuildings, 0, true);
         return;
      }
   }
   else if (cMyCiv == cCivDEMexicans)
   {
      if (kbUnitCount(cMyID, cUnitTypedeHacienda, cUnitStateAlive) > 0)
      {
         aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingTypeID, 0, cUnitTypedeHacienda);
         aiPlanSetVariableBool(gHerdPlanID, cHerdPlanUseMultipleBuildings, 0, true);
         return;
      }
   }
   else
   {
      if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
      {
         if (kbUnitCount(cMyID, cUnitTypeAbstractShrine, cUnitStateAlive) > 0)
         {
            aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingTypeID, 0, cUnitTypeAbstractShrine);
            aiPlanSetVariableBool(gHerdPlanID, cHerdPlanUseMultipleBuildings, 0, true);
            return;
         }
      }
      else
      {
         if (kbUnitCount(cMyID, gLivestockPenUnit, cUnitStateAlive) > 0)
         {
            aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingTypeID, 0, gLivestockPenUnit);
            aiPlanSetVariableBool(gHerdPlanID, cHerdPlanUseMultipleBuildings, 0, true);
            return;
         }
      }
   }
   
   // Gather at TC as fallback.
   int tcID = getUnit(cUnitTypeAgeUpBuilding);
   aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingTypeID, 0, kbUnitGetProtoUnitID(tcID));
   if (aiPlanGetVariableInt(gHerdPlanID, cHerdPlanBuildingID, 0) != tcID)
   {
      aiPlanSetVariableInt(gHerdPlanID, cHerdPlanBuildingID, 0, tcID);
   }
   aiPlanSetVariableBool(gHerdPlanID, cHerdPlanUseMultipleBuildings, 0, false);
}

//==============================================================================
// backHerdMonitor
//==============================================================================
rule backHerdMonitor
inactive
priority 100
minInterval 10
maxInterval 10
{
   if (cvOkToGatherFood == false)
   {
      return;
   }

   debugEconomy("--- Running rule backHerdMonitor ---");
   
   static int planID = -1;
   static int herdResourceID = -1;
   static int herdUnitID = -1;
   static vector herdUnitPosition = cInvalidVector;
   static float herdUnitHitpoints = 0.0;
   
   debugEconomy("Current information: herdResourceID: " + herdResourceID + ", herdUnitID: " + herdUnitID + ".");

   if (gTimeToFarm == true)
   {
      if (planID > 0)
      {
         aiPlanDestroy(planID);
      }
      xsDisableRule("backHerdMonitor");
      return;
   }
   
   if (planID < 0)
   {
      planID = aiPlanCreate("Backherd plan", cPlanReserve);
      aiPlanAddUnitType(planID, gEconUnit, 1, 1, 1);
      aiPlanSetDesiredPriority(planID, 95);
   }
   
   int workerUnitID = aiPlanGetUnitByIndex(planID, 0);
   if (workerUnitID < 0)
   {
      // Reset.
      xsSetRuleMinIntervalSelf(10);
      xsSetRuleMaxIntervalSelf(10);
      return;
   }
   
   int numberResources = 0;
   int resourceID = -1;
   int numberUnits = 0;
   int unitID = -1;
   vector position = cInvalidVector;
   float hitpoints = 0.0;
   float dist = 0.0;
   int baseID = -1;
   int baseOwner = -1;
   int mainBaseID = kbBaseGetMainID(cMyID);
   float maxDist = aiGetMaxGatherRangeOverride();
   vector mainBaseLocation = aiGetGatherCenterPositionOverride();
   if (maxDist == -1.0)
   {
      maxDist = kbBaseGetMaximumResourceDistance(cMyID, mainBaseID);
      mainBaseLocation = kbBaseGetLocation(cMyID, mainBaseID);
      // Herd towards the closest Granary if available.
      if (civIsAfrican() == true && herdResourceID >= 0)
      {
         int granaryID = getClosestUnitByLocation(cUnitTypedeGranary, cMyID, cUnitStateABQ, kbUnitGetPosition(herdUnitID), 20.0);
         if (granaryID != -1)
         {
            debugEconomy("We already have a herdResourceID and are herding towards a Granary.");
            mainBaseLocation = kbUnitGetPosition(granaryID);
         }
         else
         {
            debugEconomy("We already have a herdResourceID but don't see a Granary to herd towards.");
         }
      }
   }
        
   if (herdResourceID < 0)
   {
      int compareAmount = aiGetNumberGatherers(cUnitTypeAbstractVillager, cResourceFood, cAIResourceSubTypeHunt) > 15 ? 2 : 1;
      ValidResourceInfo info = getValidResourceInfo(cResourceFood, 30.0, false);
      if (info.amountPerGatherer >= compareAmount * cMinResourcePerGatherer)
      {
         // Reset.
         xsSetRuleMinIntervalSelf(10);
         xsSetRuleMaxIntervalSelf(10);
         aiPlanDestroy(planID);
         planID = -1;
         return;
      }
      
      numberResources = kbResourceGetNumber();
      for (i = 0; < numberResources)
      {
         resourceID = kbResourceGetIDByIndex(i);
         if (kbResourceGetType(resourceID) != cResourceFood || kbResourceGetSubType(resourceID) != cAIResourceSubTypeHunt)
         {
            continue;
         }
         unitID = kbResourceGetUnit(resourceID, 0);
         if (unitID < 0)
         {
            continue;
         }
         position = kbUnitGetPosition(unitID);
         // If we're African and already next to a Granary, we're "herded".
         if (civIsAfrican() == true &&
             getUnitCountByLocation(cUnitTypedeGranary, cMyID, cUnitStateABQ, position, 20.0) > 0)
         {
            if (getUnitCountByLocation(cUnitTypedeGranary, cMyID, cUnitStateABQ, position, 20.0) > 0)
            {
               debugEconomy("Analyzing resourceID: " + resourceID + " and we already have a Granary for it, skipping.");
               continue;
            }
            else
            {
               debugEconomy("Didn't find a Granary for resourceID: " + resourceID + ".");
            }
         }
         
         dist = distance(position, mainBaseLocation);
         if (dist < 30.0 || dist >= maxDist)
         {
            continue;
         }
         baseID = kbFindClosestBase(cPlayerRelationAlly, position);
         // Don't herd ally's hunts.
         if (baseID >= 0)
         {
            baseOwner = kbBaseGetOwner(baseID);
            if (baseOwner != cMyID)
            {
               dist = distance(position, kbBaseGetLocation(baseOwner, baseID));
               if (dist < 30.0)
               {
                  continue;
               }
            }
         }
         numberUnits = kbResourceGetNumberUnits(resourceID);
         for (j = 0; < numberUnits)
         {
            unitID = kbResourceGetUnit(resourceID, j);
            hitpoints = kbUnitGetCurrentHitpoints(unitID);
            if (unitID < 0 || hitpoints <= 10.0)
            {
               unitID = -1;
               continue;
            }
            break;
         }
         if (unitID < 0)
         {
            continue;
         }
         debugEconomy("Starting to herd for resourceID: " + herdResourceID + ".");
         herdResourceID = resourceID;
         aiPlanSetActive(planID, true);
         xsSetRuleMinIntervalSelf(1);
         xsSetRuleMaxIntervalSelf(1);
         break;
      }
   }
   
   if (herdResourceID < 0)
   {
      // Reset.
      xsSetRuleMinIntervalSelf(10);
      xsSetRuleMaxIntervalSelf(10);
      aiPlanDestroy(planID);
      planID = -1;
      return;
   }
   
   if (herdUnitID < 0)
   {
      unitID = kbResourceGetUnit(herdResourceID, 0);
      position = kbUnitGetPosition(unitID);
      if (distance(position, mainBaseLocation) < 15.0)
      {
         herdResourceID = -1;
         return;
      }
      numberUnits = kbResourceGetNumberUnits(herdResourceID);
      for (i = 0; < numberUnits)
      {
         unitID = kbResourceGetUnit(herdResourceID, i);
         hitpoints = kbUnitGetCurrentHitpoints(unitID);
         if (unitID < 0 || hitpoints <= 10.0)
         {
            continue;
         }
         
         herdUnitID = unitID;
         herdUnitPosition = kbUnitGetPosition(unitID);
         herdUnitHitpoints = hitpoints;
         
         debugEconomy("Start herding unitID: " + herdUnitID + ".");
         aiTaskUnitMove(workerUnitID, herdUnitPosition + (xsVectorNormalize(herdUnitPosition - mainBaseLocation)
            * aiRandFloat(16.0, 20.0)));
         aiTaskUnitWork(workerUnitID, herdUnitID, true);
         return;
      }
      herdResourceID = -1;
      return;
   }
   
   if (herdUnitID < 0)
   {
      herdResourceID = -1;
      xsSetRuleMinIntervalSelf(10);
      xsSetRuleMaxIntervalSelf(10);
      return;
   }
   
   position = kbUnitGetPosition(herdUnitID);
   if (position != herdUnitPosition)
   {
      herdUnitPosition = position;
      aiTaskUnitMove(workerUnitID, herdUnitPosition + (xsVectorNormalize(herdUnitPosition - mainBaseLocation)
         * aiRandFloat(16.0, 20.0)));
      aiTaskUnitWork(workerUnitID, herdUnitID, true);
      return;
   }
   
   hitpoints = kbUnitGetCurrentHitpoints(herdUnitID);
   if (hitpoints < herdUnitHitpoints)
   {
      aiTaskUnitMove(workerUnitID, kbUnitGetPosition(workerUnitID));
      herdUnitID = -1;
      herdUnitHitpoints = 0.0;
      return;
   }
}

//==============================================================================
/* monitorFeeding
   This rule gets activated by the commHandler when a player requests we feed him resources.
   We can only feed resources to one player at a time, so if 2 humans ask us to feed 
   we will only feed the last player who requested it.
   This monitor doesn't send any AI chats because they can get quite spammy in here.
*/
//==============================================================================
rule monitorFeeding
inactive
minInterval 60
{
   // Ignore already eliminated players and reset the global.
   if (kbHasPlayerLost(gFeedGoldTo) == true)
   {
      gFeedGoldTo = 0;
   }
   if (kbHasPlayerLost(gFeedWoodTo) == true)
   {
      gFeedWoodTo = 0;
   }
   if (kbHasPlayerLost(gFeedFoodTo) == true)
   {
      gFeedFoodTo = 0;
   }
   
   // We have no active feeds anymore so disable.
   if ((gFeedGoldTo < 1) && (gFeedWoodTo < 1) && (gFeedFoodTo < 1))
   {
      xsDisableRule("monitorFeeding");
      return;
   }
   
   if (gFeedGoldTo > 0)
   {
      if (handleTributeRequest(cResourceGold, gFeedGoldTo) == false)
      {
         debugEconomy("We don't have enough spare Gold to feed player: " + gFeedGoldTo);
      }
   }
   if (gFeedWoodTo > 0)
   {
      if (handleTributeRequest(cResourceWood, gFeedWoodTo) == false)
      {
         debugEconomy("We don't have enough spare Wood to feed player: " + gFeedWoodTo);
      }
   }
   if (gFeedFoodTo > 0)
   {
      if (handleTributeRequest(cResourceFood, gFeedFoodTo) == false)
      {
         debugEconomy("We don't have enough spare Food to feed player: " + gFeedFoodTo);
      }
   }
}

//==============================================================================
/* The 4 Monitors below handle all buildings in the game that can be toggled to 
   generate different resources.
   tradeRouteTacticMonitor, factoryTacticMonitor, porcelainTowerTacticMonitor, shrineTacticMonitor
*/
//==============================================================================
rule tradeRouteTacticMonitor
inactive
minInterval 60
{
   int numberTradingPostsOnRoute = 0;
   int tradingPostID = -1;
   int tradingPostTactic = -1;
   const int crateTypeInfluence = 3;
   
   for (routeIndex = 0; < gNumberTradeRoutes)
   {
      numberTradingPostsOnRoute = kbTradeRouteGetNumberTradingPosts(routeIndex);
      for (tradingPostIndex = 0; < numberTradingPostsOnRoute)
      {
         tradingPostID = kbTradeRouteGetTradingPostID(routeIndex, tradingPostIndex);
         if (kbUnitGetPlayerID(tradingPostID) == cMyID)
         {
            // Check if the TR is capable of generating resources.
            if ((kbBuildingTechGetStatus(
               xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteFirstUpgrade + (routeIndex * 2)), tradingPostID) ==
               cTechStatusActive) ||
               (xsArrayGetInt(gTradeRouteIndexAndType, routeIndex) == cTradeRouteCapturableAfrica) ||
               (xsArrayGetInt(gTradeRouteIndexAndType, routeIndex) == cTradeRouteCapturableAsia))
            {
               if (tradingPostTactic == -1) // If we didn't calculate a tactic yet do so, this carries over for all routes/tps.
               {
                  // Get which resource type should be generated.
                  tradingPostTactic = getMostNeededResource();
                  // African civs just set it to Influence when we're below 1500 Influence, Influence is hard for us to gather.
                  // Don't do this when we absolutely need wood though.
                  // Also don't do this for Ethiopians in Commerce, they don't have much to spend it on then, Hausa have Maigadi.
                  if ((gDepletedResources == 0) &&
                      (cMyCiv == cCivDEHausa || (cMyCiv == cCivDEEthiopians && kbGetAge() >= cAge3)))
                  {
                     if (kbResourceGet(cResourceInfluence) < 1500)
                     {
                        tradingPostTactic = crateTypeInfluence;
                     }
                  }
                  debugEconomy("Setting all Trading Posts to collect: " +
                     kbGetProtoUnitName(xsArrayGetInt(gTradeRouteCrates, tradingPostTactic + (routeIndex * 4))) + ".");
               }
               aiSetTradingPostUnitType(tradingPostID, xsArrayGetInt(gTradeRouteCrates, tradingPostTactic + (routeIndex * 4)));
            }
            else
            {
               break; // This route doesn't have the first upgrade active yet so continue on to the next route.
            }
         }
      }
   }
}

//==============================================================================
// factoryTacticMonitor
//==============================================================================
rule factoryTacticMonitor
inactive
minInterval 60
{
   int factoryQueryID = createSimpleUnitQuery(cUnitTypeFactory, cMyID, cUnitStateABQ);
   int numberFound = kbUnitQueryExecute(factoryQueryID);
   
   // We can rebuild factories in Independence mode.
   if (aiGetGameMode() != cGameModeIndependence)
   {
      if ((numberFound < 1) &&
         (kbUnitCount(cMyID, cUnitTypeFactoryWagon, cUnitStateAlive) < 1))
      {
         xsDisableRule("factoryTacticMonitor");
         return;
      }
   }
   
   if (numberFound > 0)
   {
      int factoryTactic = -1;
      
      if ((gExcessResources == true) && // Make sure we have some population room so the Cannon can finish.
         (aiGetMilitaryPop() - aiGetAvailableMilitaryPop() >= 20))
      {
         factoryTactic = cTacticCannon;
      }
      else
      {
         switch (getMostNeededResource())
         {
            case cResourceGold:
            {
               factoryTactic = cTacticNormal;
               break;
            }
            case cResourceWood:
            {
               factoryTactic = cTacticWood;
               break;
            }
            default: // Food.
            {
               factoryTactic = cTacticFood;
               break;
            }
         }
      }
      
      for (i = 0; < numberFound)
      {
         aiUnitSetTactic(kbUnitQueryGetResult(factoryQueryID, i), factoryTactic);
      }
      debugEconomy("Setting all Factories to collect: " + factoryTactic);
   }
}

//==============================================================================
// porcelainTowerTacticMonitor
//==============================================================================
rule porcelainTowerTacticMonitor
inactive
minInterval 60
{
   // Check for the Porcelain Tower, if we don't find one we've lost it and we can disable this Rule.
   int porcelainTowerID = getUnit(gPorcelainTowerPUID);
   if (porcelainTowerID < 0)
   {
      xsDisableRule("porcelainTowerTacticMonitor");
      return;
   }
   
   int porcelainTowerTactic = -1;
   switch (getMostNeededResource())
   {
      case cResourceGold:
      {
         porcelainTowerTactic = cTacticWonderCoin;
         break;
      }
      case cResourceWood:
      {
         porcelainTowerTactic = cTacticWonderWood;
         break;
      }
      default: // Food.
      {
         porcelainTowerTactic = cTacticWonderFood;
         break;
      }
   }
   
   debugEconomy("Setting our Porcelain Tower to collect: " + porcelainTowerTactic);
   aiUnitSetTactic(porcelainTowerID, porcelainTowerTactic);
}

//==============================================================================
// shrineTacticMonitor
//==============================================================================
rule shrineTacticMonitor
inactive
minInterval 60
{
   int shrineQueryID = createSimpleUnitQuery(cUnitTypeypShrineJapanese, cMyID, cUnitStateAlive);
   int numberFound = kbUnitQueryExecute(shrineQueryID);
   
   if (numberFound > 0)
   {
      int shrineTactic = -1;
      
      switch (getMostNeededResource())
      {
         case cResourceGold:
         {
            shrineTactic = cTacticShrineCoin;
            break;
         }
         case cResourceWood:
         {
            shrineTactic = cTacticShrineWood;
            break;
         }
         default: // Food.
         {
            shrineTactic = cTacticShrineFood;
            break;
         }
      }
      
      // Shrines share their tactic so setting 1 also sets the others + a potential Toshogu Shrine.
      aiUnitSetTactic(kbUnitQueryGetResult(shrineQueryID, 0), shrineTactic);
      debugEconomy("Setting all Shrines to collect: " + shrineTactic);
   }
}

//==============================================================================
// earlyLivestockMarketMonitor
// Manages selling livestock at the start of the game.
//==============================================================================
rule earlyLivestockMarketMonitor
inactive
minInterval 10
{
   if (gSPC == true)
   {
      xsDisableRule("earlyLivestockMarketMonitor");
      return;
   }
   debugEconomy("--- Running rule earlyLivestockMarketMonitor ---");

   if (kbUnitCount(cMyID, cUnitTypedeLivestockMarket, cUnitStateAlive) == 0)
   {
      debugEconomy("Don't have a Livestock Market, quiting.");
      return;
   }
   if (aiGetGameMode() != cGameModeSupremacy && aiGetGameMode() != cGameModeRegicide)
   {
      debugEconomy("We're not playing a game mode with a standard start, don't need to do this custom selling.");
      xsDisableRule("earlyLivestockMarketMonitor");
      return;
   }
   if (aiGetGameStartingResources() != cGameStartingResourcesStandard)
   {
      debugEconomy("We're not playing a game with standard resource start, don't need to do this custom selling.");
      xsDisableRule("earlyLivestockMarketMonitor");
      return;
   }
   
   static int herdableQuery = -1;
   if (herdableQuery < 0)
   {
      herdableQuery = kbUnitQueryCreate("Herdable query for early livestock selling");
      kbUnitQuerySetPlayerID(herdableQuery, cMyID);
      kbUnitQuerySetUnitType(herdableQuery, cUnitTypeHerdable);
      kbUnitQuerySetState(herdableQuery, cUnitStateAlive);
   }
   kbUnitQueryResetResults(herdableQuery);
   int herdableCount = kbUnitQueryExecute(herdableQuery);
   int herdableID = -1;
   int bestHerdableID = -1;
   float bestAmount = 0.0;
   float amount = 0.0;

   for (i = 0; < herdableCount)
   {
      herdableID = kbUnitQueryGetResult(herdableQuery, i);
      amount = kbUnitGetResourceAmount(herdableID, cResourceFood);
      if (bestAmount < amount)
      {
         bestHerdableID = herdableID;
         bestAmount = amount;
      }
   }
   if (aiLivestockGetExchangeRate(cResourceWood) * bestAmount >= 150.0)
   {
      debugEconomy("Time to sell our first cattle and get 150.0 wood foor a House + Village Dogs.");
      aiLivestockSell(cResourceWood, bestHerdableID);
      xsEnableRule("houseMonitor");
      econUpgradeMonitor();
      xsDisableRule("earlyLivestockMarketMonitor");
   }
   else
   {
      debugEconomy("Our cattle hasn't fattened enough yet to yield us 150 wood, waiting some more.");
   }
}

//==============================================================================
// livestockMarketMonitor
// Manages selling livestock.
//==============================================================================
rule livestockMarketMonitor
inactive
minInterval 20
{
   debugEconomy("--- Running rule livestockMarketMonitor ---");
   if (kbUnitCount(cMyID, cUnitTypedeLivestockMarket, cUnitStateAlive) == 0)
   {
      debugEconomy("We have no Livestock Market alive, can't do anything.");
      return;
   }
   if (kbTechGetStatus(cTechDECowLoans) != cTechStatusActive)
   {
      //  Wait with selling until we can get back new cattle for free, we really need these for influence.
      debugEconomy("We don't have Cow Loans research yet, don't sell anything.");
      return;
   }

   static int herdableQuery = -1;
   
   if (herdableQuery < 0)
   {
      herdableQuery = kbUnitQueryCreate("Herdable query for livestock selling");
      kbUnitQuerySetPlayerID(herdableQuery, cMyID);
      kbUnitQuerySetUnitType(herdableQuery, cUnitTypeHerdable);
      kbUnitQuerySetState(herdableQuery, cUnitStateAlive);
   }
   
   kbUnitQueryResetResults(herdableQuery);
   
   int herdableCount = kbUnitQueryExecute(herdableQuery);
   if (herdableCount == 0)
   {
      debugEconomy("We have no herdables alive, can't sell them either obv.");
      return;
   }
   int herdableID = -1;
   int bestHerdableID = -1;
   float bestAmount = 0.0;
   float amount = 0.0;
   int sellingResource = cResourceWood;
   
   float maxRate = aiLivestockGetMaximumRate();
   if (xsArrayGetFloat(gResourceNeeds, cResourceGold) > xsArrayGetFloat(gResourceNeeds, cResourceWood))
   {
      sellingResource = cResourceGold;
   }
   debugEconomy("We want to potentially sell for " + kbGetResourceName(sellingResource) + ".");
   if (aiLivestockGetExchangeRate(sellingResource) < maxRate)
   {
      debugEconomy("Rate for this resource isn't at the maximum, dont sell.");
      return;
   }
   for (i = 0; < herdableCount)
   {
      herdableID = kbUnitQueryGetResult(herdableQuery, i);
      amount = kbUnitGetResourceAmount(herdableID, cResourceFood);
      // Only sell fully fattened.
      if (amount < kbUnitGetCarryCapacity(herdableID, cResourceFood))
      {
         continue;
      }
      if (bestAmount < amount)
      {
         bestHerdableID = herdableID;
         bestAmount = amount;
      }
   }
   
   // Just sell when we reached maximum exchange rate and the herdable's carry capacity.
   debugEconomy("Selling herdable: " + bestHerdableID + ".");
   aiLivestockSell(sellingResource, bestHerdableID);
}

//==============================================================================
// livestockMaintainMonitor
//==============================================================================
rule livestockMaintainMonitor
inactive
minInterval 30
{
   if (cvOkToTrainCattle == false)
   {
      return;
   }
   debugEconomy("--- Running rule livestockMaintainMonitor ---");

   int cattleType = cUnitTypedeZebuCattle;
   if (cMyCiv == cCivDEHausa)
   {
      cattleType = cUnitTypedeSangaCattle;
   }

   static int cattleMaintainPlanID = -1;
   if (cattleMaintainPlanID == -1)
   {
      cattleMaintainPlanID = aiPlanCreate("Zebu Cattle maintain", cPlanTrain);
      aiPlanSetVariableInt(cattleMaintainPlanID, cTrainPlanUnitType, 0, cattleType);
      aiPlanSetVariableInt(cattleMaintainPlanID, cTrainPlanNumberToMaintain, 0, 0); // Start with 0, adjust later.
      aiPlanSetActive(cattleMaintainPlanID);
   }

   int numberToMaintain = 0;
   int age = kbGetAge();
   if (age == cAge3)
   {
      numberToMaintain = selectByDifficulty(3, 3, 6, 6, 8, 10);
   }
   else if (age == cAge4)
   {
      numberToMaintain = selectByDifficulty(4, 4, 9, 9, 12, 15);
   }
   else if (age == cAge5)
   {
      numberToMaintain = selectByDifficulty(5, 6, 9, 12, 15, 20);
   }
   debugEconomy("We want to have a total of " + numberToMaintain + " cattle.");
   // Now we need to do some math. Because we the number we've arrived at is the total "Herdable" we want to have.
   // And since we're maintaining a specific PU we need to set our train plan to the number which we need of that PU.

   int numHerdables = kbUnitCount(cMyID, cUnitTypeHerdable, cUnitStateAlive);
   int numAfricanCattle = kbUnitCount(cMyID, cattleType, cUnitStateAlive);
   debugEconomy("We have a total of " + numHerdables + " cattle, and have " + numAfricanCattle + " trainable cattle.");
   numberToMaintain = numberToMaintain - (numHerdables - numAfricanCattle);
   debugEconomy("This means we are going to maintain: " + numberToMaintain + " cattle.");
   aiPlanSetVariableInt(cattleMaintainPlanID, cTrainPlanNumberToMaintain, 0, numberToMaintain);
}

//==============================================================================
// abunMaintainMonitor
//==============================================================================
rule abunMaintainMonitor
inactive
minInterval 30
{
   if (cvOkToGatherGold == false)
   {
      return;
   }
   debugEconomy("--- Running rule abunMaintainMonitor ---");

   static int abunMaintainPlanID = -1;
   if (abunMaintainPlanID == -1)
   {
      abunMaintainPlanID = aiPlanCreate("Abun maintain", cPlanTrain);
      aiPlanSetVariableInt(abunMaintainPlanID, cTrainPlanUnitType, 0, cUnitTypedeAbun);
      aiPlanSetVariableInt(abunMaintainPlanID, cTrainPlanNumberToMaintain, 0, 0); // Start with 0, adjust later.
      aiPlanSetVariableInt(abunMaintainPlanID, cTrainPlanFrequency, 0, 20); // This costs a lot of gold, don't strain too much.
      aiPlanSetActive(abunMaintainPlanID);
   }

   int numberToMaintain = 0;
   int age = kbGetAge();
   if (age == cAge2)
   {
      numberToMaintain = selectByDifficulty(1, 1, 1, 2, 2, 3);
   }
   else if (age == cAge3)
   {
      numberToMaintain = selectByDifficulty(1, 2, 3, 3, 4, 5);
   }
   else if (age >= cAge4)
   {
      numberToMaintain = selectByDifficulty(2, 3, 4, 4, 5, 5);
   }
   debugEconomy("We want to have a total of " + numberToMaintain + " Abuns.");

   int queryID = createSimpleUnitQuery(cUnitTypedeMountainMonastery);
   int numMonasteries = kbUnitQueryExecute(queryID);
   bool foundValidMonastery = false;
   for (int i = 0; i < numMonasteries; i++)
   {
      int monasteryID = kbUnitQueryGetResult(queryID, i);
      if (getUnitCountByLocation(cUnitTypeAbstractMine, 0, cUnitStateAlive, kbUnitGetPosition(monasteryID), 5.0) != 0)
      {
         foundValidMonastery = true;
         break;
      }
   }

   if (foundValidMonastery == true)
   {
      aiPlanSetVariableInt(abunMaintainPlanID, cTrainPlanNumberToMaintain, 0, numberToMaintain);
   }
   else
   {
      debugEconomy("Found no valid Moutain Monastery the Abuns can gather from, not maintaining any now.");
      aiPlanSetVariableInt(abunMaintainPlanID, cTrainPlanNumberToMaintain, 0, 0);
   }
}

//==============================================================================
// setMountainMonasteryTactic
//==============================================================================
rule setMountainMonasteryTactic
inactive
minInterval 5
{
   int unitID = getUnit(cUnitTypedeMountainMonastery);
   if (unitID < 0)
   {
      return;
   }
   aiUnitSetTactic(unitID, cTacticMonasteryInfluence50);
   debugEconomy("Setting Mountain Monasteries to gather 50 percent Influence/Coin");
   xsDisableRule("setMountainMonasteryTactic");
}

//==============================================================================
// haciendaMonitor
// Grab idle haciendas and put them on food or gold.
//==============================================================================
rule haciendaMonitor
inactive
minInterval 20
{
   debugEconomy("--- Running rule haciendaMonitor ---");
   static int idleHaciendas = -1;
   
   if (idleHaciendas < 0)
   {
      idleHaciendas = xsArrayCreateBool(10, false, "Idle haciendas");
   }
   
   int haciendaQuery = createSimpleUnitQuery(cUnitTypedeHacienda, cMyID, cUnitStateAlive);
   int numberFound = kbUnitQueryExecute(haciendaQuery);
   
   if (numberFound == 0)
   {
      return;
   }
   
   int numFarmPlans = aiPlanGetNumberByTypeAndVariableType( cPlanGather, cGatherPlanResourceSubType, cAIResourceSubTypeFarm, true);
   int planID = -1;
   int unitID = -1;
   
   for (i = 0; < numberFound)
   {
      xsArraySetBool(idleHaciendas, i, true);
   }
   
   for (i = 0; < numFarmPlans)
   {
      planID = aiPlanGetIDByTypeAndVariableType(cPlanGather, cGatherPlanResourceSubType, cAIResourceSubTypeFarm, true, i);
      
      // Make sure there are no villagers assigned.
      if (aiPlanGetNumberNeededUnits(planID) == 0 && aiPlanGetNumberWantedUnits(planID) == 0 &&
         aiPlanGetNumberMaxUnits(planID) == 0)
      {
         continue;
      }
      
      unitID = kbResourceGetUnit(aiPlanGetVariableInt(planID, cGatherPlanKBResourceID, 0), 0);
      
      for (j = 0; < numberFound)
      {
         if (unitID == kbUnitQueryGetResult(haciendaQuery, j))
         {
            xsArraySetBool(idleHaciendas, j, false);
            break;
         }
      }
   }
   
   static int lastTacticID = cTacticHaciendaCoin;
   static int lastTacticTime = -60000;
   int time = xsGetTime();
   int tacticID = cTacticHaciendaCoin;
   int haciendaID = -1;
   
   if (time - lastTacticTime < 60 * 1000)
   {
      // Don't change too often.
      return;
   }
   
   lastTacticTime = time;
   
   if (xsArrayGetFloat(gResourceNeeds, cResourceFood) > xsArrayGetFloat(gResourceNeeds, cResourceGold))
   {
      tacticID = cTacticHaciendaFood;
   }
   
   for (i = 0; i < numberFound; i++)
   {
      if (xsArrayGetBool(idleHaciendas, i) == false)
      {
         continue;
      }
      haciendaID = kbUnitQueryGetResult(haciendaQuery, i);
      if (aiUnitGetTactic(haciendaID) == tacticID)
      {
         continue;
      }
      aiUnitSetTactic(haciendaID, tacticID);
   }
   /*
   int numberVillagersWanted = 0;
   int tacticID = -1;
   int age = kbGetAge();
   if (age >= cAge3)
   {
      numberVillagersWanted = getSettlerShortfall();
      if (kbGetPopCap() - kbGetPop() <= 0)
      {
         numberVillagersWanted = 0;
      }
   }

   for (i = 0; < numberFound)
   {
      if (xsArrayGetBool(idleHaciendas, i) == false)
      {
         continue;
      }
      if (numberVillagersWanted > 0)
      {
         tacticID = cTacticHaciendaSettler;
         numberVillagersWanted--;
      }
      else
      {
         tacticID = cTacticHaciendaCow;
      }
      aiUnitSetTactic(kbUnitQueryGetResult(haciendaQuery, i), tacticID);
   }
   */
}

//==============================================================================
// sejmTacticMonitor
//==============================================================================
rule sejmTacticMonitor
inactive
minInterval 60
{
   int sejmID = getUnit(cUnitTypedeSejm);
   if (sejmID < 0)
   {
      // Wait for us to build it.
      return;
   }
   
   int sejmTactic = -1;
   switch (getMostNeededResource())
   {
      case cResourceGold:
      {
         debugEconomy("Setting our Sejm to collect: gold.");
         sejmTactic = cTacticPolicyCoin;
         break;
      }
      case cResourceWood:
      {
         debugEconomy("Setting our Sejm to collect: wood.");
         sejmTactic = cTacticPolicyWood;
         break;
      }
      default: // Food.
      {
         debugEconomy("Setting our Sejm to collect: food.");
         sejmTactic = cTacticPolicyFood;
         break;
      }
   }
   
   aiUnitSetTactic(sejmID, sejmTactic);
}