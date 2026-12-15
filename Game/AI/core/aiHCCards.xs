//==============================================================================
/* aiHCCards.xs

   This file manages home city deck building, and choosing the card to send
   when shipment arrives.
*/
//==============================================================================

// Add cards here you want the AI to always pick + send quickly.
bool isImportantUpgradeCard(int tech = -1)
{
   if ((tech == cTechHCMusketeerGrenadierDamageBritish) || (tech == cTechHCMusketeerGrenadierCombatBritish) ||
       (tech == cTechHCInfantryDamageDutch) || (tech == cTechHCInfantryCombatDutch) ||
       (tech == cTechHCBetterBanks) || (tech == cTechDEHCInfantryCombatDanish) ||
       (tech == cTechHCRangedInfantryHitpointsFrench) || (tech == cTechHCHandCavalryHitpointsFrench) ||
       (tech == cTechHCCavalryCombatFrench) || (tech == cTechHCCavalryHitpointsGerman) ||
       (tech == cTechHCCavalryCombatGerman) || (tech == cTechHCUhlanCombatGerman) ||
       (tech == cTechHCJanissaryCombatOttoman) || (tech == cTechHCArtilleryCombatOttoman) ||
       (tech == cTechDEHCHeavyInfHitpointsOttoman) || (tech == cTechHCRangedInfantryDamagePortuguese) ||
       (tech == cTechDEHCHandCombatPortuguese) || (tech == cTechHCRangedInfantryCombatPortuguese) ||
       (tech == cTechDEHCInfantryCombatRussian) || (tech == cTechDEHCKoncerz) ||
       (tech == cTechDEHCSzlachta) || (tech == cTechDEHCPiechota) ||
       (tech == cTechHCXPKnightCombat) || (tech == cTechHCXPInfantryCombatIroquois) ||
       (tech == cTechHCXPInfantryCombatIroquois) || (tech == cTechHCXPCavalryDamageSioux) ||
       (tech == cTechHCXPCavalryCombatSioux) || (tech == cTechDEHCRangedInfDamageInca) ||
       (tech == cTechDEHCRangedInfHitpointsInca) || (tech == cTechDEHCMeleeInfCombatInca) ||
       (tech == cTechDEHCPlatoonFire) || (tech == cTechDEHCContinentalRangers) ||
       (tech == cTechDEHCJesuitInfluence) || (tech == cTechDEHCPorfiriato))
   {
      return true;
   }
   return false;
}

float getUnitCardNetValue(int deck = -1, int index = -1, int tech = -1)
{
   return (aiHCDeckGetCardValuePerResource(deck, index, cResourceWood) +
      aiHCDeckGetCardValuePerResource(deck, index, cResourceFood) +
      aiHCDeckGetCardValuePerResource(deck, index, cResourceGold) +
      aiHCDeckGetCardValuePerResource(deck, index, cResourceInfluence) -
      kbTechCostPerResource(tech, cResourceWood) -
      kbTechCostPerResource(tech, cResourceFood) -
      kbTechCostPerResource(tech, cResourceGold) -
      kbTechCostPerResource(tech, cResourceInfluence));
}

int findBestHCGatherUnit(int baseID = -1)
{
   vector loc = kbBaseGetLocation(cMyID, baseID);
   float dist = kbBaseGetDistance(cMyID, baseID);
   int unitID = getUnitByLocation(cUnitTypeAgeUpBuilding, cMyID, cUnitStateAlive, loc, dist);
   if (unitID < 0)
   {
      unitID = getUnitByLocation(cUnitTypeHCGatherPointPri1, cMyID, cUnitStateAlive, loc, dist);
   }
   if (unitID < 0)
   {
      unitID = getUnitByLocation(cUnitTypeHCGatherPointPri2, cMyID, cUnitStateAlive, loc, dist);
   }
   if (unitID < 0)
   {
      unitID = getUnitByLocation(cUnitTypeHCGatherPointPri3, cMyID, cUnitStateAlive, loc, dist);
   }
   return unitID;
}

bool addCardToDeck(int deckIndex = -1, int cardIndex = -1)
{
   if (aiHCDeckAddCardToDeck(deckIndex, cardIndex) == true)
   {
      debugHCCards("Adding card to deck: " + kbGetTechName(aiHCCardsGetCardTechID(cardIndex)));
      return true;
   }
   aiEchoWarning("WARNING failed adding card to deck: " + kbGetTechName(aiHCCardsGetCardTechID(cardIndex)));
   return false;
}

//==============================================================================
// buyCards
// We create deck for the AI to use here.
//==============================================================================
rule buyCards
inactive
highFrequency // Run every frame until it's disabled.
{
   static int pass = 0; // Pass 0: init arrays. Pass 2+: create deck.
   
   static int cardStates = -1;          // Array used for storing the "state" of a card.
   const int cCardStateUnavailable = 0; // Never evaluate these.
   const int cCardStateAvailable = 1;   // Give these a priority, only useful for crates + upgrades.
   const int cCardStateInDeck = 2;      // Skip these when building a deck since they're already in the deck.
   static int cardPriorities = -1;      // Array used for storing priorities to determine which crate/upgrade cards to put into the deck.
   static int unitCardValue = -1;       // Array used for storing the value of unit shipment cards.
   static int unitCardCost = -1;        // Array used for storing the cost of unit shipment cards.
   static int unitCardShippedUnit = -1; // Array used for storing the shipped unit the unit shipment cards.
   static int cardFlags = -1;           // Array used for storing the flags of each card.
   int totalCardCount = aiHCCardsGetTotal();
   static int numCardsProcessed = 0;
   int startingResources = aiGetGameStartingResources();
   float totalValueCurrent = 0.0;
   float totalCostCurrent = 0.0;
   
   switch (pass)
   {
      case 0: // Init arrays, here we assign a priority to each card (only useful for crates/upgrades).
              // We later build a deck based on these priorities.
      {
         if (numCardsProcessed == 0) // First run.
         {
            cardStates = xsArrayCreateInt(totalCardCount, 0, "Card states");
            cardPriorities = xsArrayCreateInt(totalCardCount, 0, "Card priorities");
            unitCardValue = xsArrayCreateInt(totalCardCount, -9999, "Unit card values");
            unitCardCost = xsArrayCreateInt(totalCardCount, -9999, "Unit card costs");
            unitCardShippedUnit = xsArrayCreateInt(totalCardCount, -1, "Unit shipped by card");
            cardFlags = xsArrayCreateInt(totalCardCount, 0, "Card flags");
         }
         
         int startingCardIndex = numCardsProcessed; // We do several passes so fetch where we left off last time.
         int tech = -1; // The techtreey.xml tech the card belongs to.
         int cardAgePreReq = -1;
         int cardPriority = 0;
         int currentCardFlags = 0;
         int unit = -1;
         bool exclude = false;  // If this is true the card will be set to state unavailable.
         int cardSendCount = 0; // -1 Is infinite uses, above 0 indicates how many time it can be sent.
         int crateResourceValue = 0;
         int numNatives = getGaiaUnitCount(cUnitTypeNativeSocket);
         for (i = startingCardIndex; < totalCardCount) // Loop through each card.
         {
            tech = aiHCCardsGetCardTechID(i);
            
            // Let's see if the card we've found can actually be obtained by us.
            if (aiHCCardsIsCardBought(i) == true) // This checks if this card is enabled for us.
            {
               xsArraySetInt(cardStates, i, cCardStateAvailable);
            }
            else
            {
               // This will fire for all revolution cards that must be defined inside of the main HC and thus we pick them up here.
               // It will also pick up on cards that are defined in the HC but not actually enabled (bugged data basically).
               debugHCCards("This card is defined but can't be selected for our deck: " + kbGetTechName(tech) + ".");
               xsArraySetInt(cardStates, i, cCardStateUnavailable); // We will ignore this card from now on.
               numCardsProcessed++;
               continue;
            }
            
            // WARNING, this only picks up the first unit listed inside the techtreey.xml tech,
            // so shipments with 2+ units aren't handled properly by this since we only fetch the first one.
            unit = aiHCCardsGetCardUnitType(i);
            // Remove units added to all cards sometimes.
            if ((unit == cUnitTypedeCrateSpanishGold) || (unit == cUnitTypeypSettlerIndian))
            {
               unit = -1;
            }
            currentCardFlags = aiHCCardsGetCardFlags(i);
            cardAgePreReq = aiHCCardsGetCardAgePrereq(i);
            cardSendCount = aiHCCardsGetCardCount(i);
            
            //=============
            // There are a lot of cards we just don't want to send (or can't for some reason), exclude them here.
            // We for example don't want to upgrade our Explorer since we often don't actively use him.
            //=============
            switch (cMyCiv)
            {
               case cCivBritish:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCExplorerBritish) || (tech == cTechDEHCTheaters) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCRoyalDecreeBritish) ||
                     (tech == cTechHCXPAgents) || (tech == cTechHCAdmirality) ||
                     (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechHCXPImprovedGrenades) || (tech == cTechHCMercenaryLoyalty) ||
                     (tech == cTechHCShipSettlers5) || (tech == cTechDEHCHireWhalingCrew2) ||
                     // Age4.
                     (tech == cTechHCHouseEstates) || (tech == cTechHCHeavyFortifications));
                  break;
               }
               case cCivDutch:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechHCNativeTreaties) || (tech == cTechHCAdmirality) ||
                     (tech == cTechHCRoyalDecreeDutch) || (tech == cTechHCXPAgents) ||
                     (tech == cTechDEHCTheaters) || (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechDEHCFlemishRevolution) || (tech == cTechDEHCHandMortar) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechDEHCMercenaryArmyDutch) ||
                     (tech == cTechHCFrontierDefenses2) || (tech == cTechDEHCHireWhalingCrew2) ||
                     (tech == cTechHCTextileMills) || // Exclude this gold upgrade since we already have Banks.
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCHeavyFortifications) ||
                     (tech == cTechDEHCBelgianRevolution) || (tech == cTechDEHCSeventeenProvinces));
                  break;
               }
               case cCivFrench:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCExplorerFrench) || (tech == cTechHCRoyalDecreeFrench) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCAdmirality) ||
                     (tech == cTechDEHCTheaters) || (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechHCXPTirailleurs) || (tech == cTechHCXPAssassins) ||
                     (tech == cTechHCMercenaryLoyalty) ||
                     // Age4.
                     (tech == cTechDEHCShipBalloonsFrench) || (tech == cTechHCShipPikemen3) ||
                     (tech == cTechHCHeavyFortifications) || (tech == cTechHCShipCrossbowmen3));
                  break;
               }
               case cCivGermans:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCShipSettlerWagons2) || (tech == cTechDEHCNurembergGunsmiths) ||
                     (tech == cTechHCPalatineSettlements) || (tech == cTechHCRoyalDecreeGerman) ||
                     (tech == cTechHCXPAgents) || (tech == cTechHCAdmiralityGerman) ||
                     (tech == cTechDEHCWitchHunt) || (tech == cTechHCNativeTreatiesGerman) ||
                     (tech == cTechDEHCHireWhalingCrew1) ||
                     // Have to exclude these crates manually...
                     (tech == cTechHCShipFoodCrates2German) || (tech == cTechHCShipWoodCrates2German) ||
                     (tech == cTechHCShipCoinCrates2German) ||
                     // Age3.
                     (tech == cTechDEHCGermanChevaulegers) || (tech == cTechHCGermantownFarmers) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechHCMercenaryCombatGerman) ||
                     (tech == cTechDEHCMercenaryCampsGerman) || (tech == cTechDEHCHandMortarGerman) ||
                     // Age4.
                     (tech == cTechHCShipCrossbowmen4German) || (tech == cTechHCShipCrossbowmen5German) ||
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechDEHCDeathRide));
                  break;
               }
               case cCivOttomans:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechHCBattlefieldConstruction) || (tech == cTechHCRoyalDecreeOttoman) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     // Age3.
                     (tech == cTechHCMosqueConstruction) || (tech == cTechDEHCYildizAgents) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechDEHCHandMortarOttoman) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCNativeTreaties));
                  break;
               }
               case cCivPortuguese:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCShipBandeirantes) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechHCRoyalDecreePortuguese) ||(tech == cTechHCXPAgents) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechHCDonatarios) || (tech == cTechHCSpawnFishingBoats) ||
                     (tech == cTechHCImprovedWallsTeam) || (tech == cTechHCMercenaryLoyalty) ||
                     (tech == cTechDEHCHandMortar) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCShipPikemen3) ||
                     (tech == cTechHCXPRangefinding) || (tech == cTechHCHeavyFortifications));
                  break;
               }
               case cCivRussians:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCNativeTreaties) || (tech == cTechHCCheapHealersTeam) ||
                     (tech == cTechHCXPSevastopol) || (tech == cTechHCRoyalDecreeRussian) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechHCXPSuvorovReforms) || (tech == cTechHCRansack) ||
                     (tech == cTechHCBlockhouseCannon) || (tech == cTechHCXPAssassins) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechDEHCBashkirRebellion) ||
                     (tech == cTechDEHCHandMortar) || (tech == cTechDEHCSovnya) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechDEHCMilyutinReforms) ||
                     (tech == cTechHCHeavyFortifications) || (tech == cTechHCShipStrelets3) ||
                     (tech == cTechHCShipStrelets4));
                  break;
               }
               case cCivSpanish:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCXPTercioTactics) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechHCRoyalDecreeSpanish) || (tech == cTechDEHCHouseOfTrastamara) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     // Age3.
                     (tech == cTechDEHCMarvelousYear) || (tech == cTechDEHCNewSpainViceroyalty) ||
                     (tech == cTechHCColonialEstancias) || (tech == cTechHCXPAssassins) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechDEHCHandMortar) ||
                     (tech == cTechHCShipSettlers2) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCHeavyFortifications) ||
                     (tech == cTechHCShipPikemen5) || (tech == cTechHCShipCrossbowmen3));
                  break;
               }
               // The War Chiefs.
               case cCivXPAztec:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechHCXPAdvancedScouts) || (tech == cTechHCXPSilentStrike) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCXPCheapWarHuts) ||
                     // Age3.
                     (tech == cTechHCXPWarChiefAztec2) || (tech == cTechDEHCRitualGladiators) ||
                     (tech == cTechHCXPAgrarianWays) || (tech == cTechHCXPAztecMining) ||
                     // Age4.
                     (tech == cTechHCXPKinshipTies) || (tech == cTechHCXPPioneers2) ||
                     (tech == cTechHCHeavyFortifications) || (tech == cTechDEHCSkullWall) ||
                     (tech == cTechDEHCChichimecaRebellion) || (tech == cTechHCXPOldWaysAztec));
                  break;
               }
               case cCivXPIroquois:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechHCXPAdvancedScouts) || (tech == cTechHCXPWarChiefIroquois2) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCXPWarHouses) ||
                     (tech == cTechHCXPBattlefieldConstructionIroquois) ||
                     // Age3.
                     (tech == cTechHCXPAgrarianWays) || (tech == cTechHCXPIroquoisWoodworking) ||
                     (tech == cTechHCXPNationalUnity) ||
                     // Age4.
                     (tech == cTechDEHCExtensiveFortificationsWarchief) ||
                     (tech == cTechHCXPKinshipTies) || (tech == cTechHCXPOldWaysIroquois));
                  break;
               }
               case cCivXPSioux:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCXPAdvancedScouts) || (tech == cTechHCXPEveningStar) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCXPAggressivePolicy) ||
                     (tech == cTechDEHCCampMovements) ||
                     // Age3.
                     (tech == cTechHCXPWarChiefSioux2) || (tech == cTechHCXPNomadicExpansion) ||
                     // Age4.
                     (tech == cTechHCXPWarChiefSioux3) || (tech == cTechHCXPMarauders) ||
                     (tech == cTechHCXPPioneers2) || (tech == cTechDEHCExtensiveFortificationsWarchief) ||
                     (tech == cTechHCXPKinshipTies) || (tech == cTechHCXPOldWaysSioux) ||
                     (tech == cTechHCXPCommandSkill));
                  break;
               }
               // The Asian Dynasties.
               case cCivChinese:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechYPHCShipVillageWagon2) || (tech == cTechYPHCChineseMonkMakeDisciple) ||
                     (tech == cTechYPHCBannerReforms) || (tech == cTechYPHCVillageShooty) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCHireWhalingCrew1) ||
                     (tech == cTechYPHCWokouChinese1) ||
                     // Age3.
                     (tech == cTechYPHCSpawnLivestock2) || (tech == cTechYPHCNativeTradeTax) ||
                     (tech == cTechYPHCGreatWall) || (tech == cTechypHCConsulateRelations) ||
                     (tech == cTechYPHCSpawnSaigaHerd) ||(tech == cTechHCMercenaryLoyalty) ||
                     // Age4.
                     (tech == cTechYPHCSpawnMigrants1) || (tech == cTechYPHCShipShaolinMaster) ||
                     (tech == cTechYPHCWokouChinese2) || (tech == cTechYPHCWokouChinese3));
                  break;
               }
               case cCivIndians:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechYPHCTheRaj) || (tech == cTechYPHCCalltoArms1) ||
                     (tech == cTechYPHCBattlefieldConstruction) || (tech == cTechYPHCGrazing) ||
                     (tech == cTechYPHCArmedFishermenIndians) || (tech == cTechYPHCAdmiralityIndians) ||
                     (tech == cTechYPHCWokouIndians1) || (tech == cTechYPHCWokouIndians2) ||
                     // Age3.
                     (tech == cTechYPHCIndianMonkFrighten) || (tech == cTechYPHCNativeTradeTaxIndians) ||
                     (tech == cTechypHCConsulateRelationsIndians) || (tech == cTechDEHCExportTradeIndians) ||
                     (tech == cTechYPHCMercenaryLoyaltyIndians) || (tech == cTechYPHCWokouIndians3Double) ||
                     (tech == cTechYPHCShipWoodCrates3Indians) || (tech == cTechYPHCShipCoinCrates3Indians) ||
                     // Age4.
                     (tech == cTechYPHCSepoyRebellion)
                     );
                  break;
               }
               case cCivJapanese:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechYPHCZenDiet) || (tech == cTechYPHCArmedFishermenJapanese) ||
                     (tech == cTechHCAdmirality) || (tech == cTechYPHCAtonementJapanese) ||
                     (tech == cTechDEHCHireWhalingCrewJapanese) || (tech == cTechYPHCWokouJapanese1) ||
                     // Age3.
                     (tech == cTechYPHCJapaneseMonkRangeAura) || (tech == cTechYPHCSamuraiSpeed) ||
                     (tech == cTechYPHCNativeTradeTax) || (tech == cTechypHCConsulateRelations) ||
                     (tech == cTechYPHCPeacetimeFishing) || (tech == cTechHCMercenaryLoyalty) ||
                     // Age4.
                     (tech == cTechYPHCWokouJapanese2) || (tech == cTechYPHCWokouJapanese3) ||
                     (tech == cTechYPHCRedSealShip) || (tech == cTechDEHCFortySevenRonin));
                  break;
               }
               // Definitive Edition.
               case cCivDEInca:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechHCNativeTreaties) || (tech == cTechDEHCArmedFishermenInca) ||
                     (tech == cTechDEHCChinchillas) ||
                     // Age3.
                     (tech == cTechDEHCTempleOfMamaKilla) || (tech == cTechDEHCCloudWarriors) ||
                     (tech == cTechHCXPAgrarianWays) || (tech == cTechDEHCImperialUnity) ||
                     (tech == cTechDEHCCloudFortresses) || (tech == cTechDEHCAutarky) ||
                     // Age4.
                     (tech == cTechDEHCChiribayaDogs) ||(tech == cTechDEHCWarChiefInca2) ||
                     (tech == cTechHCXPKinshipTies) || (tech == cTechDEHCTupacRebellion) ||
                     (tech == cTechDEHCHeavyFortificationsInca));
                  break;
               }
               case cCivDESwedish:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechDEHCEngelsbergIronworks) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechDEHCRoyalDecreeSwedish) || (tech == cTechHCXPAssassins) || 
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCHireWhalingCrew1) ||
                     (tech == cTechDEHCTheaters) || (tech == cTechDEHCHakkapelitMarch) ||
                     // Age3.
                     (tech == cTechDEHCDalecarlianRebellion) || (tech == cTechHCShipGrenadiers1) ||
                     (tech == cTechHCUnlockFort) || (tech == cTechHCMercenaryLoyalty) || // Exclude these Forts so we always get Kalmar.
                     (tech == cTechDEHCHandMortar) || (tech == cTechDEHCSamiAllies1) ||
                     (tech == cTechDEHCCaseShot) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCShipPikemen5) ||
                     (tech == cTechHCHeavyFortifications) || (tech == cTechHCXPUnlockFort2) || 
                     (tech == cTechDEHCGermanMercenaryContracts) || (tech == cTechDEHCArchipelagoFleet) ||
                     (tech == cTechDEHCSoldierTorps) || (tech == cTechDEHCNorthernForests));
                  break;
               }
               case cCivDEAmericans:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechDEHCImmigrantsScottish) || (tech == cTechDEHCGeneralAmericans) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechHCXPAgents) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCHireWhalingCrew1) ||
                     // Age3.
                     (tech == cTechDEHCUSMarines) || (tech == cTechDEHCHireWhalingCrew2) ||
                     // Age4.
                     (tech == cTechDEHCImmigrantsBritish) || (tech == cTechDEHCMissouriRiverExpeditions) ||
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechDEHCShipQuakerGunsTeam) ||
                     (tech == cTechDEHCIndianFriendship) || (tech == cTechHCHeavyFortificationsUS) ||
                     (tech == cTechDEHCKosciuszkoFortifications) || (tech == cTechDEHCMinutemenCompanies) ||
                     (tech == cTechDEHCPoker) || (tech == cTechDEHCLegionWashington));
                  break;
               }
               case cCivDEHausa:
               {
                  exclude = 
                     // Age1.
                     ((tech == cTechDEHCShipVillagers1Repeat) ||
                     // Age2.
                     (tech == cTechDEHCZazzauCavalry) || (tech == cTechDEHCTsetseSabotage) ||
                     (tech == cTechDEHCTimbuktu) || (tech == cTechDEHCKatsinaFortifications) ||
                     (tech == cTechDEHCMassLeviesAfrican) || (tech == cTechDEHCShipGriots1) ||
                     // Age3.
                     (tech == cTechDEHCBerberNomads) ||(tech == cTechDEHCShipVillagersGriots) ||
                     (tech == cTechDEHCMassinaMadrasahs) || (tech == cTechDEHCGatekeepers) ||
                     (tech == cTechDEHCMaguzawa) || (tech == cTechDEHCOutlawsHausa) ||
                     // Age4.
                     (tech == cTechDEHCHabbanaya) || (tech == cTechDEHCFulaniInvasion) ||
                     (tech == cTechDEHCSokotoChronicle) || (tech == cTechDEHCKororofaConfederacy) ||
                     (tech == cTechDEHCDodoCult) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechDEHCShipGriots2) || (tech == cTechDEHCHeavyFortificationsAfrican) ||
                     (tech == cTechDEHCAncientKanoWalls));
                  break;
               }
               case cCivDEEthiopians:
               {
                  exclude =
                     // Age2. 
                     ((tech == cTechDEHCMassLeviesAfrican) ||
                     // Age3.
                     (tech == cTechDEHCBalambaras) || (tech == cTechDEHCLandSea) ||
                     // Age4.
                     (tech == cTechDEHCEraChaos) || (tech == cTechDEHCGeez) ||
                     (tech == cTechHCNativeTreaties) || (tech == cTechDEHCHeavyFortificationsAfrican));
                  break;
               }
               case cCivDEMexicans:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechDEHCChipotles) || (tech == cTechDEHCObservers) ||
                     (tech == cTechDEHCPlanTacubaya) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechDEHCPresidios) || (tech == cTechDEHCRoyalDecreeMexican) ||
                     (tech == cTechHCAdmirality) ||
                     // Age3.
                     (tech == cTechDEHCLeatherSoldiers) || (tech == cTechDEHCPlanCasaMata) ||
                     (tech == cTechDEHCPlanTuxtepec) ||(tech == cTechHCXPAssassins) ||
                     (tech == cTechDEHCNinosHeroes) || (tech == cTechDEHCMexicanStandoff) ||
                     // Age4.
                     (tech == cTechDEHCSanMarcosFair) || (tech == cTechHCXPAdvancedBalloon) ||
                     (tech == cTechDEHCRefurbishedFirearms) || (tech == cTechDEHCManOfDestiny) ||
                     (tech == cTechDEHCPlanVeracruz) || (tech == cTechDEHCPlanAyutla) ||
                     (tech == cTechDEHCPlanMiramare) || (tech == cTechDEHCCharreada) ||
                     (tech == cTechDEHCIndianFriendshipMexican) || (tech == cTechDEHCHidalgoLand) ||
                     (tech == cTechHCHeavyFortificationsUS) || (tech == cTechDEHCCampecheFortifications) ||
                     (tech == cTechDEHCHabaneroPeppers));
                  break;
               }
               case cCivDEMaltese:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechDEHCTripToJerusalem) || (tech == cTechDEHCKnightsBodrum) ||
                     (tech == cTechDEHCPapalDecreeDissolveTemplars) || (tech == cTechDEHCHospitality) ||
                     (tech == cTechDEHCEarlyFort) || (tech == cTechDEHCDepotWagons) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     // Age3.
                     (tech == cTechDEHCKnightsRhodes) || (tech == cTechHCXPShipPetards1) ||
                     (tech == cTechHCXPAssassins) || (tech == cTechHCMercenaryLoyalty) ||
                     (tech == cTechDEHCWallGuns) || (tech == cTechDEHCFireTowers) ||
                     // Age4.
                     (tech == cTechHCShipPikemen3Spanish) || (tech == cTechHCShipPikemen5) ||
                     (tech == cTechHCShipCrossbowmen5) || (tech == cTechHCShipCrossbowmen3) ||
                     (tech == cTechDEHCFlintlockRockets) || (tech == cTechHCHeavyFortifications) ||
                     (tech == cTechDEHCKnightsMalta) || (tech == cTechHCXPAdvancedBalloon));
                  break;
               }
               case cCivDEItalians:
               {
                  exclude =
                     // Age2. 
                     ((tech == cTechDEHCUffizi) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechDEHCRoyalDecreeItalians) || (tech == cTechDEHCImprovedGalleassAbilities) ||
                     (tech == cTechHCAdmirality) || (tech == cTechDEHCTheaters) ||
                     (tech == cTechDEHCVenetianArsenal) ||
                     // Age3.
                     (tech == cTechDEHCGondolas) || (tech == cTechDEHCHandMortar) ||
                     (tech == cTechHCXPAssassins) || (tech == cTechHCMercenaryLoyalty) ||
                     (tech == cTechDEHCPapalArsenal) || (tech == cTechDEHCRoundelAttack) ||
                     (tech == cTechDEHCAdvancedLombard) || (tech == cTechDEHCFreemasonry) ||
                     (tech == cTechHCShipGrenadiers1) || 
                     // Age4.
                     (tech == cTechHCHeavyFortifications) || (tech == cTechDEHCUsury) ||
                     (tech == cTechHCXPAdvancedBalloon));
                  break;
               }
               case cCivDEDanish:
               {
                  exclude =
                     // Age2.
                     ((tech == cTechDEHCTychosObservatory) || (tech == cTechHCShipSettlers2) ||
                     (tech == cTechDEHCLockbows) || (tech == cTechHCXPAgents) ||
                     (tech == cTechDEHCTheaters) || (tech == cTechHCAdmirality) ||
                     (tech == cTechDEHCHireWhalingCrew1) || (tech == cTechHCNativeTreaties) ||
                     (tech == cTechDEHCRoyalDecreeDanish) ||
                     // Age3.
                     (tech == cTechDEHCBornholmMarines) || (tech == cTechDEHCHandMortar) ||
                     (tech == cTechHCMercenaryLoyalty) || (tech == cTechDEHCHireWhalingCrew2) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechDEHCSchumacherRockets) ||
                     (tech == cTechDEHCRoyalGuardsDanish) || (tech == cTechHCHeavyFortifications) ||
                     (tech == cTechHCShipPikemen3Spanish) || (tech == cTechHCShipCrossbowmen5));
                  break;
               }
               case cCivDEPolish:
               {
                  exclude = 
                     // Age2.
                     ((tech == cTechDEHCRidersApocalypse) || (tech == cTechDEHCRoyalDecreePolish) ||
                     (tech == cTechHCAdmirality) ||
                     // Age3.
                     (tech == cTechHCXPAssassins) || (tech == cTechHCMercenaryLoyalty) ||
                     // Age4.
                     (tech == cTechHCXPAdvancedBalloon) || (tech == cTechHCHeavyFortifications) ||
                     (tech == cTechDEHCAdvancedSejm) || (tech == cTechDEHCScaleSettlers2) ||
                     (tech == cTechDEHCShipSaltMineWagonPolish));
                  break;
               }
               default: // Fallback, just in case we don't have anything specific to exclude.
               {
                  aiEchoWarning("Running deck building logic but the civ isn't specifically handled.");
                  exclude = false;
                  break;
               }
            }

            if (exclude == true)
            {
               debugHCCards("Excluded " + kbGetTechName(tech) + " manually.");
            }
            
            if (exclude == false)
            {
               // We don't want herdables nor healers (allow Warrior Priests) nor Spies
               // nor Trading Post Wagons (when not an upgrade) nor nor Petards, nor Dojos.
               if ((kbProtoUnitIsType(cMyID, unit, cUnitTypeHerdable) == true && civIsAfrican() == false) ||
                  (kbProtoUnitIsType(cMyID, unit, cUnitTypeAbstractHealer) == true && unit != cUnitTypexpMedicineManAztec) ||
                  (unit == cUnitTypexpSpy) || (unit == cUnitTypedeSpyOttoman) ||
                  (((currentCardFlags & cHCCardFlagUnitUpgrade) == 0) && (unit == cUnitTypeypTradingPostWagon ||
                  unit == cUnitTypedeTradingPostWagon) || (unit == cUnitTypeTradingPostTravois)) ||
                  (unit == cUnitTypexpPetard) || (unit == cUnitTypexpPetardNitro) || (unit == cUnitTypeYPDojoWagon))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because it sends a unit we don't want.");
               }
            }
            
            if (exclude == false)
            {
               // We can only send these cards (boats) if we have a water spawn flag.
               if ((gHaveWaterSpawnFlag == false) && (unit >= 0) && ((currentCardFlags & cHCCardFlagWater) == cHCCardFlagWater))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because it's naval and we have no naval spawn flag.");
               }
            }
            
            if (exclude == false)
            {
               // It makes no sense to send Villagers / resource crates / trickles / Banks / gathering upgrades
               // when we're starting with such high resources.
               if (((startingResources == cGameStartingResourcesInfinite) || (startingResources == cGameStartingResourcesUltra)) &&
                  (((currentCardFlags & cHCCardFlagVillager) == cHCCardFlagVillager) ||
                  ((currentCardFlags & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate) ||
                  ((currentCardFlags & cHCCardFlagTrickleGold) == cHCCardFlagTrickleGold) ||
                  ((currentCardFlags & cHCCardFlagTrickleWood) == cHCCardFlagTrickleWood) ||
                  ((currentCardFlags & cHCCardFlagTrickleFood) == cHCCardFlagTrickleFood) ||
                  ((currentCardFlags & cHCCardFlagGatherRate) == cHCCardFlagGatherRate) ||
                  (kbTechAffectsUnit(tech, cUnitTypeAbstractVillager) == true) ||
                  (kbTechAffectsUnit(tech, cUnitTypeAbstractFishingBoat) == true) ||
                  (unit == cUnitTypeBankWagon)))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because we're on high starting resources and this is eco.");
               }
            }
            
            if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivXPIroquois) && (exclude == false))
            {
               if (((currentCardFlags & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate) &&
                  ((currentCardFlags & cHCCardFlagTeam) == 0) &&
                  // Some resource crate cards are special and deliver fewer resources, don't exclude those.
                  (tech != cTechDEHCPalaceAmina) &&
                  (tech != cTechDEHCFasilidesCastle) &&
                  (tech != cTechDEHCSeasonalLaborTeam) &&
                  (tech != cTechDEHCMexicanMint) &&
                  (tech != cTechHCXPSpanishGold) &&
                  (tech != cTechDEHCUSExpedition) &&
                  (tech != cTechDEHCLumberMills))
               {
                  // Don't bother with the weaker (600) Commerce Age resource crate cards.
                  // This also excludes Exploration crates but we didn't want those anyway.
                  crateResourceValue = aiHCCardsGetCardValuePerResource(i, cResourceWood) +
                     aiHCCardsGetCardValuePerResource(i, cResourceFood) +
                     aiHCCardsGetCardValuePerResource(i, cResourceGold) +
                     aiHCCardsGetCardValuePerResource(i, cResourceInfluence);
                  if (crateResourceValue < (cMyCiv == cCivIndians ? 800 : 700)) // Account for the free Villager bumping the value.
                  {
                     exclude = true;
                     debugHCCards("Excluded " + kbGetTechName(tech) + " because it's a crate that sends too little.");
                  }
               }
            }
            
            if (exclude == false)
            {
               // Don't get any Fort cards when we're not allowed to build those.
               if ((unit == cUnitTypeFortWagon) && (cvOkToBuildForts == false))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because it sends a Fort and we're not allowed those via cv.");
               }
               if ((btOffenseDefense >= 0.0) &&
                  (tech == cTechDEHCExtensiveFortificationsEuropean))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because our btOffenseDefense is offense orientated.");
               }
            }
            
            if (exclude == false)
            {
               // Infinite cards in age 1 are just very bad to have.
               if ((cardAgePreReq == cAge1) && (cardSendCount < 0) && (tech != cTechDEHCShipVillagersAbunRepeat) &&
                  (tech != cTechDEHCShipVillagers1Repeat)) // Hausa and Ethiopians have age 1 Villager cards on infinite.
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because it's an infinite card in Exploration.");
               }
            }

            if (exclude == false)
            {
               // Yes this also buffs native sites, but we don't care so much about those.
               if (gNumberTradeRoutes == 0 && ((tech == cTechDEHCIndianTradeEthiopia) || (tech == cTechHCAdvancedTradingPost) ||
                  (tech == cTechDEHCAdvancedTambos)))
               {
                  exclude = true;
                  debugHCCards("Excluded " + kbGetTechName(tech) + " because it buffs trade routes of which this map has none.");
               }
            }

            if (exclude == false && unit == cUnitTypeCoveredWagon && cardAgePreReq == cAge4)
            {
               exclude = true;
               debugHCCards("Excluded " + kbGetTechName(tech) + " because it ships Covered Wagons in Industrial which we don't like.");
            }
            
            if (exclude == true) // Clearly this card is very bad!
            {
               xsArraySetInt(cardStates, i, cCardStateUnavailable);
               numCardsProcessed++;
               continue;
            }
            
            //=============
            // We actually want this card!
            // We only need to calculate a priority for upgrades and crates, units are prioritized based on value calculations.
            // All upgrades/crates start out on priority 3 and can be increased by RNG.
            //=============
            
            // Randomly give a boost between 0 and 3!!!!!!!!!!!!!!!!!!!!!
            cardPriority = 0 + aiRandInt(4);
            
            // Now based on btBiasNative we adjust the prio of some cards. Only bump cards that aren't in the Exploration Age.
            if ((tech == cTechHCXPBloodBrothers) || (tech == cTechHCXPBloodBrothersGerman) ||
               (tech == cTechHCNativeWarriors) || (tech == cTechHCNativeWarriorsGerman) ||
               (tech == cTechHCWildernessWarfare) || (tech == cTechHCNativeCombat) ||
               (tech == cTechYPHCNativeTradeTax) || (tech == cTechYPHCNativeTradeTaxIndians) ||
               (tech == cTechYPHCNativeLearning) || (tech == cTechYPHCNativeLearningIndians) ||
               (tech == cTechYPHCNativeDamage) || (tech == cTechYPHCNativeDamageIndians) ||
               (tech == cTechYPHCNativeHitpoints) || (tech == cTechYPHCNativeHitpointsIndians) ||
               (tech == cTechYPHCNativeIncorporation) || (tech == cTechYPHCNativeIncorporationIndians) ||
               (tech == cTechHCXPBlackArrow) || (tech == cTechHCNativeChampionsDutchTeam) ||
               (tech == cTechDEHCShotgunMessengers) || (tech == cTechDEHCSahelianKingdoms) ||
               (tech == cTechHCXPWarHutTrainingIroquois) || (tech == cTechDEHCLoyalWarriors))
            {
               // Raise priority of native related cards when we have a native bias otherwise reduce it.
               if (btBiasNative >= 0.5)
               {
                  cardPriority++;
               }
               else
               {
                  cardPriority--;
               }
               if (numNatives == 0) // Don't ever pick it.
               {
                  cardPriority = 0;
               }
            }
            
            // Now based on btBiasTrade we adjust the prio of some cards. We can bump specific Exploration Age cards here.
            if ((tech == cTechDEHCIndianTradeEthiopia) || (tech == cTechHCAdvancedTradingPost) ||
               (tech == cTechDEHCAdvancedTambos))
            {
               // Raise priority of trade related cards when we have a trade bias otherwise reduce it.
               if (btBiasTrade >= 0.5)
               {
                  cardPriority++;
               }
               else
               {
                  cardPriority--;
               }
            }

            if (tech == cTechDEHCExtensiveFortificationsEuropean)
            {
               if (btOffenseDefense <= 0.5)
               {
                  cardPriority += aiRandInt(3);
               }
            }
            
            // We really like these upgrades, but don't force get them.
            if ((cDifficultyCurrent >= cDifficultyHard) &&
               ((tech == cTechHCAdvancedArsenal) || (tech == cTechHCAdvancedArsenalGerman) ||
               (tech == cTechDEHCMilaneseArsenal) || (tech == cTechDEHCSpringfieldArmory) ||
               (tech == cTechHCXPNewWaysIroquois) || (tech == cTechHCXPNewWaysSioux)))
            {
               cardPriority += aiRandInt(4);
            }

            // We REALLY like these upgrades, force get them.
            if (cDifficultyCurrent >= cDifficultyHard && isImportantUpgradeCard(tech) == true)
            {
               cardPriority += 100;
            }
			
			// AotW Raise priority of civ specific important cards.
			if ((cMyCiv == cCivCherokeeMain) &&
                ((tech == cTechHCCherokeeBisonSpirit) || (tech == cTechHCCherokeeHuntingCampfires)))
            {
               cardPriority += 10;
            }
			
			if ((cMyCiv == cCivMoroccans) &&
                (tech == cTechHCMoroccansArganOilTrade))
            {
               cardPriority += 10;
            }
			
			if ((cMyCiv == cCivCharrua) &&
                (tech == cTechHCCharruaBattleOfSalsipuedes))
            {
               cardPriority += 10;
            }
			
			if ((cMyCiv == cCivCalusa) &&
                (tech == cTechHCCalusaGuerillaWars))
            {
               cardPriority += 10;
            }
			
			if ((cMyCiv == cCivFinnish) &&
                ((tech == cTechHCFinnishKuksa) || (tech == cTechHCFinnishShipSamiVillagers1) || (tech == cTechHCFinnishShipSamiVillagers2)))
            {
               cardPriority += 100;
            }
			
			if ((cMyCiv == cCivFinnish) &&
                ((tech == cTechHCShipSettlers1) || (tech == cTechHCShipSettlers2) || (tech == cTechHCShipSettlers3) || (tech == cTechHCShipSettlers4) || (tech == cTechHCShipSettlers5)))
            {
               cardPriority -= 100;
            }
			
			if ((cMyCiv == cCivRomanians) &&
                (tech == cTechHCRomaniansOastaeCaeMare))
            {
               cardPriority -= 100;
            }
			
			if ((cMyCiv == cCivBurgundians) &&
                (tech == cTechHCBurgundiansFlemishRevolution))
            {
               cardPriority += 10;
            }

            bool highUnitValue = false;
            // We REALLY like these unit shipments, force get them.
            if ((cDifficultyCurrent >= cDifficultyHard) &&
               (tech == cTechHCXPShipMedicineMen2Aztec) || (tech == cTechHCShipFalconets2) ||
               (tech == cTechHCShipFalconets3) || (tech == cTechHCShipFalconets2German) ||
               (tech == cTechHCShipGreatBombards2) || (tech == cTechYPHCShipBerryWagon2) ||
               (tech == cTechYPHCShipGroveWagonIndians2) || (tech == cTechHCXPBankWagon) ||
               (tech == cTechHCShipOrganGuns1))
            {
               cardPriority += 100;
               highUnitValue = true;
            }

            if (cardPriority < 0) // Can't ever happen I guess.
            {
               cardPriority = 0;
            }
            else if (cardPriority > 10)
            {
               cardPriority = 10;
            }
            
            debugHCCards("We gave card: " + kbGetTechName(tech) + " a priority of: " + cardPriority + ".");
            
            // Save the flag of each card.
            xsArraySetInt(cardFlags, i, currentCardFlags);
            
            // If we're dealing with a card that ships a unit we save which unit it ships.
            if (unit >= 0)
            {
               xsArraySetInt(unitCardShippedUnit, i, unit);
            }
            
            // If we're dealing with a unit card that is not TEAM we save a value + cost.
            if (((currentCardFlags & cHCCardFlagMilitary) == cHCCardFlagMilitary) &&
               ((currentCardFlags & cHCCardFlagUnit) == cHCCardFlagUnit) &&
               ((currentCardFlags & cHCCardFlagTeam) == 0) ||
               (tech == cTechHCXPBankWagon)) // Otherwise this card is not picked up as a unit card.
            {
               totalValueCurrent = 0;
               if (highUnitValue == true)
               {
                  totalValueCurrent = 9999.0;
               }
               else
               {
                  totalValueCurrent = aiHCCardsGetCardValuePerResource(i, cResourceWood) +
                  aiHCCardsGetCardValuePerResource(i, cResourceFood) +
                  aiHCCardsGetCardValuePerResource(i, cResourceGold) +
                  aiHCCardsGetCardValuePerResource(i, cResourceInfluence);
               }
               xsArraySetInt(unitCardValue, i, totalValueCurrent);
               debugHCCards("We gave card: " + kbGetTechName(tech) + " a unit card value of: " + totalValueCurrent + ".");
               totalCostCurrent = kbTechCostPerResource(tech, cResourceWood) +
                  kbTechCostPerResource(tech, cResourceFood) +
                  kbTechCostPerResource(tech, cResourceGold) +
                  kbTechCostPerResource(tech, cResourceInfluence);
               xsArraySetInt(unitCardCost, i, totalCostCurrent);
               debugHCCards("We gave card: " + kbGetTechName(tech) + " a unit card cost of: " + totalCostCurrent + ".");
            }
            
            xsArraySetInt(cardPriorities, i, cardPriority);
            numCardsProcessed++;
            // Don't process too many cards at a time, after 7 cards we quit the rule and come back next frame.
            if (i >= startingCardIndex + 7)
            {
               break;
            }
         }
         
         if (numCardsProcessed >= totalCardCount)
         {
            debugHCCards("We've given a priority to each card, next time we will start making a deck!");
            pass = 1; // Make a deck next time.
         }
         break;
      }
      default: // Make deck.
      {
         static bool initializedDeck = false;
         if (initializedDeck == false)
         {
            debugHCCards("Making deck");
            if (gSPC == true)
            {
               gDefaultDeck = aiHCDeckCreate("The SPC AI Deck");
               debugHCCards("Using deck at index: " + gDefaultDeck);
            }
            else
            {
               // In non spc games, the game will make an empty deck for AI's at index 0.
               gDefaultDeck = 0;
               debugHCCards("Using deck at index: " + gDefaultDeck);
            }
            debugHCCards("Starting the deck building process");
            initializedDeck = true;
         }
         
         static int cardsRemaining = 25; // Standard deck size.
         if ((cardsRemaining == 25) && ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans)))
         {
            cardsRemaining = 21; // Reduced deck size for USA / MX.
         }
         // Keep track of how many cards we have in these ages.
         static int cardsInAge1 = 0;
         static int cardsInAge1Or2 = 0;
         static int cardsInAge3 = 0;
         int maxCardsInAge1Or2 = 10; // Set a max for these ages so we can manage our divide.
         int maxCardsInAge3 = 9;
         if ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans))
         {
            maxCardsInAge1Or2 = 9;
            maxCardsInAge3 = 7;
         }
         bool isTeamGame = false;
         if (getAllyCount() > 0)
         {
            isTeamGame = true;
         }
         float totalValueBest = 0.0;
         static int cardsPicked = 0;
         int bestCard = -1;
         int bestCardPriority = -1;
         int currentCardPriority = -1;
         static int toPick = -1;
         static int toPickNaval = 0;
         int compareFlag = 0;
         int age = kbGetAge();
         bool unitHasACost = false;
         int totalValueDifference = 0;
         
         switch (pass)
         {
            //=============
            // This case is all about selecting the starting Villagers (or other cards if no Villagers available)
            // and potentially some very good Exploration cards.
            //=============
            case 1:
            {
               if (toPick < 0) // How many cards can we pick this case.
               {
                  if (cMyCiv == cCivDEHausa)
                  {
                     toPick = 2; // Hausa Kingdom.
                  }
                  else if ((cMyCiv == cCivPortuguese) && (startingResources != cGameStartingResourcesInfinite))
                  {
                     toPick = 2; // Feitorias + economic theory, no Settlers.
                  }
                  else if ((cMyCiv == cCivIncas) && (startingResources != cGameStartingResourcesInfinite))
                  {
                     toPick = 2; // American Allies.
                  }
                  else if ((cMyCiv == cCivFrench) && (startingResources != cGameStartingResourcesInfinite))
                  {
                     toPick = 2; // Economic Theory.
                  }
                  else if ((cMyCiv == cCivDESwedish) && (startingResources != cGameStartingResourcesInfinite))
                  {
                     toPick = 2; // Blueberries.
                  }
                  else if ((cMyCiv == cCivDutch) && (startingResources != cGameStartingResourcesInfinite))
                  {
                     toPick = 3; // Bank limit increases.
                  }
                  else
                  {
                     toPick = 1; // Just the Settler or replacement card for it.
                  }
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra))
                  {
                     toPick = 0; // We just don't want any of these cards when our eco is insane already.
                  }
                  else if (age != cAge1)
                  {
                     toPick--; // Don't add these starting Villagers when starting on a later age.
                  }
                  debugHCCards("***Exploration cards: " + toPick);
               }
               
               if (toPick > 0)
               {
                  for (card = 0; < totalCardCount) // Parse all cards.
                  {
                     if (xsArrayGetInt(cardStates, card) != cCardStateAvailable)
                     {
                        continue;
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     tech = aiHCCardsGetCardTechID(card);
                     
                     // Add the special starting cards.
                     if (((cMyCiv == cCivIndians) && (tech == cTechYPHCAgrarianism)) || // Indian starting wood trickle.
                        ((cMyCiv == cCivRussians) && (tech == cTechHCXPDistributivism)) ||
                        ((cMyCiv == cCivPortuguese) && ((tech == cTechDEHCFeitorias) || (tech == cTechHCXPEconomicTheory))) ||
                        ((cMyCiv == cCivIncas) && (tech == cTechDEHCAmericanAlliesInca)) ||
                        ((cMyCiv == cCivDutch) && ((tech == cTechHCBanks1) || (tech == cTechHCBanks2))) ||
                        ((cMyCiv == cCivDEHausa) && ((tech == cTechDEHCHausaKingdom) || (tech == cTechDEHCShipVillagers1Repeat))) ||
                        ((cMyCiv == cCivDESwedish) && (tech == cTechDEHCBlueberries)) ||
                        ((cMyCiv == cCivChinese) && (tech == cTechYPHCSpawnRefugees1)) || // This card isn't recognized as Villager, add here.
                        ((cMyCiv == cCivDEAmericans) && (tech == cTechHCXPCapitalism)) ||
                        ((cMyCiv == cCivDEItalians) && (tech == cTechHCXPCapitalism)) ||
                        ((cMyCiv == cCivDEPolish) && (tech == cTechHCXPDistributivism)) ||
                        ((cMyCiv == cCivFrench) && (tech == cTechHCXPEconomicTheory)) ||
                        ((cMyCiv == cCivDEEthiopians) && (tech == cTechDEHCShipVillagersAbunRepeat)))
                     {
                        if (addCardToDeck(gDefaultDeck, card) == true)
                        {
                           xsArraySetInt(cardStates, card, cCardStateInDeck);
                           cardsRemaining--;
                           cardsPicked++;
                           cardsInAge1++;
                           cardsInAge1Or2++;
                           break;
                        }
                     }
                     
                     // Add the initial Villager card.
                     if ((aiHCCardsGetCardAgePrereq(card) == cAge1) &&
                        ((currentCardFlags & cHCCardFlagVillager) == cHCCardFlagVillager) &&
                        ((currentCardFlags & cHCCardFlagWater) == 0) && // Exclude Fishing Ships.
                        (aiHCCardsGetCardCount(card) > 0))
                     {
                        if (addCardToDeck(gDefaultDeck, card) == true)
                        {
                           xsArraySetInt(cardStates, card, cCardStateInDeck);
                           cardsRemaining--;
                           cardsPicked++;
                           cardsInAge1++;
                           cardsInAge1Or2++;
                           break;
                        }
                     }
                  }
                  toPick--;
               }
               
               // We've picked everything we wanted this age, go on.
               if (toPick <= 0)
               {
                  pass = 2;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Commerce crates.
            //=============
            case 2:
            {
               if (toPick < 0)
               {
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra) ||
                     (cMyCiv == cCivDEDanish))
                  {
                     toPick = 0; // No need for crates.
                  }
                  else
                  {
                     toPick = 2; // 2 Resource crates in the Commerce Age.
                  }
                  debugHCCards("***Commerce crates: " + toPick);
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  
                  for (card = 0; < totalCardCount)
                  {
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate) &&
                        (xsArrayGetInt(unitCardValue, card) < 0) && // Don't want unit shipments that also give crates.
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagTeam) == 0) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge2))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge1Or2++;
                     }
                  }
                  
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 3;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Commerce upgrades.
            //=============
            case 3:
            {
               if (toPick < 0) // How many Commerce Age upgrades are we picking.
               {
                  if (aiTreatyGetEnd() > 20 * 60 * 1000) // Long treaty game, we don't add military in Commerce so fill here.
                  {
                     toPick = maxCardsInAge1Or2 - cardsInAge1Or2; // Reach our limit.
                  }
                  else
                  {
                     toPick = 3; // Default.
                     if (cardsInAge1 > 1)
                     {
                        // If we took more than 1 card in Exploration, we reduce our commerce upgrades by 1.
                        toPick--;
                     }
                     else if (cardsInAge1 == 0)
                     {
                        // If we took nothing in exploration due to whatever reason, we add to commerce upgrades.
                        toPick++;
                     }

                     if ((startingResources == cGameStartingResourcesInfinite) ||
                        (startingResources == cGameStartingResourcesUltra))
                     {
                        // Add our crates to upgrades.
                        toPick += 2;
                     }
                     else if (cMyCiv == cCivDEDanish)
                     {
                        toPick += 2; // Add the crates we can't get, don't double add these, hence the else.
                     }
                  }

                  if ((isTeamGame == true) && (toPick > 1))
                  {
                     toPick--; // Reserve for later addition of 3 TEAM cards.
                  }
                  if ((gHaveWaterSpawnFlag == true) && (toPick > 1))
                  {
                     toPickNaval = 1;
                     debugHCCards("***Naval Commerce Upgrades: " + toPickNaval);
                  }
                  debugHCCards("***Land Commerce/Exploration Upgrades: " + (toPick - toPickNaval));
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  currentCardFlags = 0;
                  if (toPickNaval > 0)
                  {
                     compareFlag = cHCCardFlagWater; // Else this is 0 so no flag (land).
                  }
                  
                  for (card = 0; < totalCardCount)
                  {
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     tech = aiHCCardsGetCardTechID(card);
                     cardAgePreReq = aiHCCardsGetCardAgePrereq(card);
                     
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((((currentCardFlags & cHCCardFlagUnitUpgrade) == cHCCardFlagUnitUpgrade) || (currentCardFlags == 0)) &&
                        ((currentCardFlags & cHCCardFlagTeam) == 0) &&
                        ((currentCardFlags & cHCCardFlagWater) == compareFlag) &&
                        (cardAgePreReq == cAge2) ||
                        (tech == cTechDEHCSpringfieldArmory) || // This card is otherwise not picked up as an upgrade.
                        // We can also allow some specific exploration upgrades here.
                        ((cardAgePreReq == cAge1) && toPickNaval == 0 && ((tech == cTechHCXPEconomicTheory) ||
                        (tech == cTechDEHCIndianTradeEthiopia) || (tech == cTechHCAdvancedTradingPost) ||
                        (tech == cTechDEHCAdvancedTambos)))))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge1Or2++;
                     }
                  }
                  
                  if ((toPickNaval > 0) && (bestCard < 0))
                  {
                     toPick++; // Basically if we didn't find a naval upgrade make sure we do pick a land upgrade.
                     debugHCCards("We failed to pick a Commerce Naval Upgrade, try again for a land one.");
                  }
                  
                  toPickNaval--;
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 4;
                  toPick = -1;
                  toPickNaval = 0;
               }
               break;
            }
            //=============
            // Commerce units.
            //=============
            case 4:
            {
               static bool pickedCommerceCostUnit = false; // Prevent multiple units with a cost being added (we don't reserve resources for this).
               static bool addedVillager = false;
               if (toPick < 0)
               {
                  if (aiTreatyGetEnd() > 20 * 60 * 1000) // Long treaty game, don't add military/villagers in Commerce.
                  {
                     toPick = 0;
                  }
                  else
                  {
                     toPick = maxCardsInAge1Or2 - cardsInAge1Or2; // Reach our limit.
                     if (isTeamGame == true)
                     {
                        toPick--; // Reserve for later addition of 3 TEAM cards.
                     }
                  }
                  if ((gHaveWaterSpawnFlag == true) && (toPick > (cMyCiv == cCivDutch ? 2 : 1))) // Need Villagers + Bank as Dutch for sure.
                  {
                     toPickNaval = 1;
                     if ((toPick > 3) && (gStartOnDifferentIslands == true)) // Focus a bit more on naval if we definitely need to sail.
                     {
                        toPickNaval = 2;
                     }
                     debugHCCards("Naval Commerce Units: " + toPickNaval);
                  }
                  debugHCCards("Land Commerce Units/Villagers: " + (toPick - toPickNaval));
               }
               
               if (toPick > 0)
               {
                  currentCardFlags = 0;
                  totalValueCurrent = 0.0;
                  totalValueBest = 0.0;
                  totalCostCurrent = 0.0;
                  if (toPickNaval > 0)
                  {
                     compareFlag = cHCCardFlagWater; // Else this is 0 so no flag (land).
                  }
                  
                  for (card = 0; < totalCardCount)
                  {
                     if (xsArrayGetInt(cardStates, card) != cCardStateAvailable)
                     {
                        continue;
                     }
                     cardAgePreReq = aiHCCardsGetCardAgePrereq(card);
                     if (cardAgePreReq != cAge2)
                     {
                        continue;
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     tech = aiHCCardsGetCardTechID(card);
                     
                     // We must do this manually since the hard isn't recognized as military.
                     if (cMyCiv == cCivXPAztec && tech == cTechHCXPShipMedicineMen2Aztec)
                     {
                        toPickNaval++;
                        bestCard = card;
                        break;
                     }

                     // Add the second Villager card.
                     if ((toPickNaval == 0) && // Wait for our land run.
                        (addedVillager == false) &&
                        (startingResources != cGameStartingResourcesInfinite) &&
                        (startingResources != cGameStartingResourcesUltra) &&
                        (age < cAge4) &&
                        ((currentCardFlags & cHCCardFlagTeam) == 0) &&
                        ((currentCardFlags & cHCCardFlagVillager) == cHCCardFlagVillager) &&
                        ((currentCardFlags & cHCCardFlagWater) != cHCCardFlagWater) && // Exclude Fishing Ships.
                        (aiHCCardsGetCardCount(card) > 0))
                     {
                        bestCard = card;
                        addedVillager = true;
                        break;
                     }
                     
                     totalValueCurrent = xsArrayGetInt(unitCardValue, card);
                     if ((totalValueCurrent != -9999) &&
                        ((currentCardFlags & cHCCardFlagWater) == compareFlag) && // Either naval or not.
                        (aiHCCardsGetCardCount(card) > 0))
                     {
                        totalCostCurrent = xsArrayGetInt(unitCardCost, card);
                        totalValueCurrent -= totalCostCurrent;
                        if (totalValueCurrent <= 0.0)
                        {
                           totalValueCurrent = 1.0;
                        }
                        totalValueDifference = totalValueBest - totalValueCurrent; // Cards that are close together in value get some RNG.
                           if ((totalValueDifference < 100.0) && (aiRandInt(2) == 0))
                        {
                           if (totalValueDifference >= 0.0)
                           {
                              totalValueCurrent += (totalValueDifference + 1.0);
                           }
                        }
                        if ((totalValueCurrent > totalValueBest) && ((totalCostCurrent <= 0) || (pickedCommerceCostUnit == false)))
                        {
                           if (totalCostCurrent > 0)
                           {
                              unitHasACost = true;
                           }
                           bestCard = card;
                           totalValueBest = totalValueCurrent;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        if (unitHasACost == true)
                        {
                           pickedCommerceCostUnit = true;
                        }
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge1Or2++;
                     }
                  }
                  
                  if ((toPickNaval > 0) && (bestCard < 0))
                  {
                     toPick++; // Basically if we didn't find a naval unit make sure we do pick a land unit.
                     debugHCCards("We failed to pick a Commerce Naval unit, try again for a land one");
                  }
                  
                  toPick--;
                  toPickNaval--;
               }
               
               if (toPick <= 0)
               {
                  pass = 5;
                  toPick = -1;
                  toPickNaval = 0;
               }
               break;
            }
            //=============
            // Fortress crates.
            //=============
            case 5:
            {
               if (toPick < 0)
               {
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra) ||
                     (cMyCiv == cCivDEDanish))
                  {
                     toPick = 0; // No need for crates.
                  }
                  else if (cMyCiv == cCivXPAztec)
                  {
                     toPick = 1; // Only have one.
                  }
                  else
                  {
                     toPick = 2; // 2 Resource crates in the Fortress Age.
                  }
                  debugHCCards("***Fortress crates: " + toPick);
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  
                  for (card = 0; < totalCardCount)
                  {
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate) &&
                        (xsArrayGetInt(unitCardValue, card) < 0) && // Don't want unit shipments that also give crates.
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagTeam) == 0) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge3))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge3++;
                     }
                  }
                  
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 6;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Fortress upgrades.
            //=============
            case 6:
            {
               if (toPick < 0) // How many Fortress Age upgrades are we picking.
               {
                  if ((cMyCiv == cCivDEMexicans) || (cMyCiv == cCivDEAmericans))
                  {
                     toPick = 2;
                  }
                  else
                  {
                     toPick = 3;
                  }
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra) ||
                     (cMyCiv == cCivDEDanish)) // Add crates onto this.
                  {
                     toPick += 2;
                  }
                  else if (cMyCiv == cCivXPAztec)
                  {
                     toPick += 1; // Account for the crate we skipped earlier.
                  }
                  if (isTeamGame == true)
                  {
                     toPick--; // Reserve for later addition of 3 TEAM cards.
                  }
                  if ((gHaveWaterSpawnFlag == true) && (toPick > 1) && (gStartOnDifferentIslands == true))
                  {
                     toPickNaval = 1;
                     debugHCCards("***Naval Fortress Upgrades: " + toPickNaval);
                  }
                  debugHCCards("***Land Fortress Upgrades: " + (toPick - toPickNaval));
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  currentCardFlags = 0;
                  if (toPickNaval > 0)
                  {
                     compareFlag = cHCCardFlagWater; // Else this is 0 so no flag (land).
                  }
                  
                  for (card = 0; < totalCardCount)
                  {
                     unit = xsArrayGetInt(unitCardShippedUnit, card);
                     if (unit == cUnitTypeFortWagon)
                     {
                        continue; // There are some cards that are seen as upgrades due to giving +1 Fort BL.
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        (((currentCardFlags & cHCCardFlagUnitUpgrade) == cHCCardFlagUnitUpgrade) || (currentCardFlags == 0)) &&
                        ((currentCardFlags & cHCCardFlagTeam) == 0) &&
                        ((currentCardFlags & cHCCardFlagWater) == compareFlag) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge3))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge3++;
                     }
                  }
                  
                  if ((toPickNaval > 0) && (bestCard < 0))
                  {
                     toPick++; // Basically if we didn't find a naval upgrade make sure we do pick a land upgrade.
                     debugHCCards("We failed to pick a Fortress Naval Upgrade, try again for a land one");
                  }
                  
                  toPickNaval--;
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 7;
                  toPick = -1;
                  toPickNaval = 0;
               }
               break;
            }
            //=============
            // Fortress units.
            //=============
            case 7:
            {
               static bool pickedFortressCostUnit = false; // Prevent multiple units with a cost being added (we don't reserve resources for this).
               if (cMyCiv == cCivOttomans)
               {
                  pickedFortressCostUnit = true; // We already get 1 less unit shipment here, just want to be able to send it.
               }
               static bool pickedFortress = true;
               if (toPick < 0)
               {
                  if ((civIsEuropean() == true) && (btOffenseDefense <= 0.0) &&
                     (aiRandInt(5) == 0)) // 20% chance for "defenders" to pick a Fortress.
                  {
                     pickedFortress = false;
                  }
                  toPick = maxCardsInAge3 - cardsInAge3; // Reach our limit.
                  if (isTeamGame == true)
                  {
                     toPick--; // This is to compensate for the upgrade we didn't pick before, don't now fill that spot anyway.
                  }
                  if (cMyCiv == cCivOttomans)
                  {
                     toPick--; // We want 1 extra unit shipment in Industrial so we can get Great Bombards + Factories.
                  }
                  if ((gHaveWaterSpawnFlag == true) && (toPick > 1))
                  {
                     toPickNaval = 1;
                     debugHCCards("***Naval Fortress Units: " + toPickNaval);
                  }
                  debugHCCards("***Land Fortress Units: " + (toPick - toPickNaval));
               }
               
               if (toPick > 0)
               {
                  currentCardFlags = 0;
                  totalValueCurrent = 0.0;
                  totalValueBest = 0.0;
                  totalCostCurrent = 0.0;
                  if (toPickNaval > 0)
                  {
                     compareFlag = cHCCardFlagWater; // Else this is 0 so no flag (land).
                  }
                  
                  for (card = 0; < totalCardCount)
                  {
                     if ((xsArrayGetInt(cardStates, card) != cCardStateAvailable) ||
                        (aiHCCardsGetCardAgePrereq(card) != cAge3))
                     {
                        continue;
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     unit = xsArrayGetInt(unitCardShippedUnit, card);
                     
                     if ((pickedFortress == false) && (unit == cUnitTypeFortWagon))
                     {
                        bestCard = card;
                        pickedFortress = true;
                        toPickNaval++;
                        break;
                     }
                     
                     totalValueCurrent = xsArrayGetInt(unitCardValue, card);
                     if ((totalValueCurrent != -9999) &&
                        ((currentCardFlags & cHCCardFlagWater) == compareFlag) && // Either naval or not.
                        (aiHCCardsGetCardCount(card) > 0))
                     {
                        totalCostCurrent = xsArrayGetInt(unitCardCost, card);
                        totalValueCurrent -= totalCostCurrent;
                        if (totalValueCurrent <= 0.0)
                        {
                           totalValueCurrent = 1.0;
                        }
                        if (unit == cUnitTypeOrganGun) // Get the 3 Organ Gun shipments always.
                        {
                           totalValueCurrent = 10000.0;
                        }
                        
                        totalValueDifference = totalValueBest - totalValueCurrent; // Cards that are close together in value get some RNG.
                        if ((totalValueDifference < 100.0) && (aiRandInt(2) == 0))
                        {
                           if (totalValueDifference >= 0.0)
                           {
                              totalValueCurrent += (totalValueDifference + 1.0);
                           }
                        }
                        if ((totalValueCurrent > totalValueBest) && ((totalCostCurrent <= 0) || (pickedFortressCostUnit == false)))
                        {
                           if (totalCostCurrent > 0)
                           {
                              unitHasACost = true;
                           }
                           bestCard = card;
                           totalValueBest = totalValueCurrent;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        if (unitHasACost == true)
                        {
                           pickedFortressCostUnit = true;
                        }
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                        cardsInAge3++;
                     }
                  }
                  
                  if ((toPickNaval > 0) && (bestCard < 0))
                  {
                     toPick++; // Basically if we didn't find a naval unit make sure we do pick a land unit.
                     debugHCCards("We failed to pick a Fortress Naval unit, try again for a land one");
                  }
                  
                  toPick--;
                  toPickNaval--;
               }
               
               if (toPick <= 0)
               {
                  pass = 8;
                  toPick = -1;
                  toPickNaval = 0;
               }
               break;
            }
            //=============
            // Industrial crates.
            //=============
            case 8:
            {
               if (toPick < 0)
               {
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra) ||
                     (cMyCiv == cCivDEDanish) || (cMyCiv == cCivJapanese) || (cMyCiv == cCivBritish) || (cMyCiv == cCivGermans))
                  {
                     toPick = 0; // No need for crates.
                  }
                  else
                  {
                     toPick = 1; // 1 Resource crate in the Industrial Age.
                  }
                  debugHCCards("***Industrial crates: " + toPick);
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  
                  for (card = 0; < totalCardCount)
                  {
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate) &&
                        (xsArrayGetInt(unitCardValue, card) < 0) && // Don't want unit shipments that also give crates.
                        ((xsArrayGetInt(cardFlags, card) & cHCCardFlagTeam) == 0) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge4) ||
                        (cMyCiv == cCivOttomans && aiHCCardsGetCardTechID(card) == cTechHCTeamCoinCrates2))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                     }
                  }
                  
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 9;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Industrial upgrades.
            //=============
            case 9:
            {
               if (toPick < 0) // How many Industrial Age upgrades are we picking.
               {
                  toPick = 2;
                  // Add crate we didn't pick earlier onto this.
                  if ((startingResources == cGameStartingResourcesInfinite) ||
                     (startingResources == cGameStartingResourcesUltra) ||
                     (cMyCiv == cCivDEDanish) || (cMyCiv == cCivJapanese) || (cMyCiv == cCivBritish) || (cMyCiv == cCivGermans))
                  {
                     toPick++;
                  }
                  debugHCCards("***Land Industrial Upgrades: " + (toPick));
               }
               
               if (toPick > 0)
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  currentCardFlags = 0;
                  
                  for (card = 0; < totalCardCount)
                  {
                     unit = xsArrayGetInt(unitCardShippedUnit, card);
                     if (unit == cUnitTypeFortWagon)
                     {
                        continue; // There are some cards that are seen as upgrades due to giving +1 Fort BL.
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        (((currentCardFlags & cHCCardFlagUnitUpgrade) == cHCCardFlagUnitUpgrade) || (currentCardFlags == 0)) &&
                        ((currentCardFlags & cHCCardFlagTeam) == 0) &&
                        ((currentCardFlags & cHCCardFlagWater) == 0) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge4))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                     }
                  }
                  
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 10;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Industrial infinite units.
            //=============
            case 10:
            {
               if (toPick < 0)
               {
                  toPick = 1; // Always 1 infinite land unit for Industrial.
                  debugHCCards("***Land Industrial Infinite Units: " +  toPick);
               }
               
               if (toPick > 0)
               {
                  currentCardFlags = 0;
                  totalValueCurrent = 0.0;
                  totalValueBest = 0.0;
                  totalCostCurrent = 0.0;
                  
                  for (card = 0; < totalCardCount)
                  {
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     
                     totalValueCurrent = xsArrayGetInt(unitCardValue, card);
                     if ((totalValueCurrent != -9999) &&
                        (xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((currentCardFlags & cHCCardFlagWater) == 0) &&
                        (aiHCCardsGetCardAgePrereq(card) == cAge4) &&
                        (aiHCCardsGetCardCount(card) < 0))
                     {
                        totalCostCurrent = xsArrayGetInt(unitCardCost, card);
                        totalValueCurrent -= totalCostCurrent;
                        if ((totalValueCurrent <= 0.0) || (totalCostCurrent > 0.0)) // Try to prevent infinite shipments that have a cost.
                        {
                           totalValueCurrent = 1.0;
                        }
                        totalValueDifference = totalValueBest - totalValueCurrent; // Cards that are close together in value get some RNG.
                        if ((totalValueDifference < 100.0) && (aiRandInt(2) == 0))
                        {
                           if (totalValueDifference >= 0.0)
                           {
                              totalValueCurrent += (totalValueDifference + 1.0);
                           }
                        }
                        
                        if (totalValueCurrent > totalValueBest)
                        {
                           bestCard = card;
                           totalValueBest = totalValueCurrent;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                     }
                  }
                  
                  toPick--;
               }
               
               if (toPick <= 0)
               {
                  pass = 11;
                  toPick = -1;
               }
               break;
            }
            //=============
            // Industrial units.
            //=============
            case 11:
            {
               static bool pickedIndutrialCostUnit = false; // Prevent multiple units with a cost being added (we don't reserve resources for this).
               static bool triedAgain = false;
               if (toPick < 0)
               {
                  toPick = cardsRemaining; // Reach our limit.
                  if (isTeamGame == true)
                  {
                     toPick -= 3; // Keep the space for TEAM cards intact.
                     if (civIsEuropean() == true && cMyCiv != cCivDEAmericans)
                     {
                        // Always get the Factories.
                        if (cMyCiv == cCivDEPolish && (toPick < 1))
                        {
                           toPick = 1;
                        }
                        else if (cMyCiv != cCivDEPolish && (toPick < 2))
                        {
                           toPick = 2;
                        }
                     }
                  }
                  debugHCCards("***Land Industrial Units: " + toPick);
               }
               
               if (toPick > 0)
               {
                  currentCardFlags = 0;
                  totalValueCurrent = 0.0;
                  totalValueBest = 0.0;
                  totalCostCurrent = 0.0;
                  if (toPickNaval > 0)
                  {
                     compareFlag = cHCCardFlagWater; // else this is 0 so no flag (land).
                  }
                  
                  for (card = 0; < totalCardCount)
                  {
                     if ((xsArrayGetInt(cardStates, card) != cCardStateAvailable) ||
                        (aiHCCardsGetCardAgePrereq(card) != cAge4))
                     {
                        continue;
                     }
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     unit = xsArrayGetInt(unitCardShippedUnit, card);
                     
                     if (unit == cUnitTypeFactoryWagon)
                     {
                        bestCard = card; // Put as many factories as you can in the deck.
                        toPickNaval++;
                        break;
                     }
                     
                     totalValueCurrent = xsArrayGetInt(unitCardValue, card);
                     if ((totalValueCurrent != -9999) &&
                        ((currentCardFlags & cHCCardFlagWater) == compareFlag) && // Either naval or not.
                        (aiHCCardsGetCardCount(card) > 0))
                     {
                        totalCostCurrent = xsArrayGetInt(unitCardCost, card);
                        totalValueCurrent -= totalCostCurrent;
                        if (totalValueCurrent <= 0.0)
                        {
                           totalValueCurrent = 1.0;
                        }
                        totalValueDifference = totalValueBest - totalValueCurrent; // Cards that are close together in value get some RNG.
                        if ((totalValueDifference < 100.0) && (aiRandInt(2) == 0))
                        {
                           if (totalValueDifference >= 0.0)
                           {
                              totalValueCurrent += (totalValueDifference + 1.0);
                           }
                        }
                        if ((totalValueCurrent > totalValueBest) && ((totalCostCurrent <= 0) || (pickedIndutrialCostUnit == false)))
                        {
                           if (totalCostCurrent > 0)
                           {
                              unitHasACost = true;
                           }
                           bestCard = card;
                           totalValueBest = totalValueCurrent;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        if (unitHasACost == true)
                        {
                           pickedIndutrialCostUnit = true;
                        }
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                     }
                  }
                  
                  if ((toPickNaval > 0) && (bestCard < 0))
                  {
                     toPick++; // Basically if we didn't find a naval unit make sure we do pick a land unit.
                     debugHCCards("We failed to pick a Industrial Naval unit, try again for a land one");
                  }
                  
                  toPick--;
                  toPickNaval--;
               }
               
               if (toPick <= 0)
               {
                  if ((isTeamGame == false) && (cardsRemaining > 0) && (triedAgain == false))
                  {
                     triedAgain = true;
                     toPick = cardsRemaining; // More chances to fill out our deck with land unit shipments.
                     debugHCCards("We failed to fill the deck, let's try again to pick Industrial units, this many cards were missing: "
                        + cardsRemaining);
                     return;
                  }
                  if ((isTeamGame == true) || (cardsRemaining > 0)) // Insert TEAM cards when it's a teamgame.
                  {                                                 // Or if somehow our deck isn't full we use this as a failsafe.
                     pass = 12;
                  }
                  else
                  {
                     pass = 13; // Yeey we're done!
                  }
                  toPick = -1;
                  toPickNaval = 0;
               }
               break;
            }
            //=============
            // Potentially TEAM cards.
            //=============
            case 12:
            {
               static int tryCounter = 0; // If this goes too high we just opt out and prevent an infinite loop.
               static bool hasOptedOut = false;
               if (tryCounter == 0)
               {
                  debugHCCards("***TEAM cards: " + cardsRemaining);
                  debugHCCards("***Cards picked total: " + cardsPicked);
               }
               if ((cardsRemaining > 0) && (hasOptedOut == false))
               {
                  bestCard = -1;
                  bestCardPriority = -1;
                  currentCardFlags = 0;
                  
                  for (card = 0; < totalCardCount)
                  {
                     currentCardFlags = xsArrayGetInt(cardFlags, card);
                     tech = aiHCCardsGetCardTechID(card);
                     
                     if ((gNavyMap == false) && (((currentCardFlags & cHCCardFlagWater) == cHCCardFlagWater) ||
                        (tech == cTechHCCoastalDefensesTeam)))
                     {
                        continue;
                     }
                     
                     if ((xsArrayGetInt(cardStates, card) == cCardStateAvailable) &&
                        ((currentCardFlags & cHCCardFlagTeam) == cHCCardFlagTeam))
                     {
                        if (xsArrayGetInt(cardPriorities, card) > bestCardPriority)
                        {
                           bestCardPriority = xsArrayGetInt(cardPriorities, card);
                           bestCard = card;
                        }
                     }
                  }
                  
                  if (bestCard >= 0)
                  {
                     if (addCardToDeck(gDefaultDeck, bestCard) == true)
                     {
                        xsArraySetInt(cardStates, bestCard, cCardStateInDeck);
                        cardsRemaining--;
                        cardsPicked++;
                     }
                     else
                     {
                        // Maybe the age of the card is already full which can happen here.
                        // So we must guard against selecting the same unavailable card forever.
                        xsArraySetInt(cardStates, bestCard, cCardStateUnavailable);
                     }
                  }
                  else // We didn't find a suitable card and won't ever either, opt out.
                  {
                     tryCounter = 9;
                     hasOptedOut = true;
                  }
               }
               tryCounter++;
               if (cardsRemaining == 0)
               {
                  pass = 13; // Yeey we're done!
               }
               else if (tryCounter >= 10 || hasOptedOut == true)
               {
                  aiEchoWarning("We tried everything we could but couldn't fill our deck :(");
                  pass = 13;
               }
               break;
            }
         }
         
         if (pass >= 13)
         {
            debugHCCards("Activating deck");
            aiHCDeckActivate(gDefaultDeck);
            
            xsDisableRule("buyCards");
            break;
         }
      }
   }
}

//==============================================================================
/* shipGrantedHandler
   
   Called whenever we get a new shipment available to us.
   Analyze the cards available to us in relation to the situation in game and pick
   the best one.
*/
//==============================================================================
void shipGrantedHandler(int parm = -1) // parm is unused.
{
   if (kbResourceGet(cResourceShips) < 1.0)
   {
      return; // Early out if we don't have a shipment available.
   }
   
   debugHCCards("");
   debugHCCards("Shipment Available, analyzing which card to send");
   
   int mainBaseID = kbBaseGetMainID(cMyID);
   
   // Adjust for rush or boominess.
   float econBias = 0.0; // How much to boost econ units or penalize military units.
                         // Flip rushboom sign so boomer is +1 and rusher is -1.
   econBias = (btRushBoom * -1.0);
   // Set econBias as a percentage boost or penalty for crates and Settlers.
   econBias = (econBias / 4.0) + 1.0; // +/- Up to 25%.
   
   // USA and MX Federal State cards are in the extended deck, save if the best card is in the extended deck or not.
   bool bestCardIsExtended = false;
   int bestCard = -1;
   float bestCardValue = -1.0;
   int unitType = -1;           // The first unit the card ships, WARNING we can't properly handle cards that send multiple units.
   int unitCount = -1;          // How many units get delivered by this card.
   int cardAgePreReq = -1;      // What age do you need to use this card.
   int tech = -1;               // The techID for this card.
   int cardFlags = 0;           // The flags for this card.
   float totalValue = -1.0;     // What is this card worth to me?
   float woodValue = -1.0;
   float foodValue = -1.0;
   float goldValue = -1.0;
   float influenceValue = -1.0;
   bool isMilitaryUnit = false;
   float bankedTotalResources = kbResourceGet(cResourceFood) + kbResourceGet(cResourceWood) +
      kbResourceGet(cResourceGold) + kbResourceGet(cResourceInfluence);
   int landUnitPickPrimary = kbUnitPickGetResult(gLandUnitPicker, 0);
   int landUnitPickSecondary = kbUnitPickGetResult(gLandUnitPicker, 1);
   int planID = -1;
   int totalCards = 0;
   bool extended = false;
   int deck = -1;
   int numberTCs = 0;
   int age = kbGetAge();

   // Only get these upgrades if we have a healthy economy.
   float maxMilitaryPop = aiGetMilitaryPop();
   float currentMilitaryPop = maxMilitaryPop - aiGetAvailableMilitaryPop();
   float currentMilitaryPercentage = 0.0;
   if (maxMilitaryPop > 0.0)
   {
      currentMilitaryPercentage = currentMilitaryPop / maxMilitaryPop;
   }
   
   // USA and MX Federal State cards are in the extended deck so also loop over that deck.
   for (deckIndex = 0; < 2)
   {
      deck = -1;
      extended = false;
      
      if (deckIndex == 0) // First iteration, standard decks are in here.
      {
         deck = gDefaultDeck;
         extended = false;
      }
      else // Look for an extended deck (Federal Cards).
      {
         if ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans))
         {
            deck = aiHCGetExtendedDeck(); // This only return something >= 0 for USA / MX.
            extended = true;
         }
         else // We don't have an extended deck.
         {
            continue;
         }
      }
      
      if (deck < 0)
      {
         debugHCCards("WARNING shipGrantedHandler couldn't find a valid deck this iteration: " + deck);
         continue;
      }
      
      totalCards = aiHCDeckGetNumberCards(deck);
      for (i = 0; < totalCards)
      {
         // Skip card if we can't play it (basically we already sent it or we're not in the right age).
         if (aiHCDeckCanPlayCard(i, extended) == false)
         {
            continue;
         }
         cardFlags = aiHCDeckGetCardFlags(deck, i);
         unitType = aiHCDeckGetCardUnitType(deck, i); // The first unit the card ships,
                                                      // WARNING we can't properly handle cards that send multiple units.
         unitCount = aiHCDeckGetCardUnitCount(deck, i); // This does fetch the total amount of units.
         cardAgePreReq = aiHCDeckGetCardAgePrereq(deck, i);
         tech = aiHCDeckGetCardTechID(deck, i);
         totalValue = 0.0;
         
         // The value determining process is split into two parts.
         // Part 1: we switch on the unitType associated with the card. We handle some specific unit types, but that's a minority.
         // If we couldn't find a handled unit type on the card it goes to the default statement. There we assign a value to the card
         // based on its hard value (value of units it ships) / cost. At this point any card that for example increases infantry hitpoints
         // by 10% will still have no value since it has no hard value and no cost.
         // In the default case we then assign a value to cards we specifically want to give a custom value (overwrite the hard value calculation).
         // If by the end of the default case the card still has no value we give it a default value based on the age it belongs to.
         // Part 2: now after the switch we modify the found (or defaulted) value based on very general conditions.
         // For example a food gather rate card can have its value increased if we have a lot of gatherers on food.
         // Or a military card can have its value increased if our base is under attack.
         // But we may also adjust values of specific cards again. The ONLY reason we would do that here is if we want the card
         // to first get its default value and then adjust that default value.
         switch (unitType)
         {
            case gGalleonUnit:
            {
               if ((gGalleonMaintain >= 0) &&
                  (aiPlanGetVariableInt(gGalleonMaintain, cTrainPlanNumberToMaintain, 0) >
                  kbUnitCount(cMyID, gGalleonUnit, cUnitStateABQ)))
               {
                  totalValue = getUnitCardNetValue(deck, i , tech);
               }
               break;
            }
            case gCaravelUnit:
            {
               if ((gCaravelMaintain >= 0) &&
                  (aiPlanGetVariableInt(gCaravelMaintain, cTrainPlanNumberToMaintain, 0) >
                  kbUnitCount(cMyID, gCaravelUnit, cUnitStateABQ)))
               {
                  totalValue = getUnitCardNetValue(deck, i , tech);
               }

               // ADDED: Oct 30, 2025. Increase caravel value on island map so we always send first if we're an aggresive civ
               if (gStartOnDifferentIslands == true && 
                     cardAgePreReq == cAge2 &&
                    (btOffenseDefense >= 0.5 || btRushBoom >= 0.5) &&
                    cDifficultyCurrent >= cDifficultyHard &&
                    age == cAge2)
               {
                  // NOTE: a check on gNetNavyValue can override this below, but not in practice for age 2
                  totalValue = 5000.0; // Very big. Effectively force this shipment under these conditions
               }
               else if (gStartOnDifferentIslands == true)
               {
                  totalValue = 600.0; // have to manually set this value otherwise it's so cost efficient it always gets sent
               }
               // END ADDED
               break;
            }
            case gFrigateUnit:
            {
               if ((gFrigateMaintain >= 0) &&
                  (aiPlanGetVariableInt(gFrigateMaintain, cTrainPlanNumberToMaintain, 0) >
                  kbUnitCount(cMyID, gFrigateUnit, cUnitStateABQ)))
               {
                  totalValue = getUnitCardNetValue(deck, i , tech);
               }
               break;
            }
            case gMonitorUnit:
            {
               if ((gMonitorMaintain >= 0) &&
                  (aiPlanGetVariableInt(gMonitorMaintain, cTrainPlanNumberToMaintain, 0) >
                  kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ)))
               {
                  totalValue = getUnitCardNetValue(deck, i , tech);
               }
               break;
            }
            case gFishingUnit:
            {
               if (gTimeToFish == false)
               {
                  totalValue = 1.0;
               }
               else if (cvOkToFish == true)
               {
                  totalValue = getUnitCardNetValue(deck, i , tech);
               }
               break;
            }
            case cUnitTypeCoveredWagon:
            {
               numberTCs = kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateAlive);
               if (numberTCs < 1)
               {
                  totalValue = 100000.0; // Trumps everything.
               }
               else if (kbTechGetStatus(cTechDERevolutionBrazil) == cTechStatusActive)
               {
                  if (numberTCs < 5)
                  {
                     totalValue = 2000.0;
                  }
               }
               else
               {
                  int tcTarget = 1;
                  if (age >= cAge3)
                  {
                     tcTarget = 2;
                     if (cMyCiv == cCivOttomans)
                     {
                        tcTarget = 3;
                     }
                  }
                  if (tech == cTechDEHCHuankaSupport)
                  {
                     tcTarget++;
                     unitCount = 1;
                  }
                  else if (tech == cTechDEHCResettlements)
                  {
                     unitCount = 1;
                  }
                  if ((numberTCs < tcTarget) && (gDefensivelyOverrun == false))
                  {
                     totalValue = 1600.0 * unitCount;
                  }
                  else if ((numberTCs < kbGetBuildLimit(cMyID, cUnitTypeAgeUpBuilding)) &&
                     (gDefensivelyOverrun == false))
                  {
                     totalValue = 400.0 * unitCount;
                  }
               }
               break;
            }
            case cUnitTypeOutpostWagon:
            {
               if ((kbUnitCount(cMyID, cUnitTypeOutpostWagon, cUnitStateABQ) +
                  kbUnitCount(cMyID, cUnitTypeOutpost, cUnitStateAlive)) < gNumTowers)
               {
                  totalValue = 600.0 * unitCount;
               }
               if (gDefensivelyOverrun == true)
               {
                  totalValue = 0.0;
               }
               break;
            }
            case cUnitTypeYPCastleWagon:
            {
               if ((kbUnitCount(cMyID, cUnitTypeYPCastleWagon, cUnitStateABQ) +
                  kbUnitCount(cMyID, cUnitTypeypCastle, cUnitStateAlive)) < gNumTowers)
               {
                  totalValue = 900.0 * unitCount;
               }
               if (gDefensivelyOverrun == true)
               {
                  totalValue = 0.0;
               }
               break;
            }
            case cUnitTypeFortWagon:
            {
               if ((gDefensivelyOverrun == false) &&
                  (kbUnitCount(cMyID, cUnitTypeFortFrontier, cUnitStateABQ) +
                  kbUnitCount(cMyID, cUnitTypeFortWagon, cUnitStateAlive) < 1))
               {
                  totalValue = 5000.0; // Big, but smaller than TC wagon.
               }
               break;
            }
            case cUnitTypeFactoryWagon:
            {
               if (gDefensivelyOverrun == false)
               {
                  totalValue = 2000.0 * unitCount; // Big, but smaller than TC/Fort wagon.
               }
               break;
            }
            case cUnitTypexpMedicineManAztec:
            {
               // 3 Warrior Priests card is high value.
               totalValue = 300.0 * unitCount;
               if (gDefensivelyOverrun == true)
               {
                  totalValue = 1.0;
               }
               break;
            }
            default:
            {
               // This totalValue may be instantly overwritten again if it's a card we specifically handle below.
               // But if it's not overwritten than this will be the final value inside this default case.
               woodValue = aiHCDeckGetCardValuePerResource(deck, i, cResourceWood) -
                  kbTechCostPerResource(tech, cResourceWood);
               foodValue = aiHCDeckGetCardValuePerResource(deck, i, cResourceFood) -
                  kbTechCostPerResource(tech, cResourceFood);
               goldValue = aiHCDeckGetCardValuePerResource(deck, i, cResourceGold) -
                  kbTechCostPerResource(tech, cResourceGold);
               influenceValue = aiHCDeckGetCardValuePerResource(deck, i, cResourceInfluence) -
                  kbTechCostPerResource(tech, cResourceInfluence);
               totalValue = woodValue + foodValue + goldValue + influenceValue;
               
               // Handle 'Northern Refugees' (Chinese).
               if ((tech == cTechYPHCSpawnRefugees1) || (tech == cTechYPHCSpawnRefugees2) || (tech == cTechYPHCSpawnMigrants1))
               {
                  numberTCs = kbUnitCount(cMyID, cUnitTypeAgeUpBuilding, cUnitStateAlive);
                  if ((age == cAge1) && (tech == cTechYPHCSpawnRefugees1) && (numberTCs >= 1))
                  {
                     totalValue = 5000.0; // Send this card first.
                  }
                  else if ((gDefensivelyOverrun == false) && ((numberTCs >= 1) || (numberTCs >= 1)))
                  {
                     unitCount = numberTCs + kbUnitCount(cMyID, cUnitTypeypVillage, cUnitStateAlive);
                     if (unitCount >= 2)
                     {
                        totalValue = 165 * unitCount;
                     }
                     if ((age >= cAge2) || (econBias > 1.0))
                     {
                        totalValue = totalValue * econBias; // Boomers prefer this, rushers rather skip.
                     }
                     if (getSettlerShortfall() < unitCount) // We have enough Villagers.
                     {
                        totalValue = 190.0;
                     }
                  }
                  else
                  {
                     totalValue = 1.0;
                  }
               }
               else if (((unitType == cUnitTypeypSettlerIndian) || (unitType == cUnitTypedeChasqui)) &&
                  (unitCount == 1) &&
                  (totalValue < 200.0))
               {
                  totalValue = 0.0; // Avoid rating upgrades too low because it'd base the value on the free unit instead of buffing later.
               }
               // Handle all Villager cards not handled above.
               else if ((cardFlags & cHCCardFlagVillager) == cHCCardFlagVillager)
               {
                  totalValue = totalValue * 1.65; // Make sure we send Villagers early to get the most value out of them.
                     if ((age >= cAge2) || (econBias > 1.0))
                  {
                     totalValue = totalValue * econBias; // Boomers prefer this, rushers rather skip (except in age 1).
                  }
                  if (getSettlerShortfall() < unitCount) // We have enough Settlers.
                  {
                     totalValue = 190.0;
                  }
                  if (gDefensivelyOverrun == true)
                  {
                     totalValue = 1.0;
                  }
                  if ((age == cAge1) && (cardAgePreReq == cAge1))
                  {
                     totalValue = 5000.0; // Send these cards first.
                  }
               }

               // Prio Falconet/Organ Gun shipments in age3.
               if ((unitType == cUnitTypeFalconet || unitType == cUnitTypeOrganGun) && age == cAge3)
               {
                  totalValue *= 2;
               }
               
               // Handle resource crates.
               if ((cardFlags & cHCCardFlagResourceCrate) == cHCCardFlagResourceCrate)
               {
                  if (bankedTotalResources >= 10000) // If we have a lot of resources already reduce the value.
                  {
                     totalValue = totalValue / 2.0;
                  }
                  else if (gDefensivelyOverrun == true)
                  {
                     totalValue = 1.0;
                  }
                  else if (influenceValue > 0.0)
                  {
                     if (kbUnitCount(cMyID, cUnitTypeNativeEmbassy, cUnitStateAlive) +
                        kbUnitCount(cMyID, cUnitTypedePalace, cUnitStateAlive) > 0)
                     {
                        totalValue -= 0.2; // Put it lower than other crates that deliver the same amount.
                     }
                     else
                     {
                        totalValue = 1.0;
                     }
                  }
                  else
                  {
                     int mostResource = cResourceWood;
                     if ((woodValue < foodValue) || (woodValue < goldValue))
                     {
                        if (foodValue < goldValue)
                        {
                           mostResource = cResourceGold;
                        }
                        else
                        {
                           mostResource = cResourceFood;
                        }
                     }
                     for (j = cResourceGold; <= cResourceFood)
                     {
                        // Prioritize resources as appropriate.
                        if (xsArrayGetFloat(gRawResourcePercentages, mostResource) < xsArrayGetFloat(gRawResourcePercentages, j))
                        {
                           totalValue -= 0.1;
                        }
                     }
                     
                     if (gRevolutionType != 0)
                     {
                        if (xsArrayGetFloat(gResourceNeeds, mostResource) > 0.0)
                        {
                           totalValue = totalValue * 1.1;
                        }
                     }
                  }
               }
               
               // Handle 'Advanced Trading Post' and 'Advanced Tambos'.
               if ((tech == cTechHCAdvancedTradingPost) ||
                  (tech == cTechDEHCAdvancedTambos))
               {
                  if ((gDefensivelyOverrun == false) && (kbUnitCount(cMyID, cUnitTypeTradingPost, cUnitStateAlive) >= 1))
                  {
                     totalValue = 1000.0;
                  }
                  else
                  {
                     totalValue = 1.0;
                  }
               }
               
               // Handle all cards that improve native warriors.
               if (((tech == cTechHCXPBloodBrothers) || (tech == cTechHCXPBloodBrothersGerman) ||
                  (tech == cTechHCNativeWarriors) || (tech == cTechHCNativeWarriorsGerman) ||
                  (tech == cTechHCWildernessWarfare) || (tech == cTechHCNativeCombat) ||
                  (tech == cTechYPHCNativeTradeTax) || (tech == cTechYPHCNativeTradeTaxIndians) ||
                  (tech == cTechYPHCNativeLearning) || (tech == cTechYPHCNativeLearningIndians) ||
                  (tech == cTechYPHCNativeDamage) || (tech == cTechYPHCNativeDamageIndians) ||
                  (tech == cTechYPHCNativeHitpoints) || (tech == cTechYPHCNativeHitpointsIndians) ||
                  (tech == cTechYPHCNativeIncorporation) || (tech == cTechYPHCNativeIncorporationIndians) ||
                  (tech == cTechHCXPBlackArrow) || (tech == cTechHCNativeChampionsDutchTeam) ||
                  (tech == cTechDEHCShotgunMessengers)) &&
                  (xsArrayGetSize(kbVPSiteQuery(cVPNative, cMyID, cVPStateCompleted)) < 1))
               {
                  totalValue = 1.0; // Makes no sense to send these when we have no alive Native Trading Posts.
               }                    // Otherwise default the value based on age because the cards aren't really good.
               
               if ((tech == cTechDEHCCequeSystem) && (kbUnitCount(cMyID, cUnitTypeTradingPost, cUnitStateAlive) < 1))
               {
                  totalValue = 1.0;
               }
               
               if ((tech == cTechHCAdvancedArsenal) || (tech == cTechHCAdvancedArsenalGerman))
               {
                  if ((gDefensivelyOverrun == true) || (kbUnitCount(cMyID, cUnitTypeArsenal, cUnitStateAlive) < 1))
                  {
                     totalValue = 1.0;
                  }
                  else if (age >= cAge3)
                  {
                     totalValue = 1305.0; // High priority in age3, default otherwise.
                     if (cMyCiv == cCivGermans)
                     {
                        totalValue = 1745.0; // Necessary to cope with Uhlans being included in calculation.
                     }
                  }
               }
               
               if ((tech == cTechDEHCSpringfieldArmory) || (tech == cTechDEHCMilaneseArsenal))
               {
                  if (gDefensivelyOverrun == true)
                  {
                     totalValue = 1.0;
                  }
                  else
                  {
                     totalValue = 1305.0; // High prio cards, because we get a free Arsenal too.
                  }
               }
               
               if (tech == cTechHCXPNewWaysIroquois)
               {
                  if ((gDefensivelyOverrun == true) || (kbUnitCount(cMyID, cUnitTypeLonghouse, cUnitStateAlive) < 1))
                  {
                     totalValue = 1.0;
                  }
                  else if (age >= cAge3)
                  {
                     totalValue = 1300.0; // High priority in age3, default otherwise.
                  }
               }
               
               if (tech == cTechHCXPNewWaysSioux)
               {
                  if ((gDefensivelyOverrun == true) || (kbUnitCount(cMyID, cUnitTypeTeepee, cUnitStateAlive) < 1))
                  {
                     totalValue = 1.0;
                  }
                  else if (age >= cAge3)
                  {
                     totalValue = 1300.0; // High priority in age3, default otherwise.
                  }
               }
               
               if ((tech == cTechDEHCMachuPicchu) && (gDefensivelyOverrun == false))
               {
                  totalValue = 2500.0; // Big, but smaller than Fort Wagon.
               }
               
               // This is not perfect for lower difficulties but it's something.
               if ((cMyCiv == cCivOttomans) && (tech == cTechHCMosqueConstruction))
               {
                  if ((kbUnitCount(cMyID, cUnitTypeChurch, cUnitStateABQ) >= 1) &&
                     (kbTechGetStatus(cTechChurchAbbassidMarket) != cTechStatusActive) &&
                     (kbTechGetStatus(cTechChurchTanzimat) != cTechStatusActive))
                  {
                     totalValue = 5.0; // Medium priority
                  }
                  else
                  {
                     totalValue = 1.0;
                  }
               }
               
               if ((tech == cTechHCBanks1) || (tech == cTechHCBanks2))
               {
                  // We need to increase BL of either.
                  if ((kbUnitCount(cMyID, cUnitTypeBank, cUnitStateAlive) >= kbGetBuildLimit(cMyID, cUnitTypeBank)) ||
                     (kbUnitCount(cMyID, cUnitTypeSettler, cUnitStateAlive) >= kbGetBuildLimit(cMyID, cUnitTypeSettler)))
                  {
                     totalValue = 1510.0;
                  }
                  else
                  {
                     totalValue = 1.0;
                  }
               }
               
               if ((tech == cTechHCGermantownFarmers) && (gTimeToFarm == false))
               {
                  totalValue = 1.0;
               }
               
               if (tech == cTechDEHCEngelsbergIronworks)
               {
                  int torpQuery = createSimpleUnitQuery(cUnitTypedeTorp, cMyID, cUnitStateABQ);
                  int numberTorps = kbUnitQueryExecute(torpQuery);
                  int numberTorpsOnMine = 0;
                  for (j = 0; < numberTorps)
                  {
                     int torpID = kbUnitQueryGetResult(torpQuery, j);
                     if (getUnitCountByLocation(cUnitTypeAbstractMine, 0, cUnitStateAny, kbUnitGetPosition(torpID), 10.0) > 0)
                     {
                        numberTorpsOnMine = numberTorpsOnMine + 1;
                     }
                  }
                  totalValue = 90.0 * numberTorpsOnMine;
               }
               
               if (tech == cTechDEHCFedCulpeperMinutemen)
               {
                  if (gDefensivelyOverrun == true)
                  {
                     totalValue = 80.0 * 1.5 * kbUnitCount(cMyID, cUnitTypeTownCenter, cUnitStateAlive);
                  }
                  else
                  {
                     totalValue = 1.0;
                  }
               }
               
               if (tech == cTechDEHCGidanSarkin)
               {
                  if (gDefensivelyOverrun == true)
                  {
                     totalValue = 1.0;
                  }
                  else if (cDifficultyCurrent >= cDifficultyHard)
                  {
                     totalValue = 1400.0;
                  }
                  else
                  {
                     totalValue = 650.0;
                  }
               }
               
               if (tech == cTechDEHCFedBostonTeaParty)
               {
                  totalValue = 1.0;
               }
               
               // Revolution cards.
               if (gRevolutionType != 0)
               {
                  if ((gRevolutionType & cRevolutionMilitary) == cRevolutionMilitary)
                  {
                     if ((tech == cTechDEHCREVCitizenshipHaiti) || (tech == cTechDEHCREVDhimma) || (tech == cTechDEHCREVCitizenship) ||
                         (tech == cTechDEHCREVCitizenshipOutpost) || (tech == cTechDEHCREVMXEmpresarioContracts) || (tech == cTechDEHCREVCitizenshipChile) ||
                         (tech == cTechDEHCREVAcehExports) || (tech == cTechDEHCREVMinasGerais) || (tech == cTechDEHCREVSalitrera))
                     {
                        totalValue = 99999999.0; // Get it, we need to be able to build again...
                     }
                  }
                  if (tech == cTechDEHCREVTurkuAcademy)
                  {
                     totalValue = 1.0;
                  }
                  if (tech == cTechDEHCREVBlackberries)
                  {
                     totalValue = 115.0 * kbUnitCount(cMyID, gHouseUnit, cUnitStateAlive);
                  }
                  if (tech == cTechDEHCREVShipXhosaFoods)
                  {
                     totalValue = 900.0; // Exclude the herdables.
                  }
                  if (tech == cTechDEHCREVHuguenots)
                  {
                     totalValue = 1.0; // Allow coureurs to be trained, we don't have logic for this card.
                  }
                  if (tech == cTechDEHCREVShipHomesteadWagons)
                  {
                     if (((aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gFarmUnit) >= 0) ||
                        (aiPlanGetIDByTypeAndVariableType(cPlanBuild, cBuildPlanBuildingTypeID, gPlantationUnit) >= 0)) &&
                        (xsArrayGetFloat(gResourceNeeds, cResourceWood) >= 600.0))
                     {
                        totalValue = 2000.0;
                     }
                  }
               }
               
               // Set a minimum value based on age prerequisite if the card hasn't been processed above.
               if (totalValue < 1.0)
               {
                  // If we have an important upgrade card, and we're not in danger/have a healthy army we give it good prio.
                  if (cDifficultyCurrent >= cDifficultyHard && isImportantUpgradeCard(tech) == true &&
                      gDefensivelyOverrun == false && currentMilitaryPercentage > 0.5)
                  {
                     switch (age)
                     {
                        case cAge1:
                        {
                           totalValue = 400.0;
                           break;
                        }
                        case cAge2:
                        {
                           totalValue = 700.0;
                           break;
                        }
                        case cAge3:
                        {
                           totalValue = 1000.0;
                           break;
                        }
                        case cAge4:
                        {
                           totalValue = 1400.0;
                           break;
                        }
                        case cAge5:
                        {
                           totalValue = 1600.0;
                           break;
                        }
                     }
                     totalValue += aiRandInt(50);
                  }
                  else if (gRevolutionType == 0)
                  {
                     switch (cardAgePreReq)
                     {
                        case cAge1:
                        {
                           totalValue = 200.0;
                           break;
                        }
                        case cAge2:
                        {
                           totalValue = 450.0;
                           break;
                        }
                        case cAge3:
                        {
                           totalValue = 750.0;
                           break;
                        }
                        case cAge4:
                        {
                           totalValue = 1100.0;
                           break;
                        }
                        case cAge5:
                        {
                           totalValue = 1100.0;
                           break;
                        }
                     }
                  }
                  else
                  {
                     totalValue = 1500.0;
                  }
               }
               break;
            }
         } // End of the switch on unit type, all cards go through the following logic.
         
         if (tech == cTechDEHCDominions && (needMoreHouses() == true))
         {
            totalValue = totalValue * 1.1;
         }
         
         float maxDistance = aiGetMaxGatherRangeOverride();
         vector searchPosition = aiGetGatherCenterPositionOverride();
         if (maxDistance == -1.0)
         {
            maxDistance = kbBaseGetMaximumResourceDistance(cMyID, mainBaseID);
            searchPosition = kbBaseGetLocation(cMyID, mainBaseID);
         }
         
         // Handle cards which ship the food resource (not crates) to delay our time to start farming.
         if ((gTimeToFarm == false) &&
            ((kbProtoUnitIsType(cMyID, unitType, cUnitTypeHuntable) == true) || (unitType == cUnitTypeYPBerryWagon1)))
         {
            int foodAmount = 0;
            if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
            {
               foodAmount = kbGetAmountValidResourcesByLocation(searchPosition, cResourceFood, cAIResourceSubTypeEasy, maxDistance);
               foodAmount = foodAmount + (kbUnitCount(cMyID, cUnitTypeYPBerryWagon1, cUnitStateAlive) +
                  kbUnitCount(cMyID, cUnitTypeypBerryBuilding, cUnitStateBuilding)) * 5000.0;
            }
            else
            {
               foodAmount = kbGetAmountValidResourcesByLocation(searchPosition, cResourceFood, cAIResourceSubTypeHunt, maxDistance);
            }
            
            float percentOnFood = xsArrayGetFloat(gRawResourcePercentages, cResourceFood);
            int numFoodGatherers = percentOnFood * aiGetCurrentEconomyPop();
            if (numFoodGatherers < 1)
            {
               numFoodGatherers = 1;
            }
            int foodPerGatherer = foodAmount / numFoodGatherers;
            if (foodPerGatherer < 300)
            {
               totalValue = totalValue * 1.2;
            }
         }
         
         // Handle cards which ship the gold resource (not crates) to delay our time to start plantations.
         if ((gTimeForPlantations == false) &&
            ((unitType == cUnitTypedeProspectorWagon) || (unitType == cUnitTypedeProspectorWagonGold) ||
            (unitType == cUnitTypedeProspectorWagonSilver) || (unitType == cUnitTypedeProspectorWagonCoal) ||
            (unitType == cUnitTypedeREVProspectorWagon)))
         {
            int goldAmount = kbGetAmountValidResourcesByLocation(searchPosition, cResourceGold, cAIResourceSubTypeEasy, maxDistance);
            float percentOnGold = xsArrayGetFloat(gRawResourcePercentages, cResourceGold);
            int numGoldGatherers = percentOnGold * kbUnitCount(cMyID, gEconUnit, cUnitStateAlive);
            
            goldAmount = goldAmount + (kbUnitCount(cMyID, cUnitTypedeProspectorWagon, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypedeProspectorWagonGold, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypedeProspectorWagonSilver, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypedeProspectorWagonCoal, cUnitStateAlive)) * 2000.0;
            goldAmount = goldAmount + kbUnitCount(cMyID, cUnitTypedeREVProspectorWagon, cUnitStateAlive) * 100000.0;
            
            if (numGoldGatherers < 1)
            {
               numGoldGatherers = 1;
            }
            int goldPerGatherer = goldAmount / numGoldGatherers;
            if (goldPerGatherer < 300)
            {
               totalValue = totalValue * 1.2;
            }
         }
         
         // Handle cards which ship the wood resource (not crates) to delay our time to start buying wood.
         if ((unitType == cUnitTypeYPGroveWagon) ||
            ((tech == cTechDEHCREVTreeSpawn) &&
            (kbUnitCount(cMyID, cUnitTypeHouseEast, cUnitStateAlive) + kbUnitCount(cMyID, gHouseUnit, cUnitStateAlive) +
            kbUnitCount(cMyID, cUnitTypeBlockhouse, cUnitStateAlive) > 15)))
         {
            int woodAmount = kbGetAmountValidResourcesByLocation(searchPosition, cResourceWood, cAIResourceSubTypeEasy, maxDistance);
            float percentOnWood = xsArrayGetFloat(gRawResourcePercentages, cResourceWood);
            int numWoodGatherers = percentOnWood * kbUnitCount(cMyID, gEconUnit, cUnitStateAlive);
            woodAmount = woodAmount + (kbUnitCount(cMyID, cUnitTypeYPGroveWagon, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypeypGroveBuilding, cUnitStateBuilding)) * 5000.0;
            if (numWoodGatherers < 1)
            {
               numWoodGatherers = 1;
            }
            int woodPerGatherer = woodAmount / numWoodGatherers;
            if (woodPerGatherer < 300)
            {
               totalValue = totalValue * 1.2;
            }
         }
         
         isMilitaryUnit = (((cardFlags & cHCCardFlagMilitary) == cHCCardFlagMilitary) &&
            ((cardFlags & cHCCardFlagUnit) == cHCCardFlagUnit) && ((cardFlags & cHCCardFlagWater) == 0)) ||
            (kbProtoUnitIsType(cMyID, unitType, cUnitTypeLogicalTypeLandMilitary));
         
         if ((age < cAge3) && (isMilitaryUnit == true) && (gDefensivelyOverrun == false))
         {
            totalValue = totalValue / econBias; // Decrease value of military unit for boomer.
         }
         
         if ((aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000) && (isMilitaryUnit == true))
         {
            totalValue = 0.1; // Wait with unit shipments until treaty is < 10 minutes from ending.
         }
         
         bool(int, int, int, int) isAffectingUnitPick = [](int unitPickIndex = -1, int unitType = -1, int cardFlags = 0, int tech = -1) -> bool
         {
            return ((unitPickIndex >= 0) &&
               (((unitType >= 0) && (unitType == unitPickIndex)) ||
               (((cardFlags & cHCCardFlagTrainPoints) == 0) &&
               (kbTechAffectsUnit(tech, unitPickIndex) == true) &&
               ((kbUnitCount(cMyID, unitPickIndex, cUnitStateABQ) *
               (kbUnitCostPerResource(unitPickIndex, cResourceGold) +
               kbUnitCostPerResource(unitPickIndex, cResourceWood) +
               kbUnitCostPerResource(unitPickIndex, cResourceFood) +
               kbUnitCostPerResource(unitPickIndex, cResourceInfluence))) > 1000.0))));
         };
         
         if (isAffectingUnitPick(landUnitPickPrimary, unitType, cardFlags, tech) == true)
         {
            totalValue = totalValue * 1.4; // It's affecting what we're trying to train with highest priority.
         }
         else if (isAffectingUnitPick(landUnitPickSecondary, unitType, cardFlags, tech) == true)
         {
            totalValue = totalValue * 1.2; // It's affecting what we're trying to train with 2nd highest priority.
         }
         
         // Handle cards which should be sent early, for their respective age, for best value.
         if (((cardFlags & cHCCardFlagTrickleGold) == cHCCardFlagTrickleGold) ||
            ((cardFlags & cHCCardFlagTrickleWood) == cHCCardFlagTrickleWood) ||
            ((cardFlags & cHCCardFlagTrickleFood) == cHCCardFlagTrickleFood) ||
            ((cardFlags & cHCCardFlagTrickleXP) == cHCCardFlagTrickleXP) ||
            ((cardFlags & cHCCardFlagTrickleTrade) == cHCCardFlagTrickleTrade) ||
            (tech == cTechDEHCChichaBrewing) || (tech == cTechHCXPBankWagon) ||
            (tech == cTechHCBetterBanks) || (tech == cTechHCXPAdoption) ||
            (tech == cTechHCXPSpanishGold) || (tech == cTechHCXPOldWaysIroquois) ||
            (tech == cTechHCXPOldWaysSioux) || (tech == cTechHCXPOldWaysAztec) ||
            (tech == cTechDEHCOldWaysInca) || (tech == cTechDEHCJesuitInfluence))
         {
            totalValue = totalValue * 2.3;
         }
         
         // Handle cards which changes gather rate.
         if (((cardFlags & cHCCardFlagGatherRate) == cHCCardFlagGatherRate) &&
            (kbTechAffectsUnit(tech, cUnitTypeAbstractVillager) == true))
         {
            static int resourceTypes = -1;
            static int resourceSubTypes = -1;
            if (resourceTypes < 0)
            {
               resourceTypes = xsArrayCreateInt(9, 0, "Resource Types");
               resourceSubTypes = xsArrayCreateInt(9, 0, "Resource Sub Types");
               
               xsArraySetInt(resourceTypes, 0, cResourceFood);
               xsArraySetInt(resourceSubTypes, 0, cAIResourceSubTypeEasy);
               xsArraySetInt(resourceTypes, 1, cResourceFood);
               xsArraySetInt(resourceSubTypes, 1, cAIResourceSubTypeHunt);
               xsArraySetInt(resourceTypes, 2, cResourceFood);
               xsArraySetInt(resourceSubTypes, 2, cAIResourceSubTypeHerdable);
               xsArraySetInt(resourceTypes, 3, cResourceFood);
               xsArraySetInt(resourceSubTypes, 3, cAIResourceSubTypeFarm);
               xsArraySetInt(resourceTypes, 4, cResourceFood);
               xsArraySetInt(resourceSubTypes, 4, cAIResourceSubTypeFish);
               xsArraySetInt(resourceTypes, 5, cResourceWood);
               xsArraySetInt(resourceSubTypes, 5, cAIResourceSubTypeEasy);
               xsArraySetInt(resourceTypes, 6, cResourceGold);
               xsArraySetInt(resourceSubTypes, 6, cAIResourceSubTypeEasy);
               xsArraySetInt(resourceTypes, 7, cResourceGold);
               xsArraySetInt(resourceSubTypes, 7, cAIResourceSubTypeFarm);
               xsArraySetInt(resourceTypes, 8, cResourceGold);
               xsArraySetInt(resourceSubTypes, 8, cAIResourceSubTypeFish);
            }
            
            int resourceType = -1;
            int resourceSubType = -1;
            float numResourceGatherers = 0;
            float numGatherers = kbUnitCount(cMyID, cUnitTypeAbstractVillager, cUnitStateAlive);
            for (j = 0; < 9)
            {
               resourceType = xsArrayGetInt(resourceTypes, j);
               resourceSubType = xsArrayGetInt(resourceSubTypes, j);
               numResourceGatherers = aiGetNumberGatherers(cUnitTypeAbstractVillager, resourceType, resourceSubType);
               if (kbTechAffectsWorkRate(tech, resourceType, resourceSubType) == true)
               {
                  if ((numResourceGatherers / numGatherers) >= 0.35)
                  {
                     totalValue = totalValue * 2.3;
                  }
                  else
                  {
                     totalValue = totalValue * 1.1;
                  }
                  break;
               }
            }
         }
         
         // Don't send boat cards when we're ahead on the water.
         if (((cardFlags & cHCCardFlagMilitary) == cHCCardFlagMilitary) && ((cardFlags & cHCCardFlagWater) == cHCCardFlagWater) &&
            (gNetNavyValue < 0.0))
         {
            // ADDED: Oct 30, 2025: We still want to send on island maps when net = -1 (meaning no one has ships yet)
            if (gStartOnDifferentIslands != true || gNetNavyValue < -100.0)
            {
               totalValue = 0.1;
            }
            // END ADDED
         }
         
         // Slight prefererence for team cards when we have at least one ally (10% per ally).
         if ((cardFlags & cHCCardFlagTeam) == cHCCardFlagTeam)
         {
            totalValue = totalValue * (1.0 + 0.1 * getAllyCount());
         }
         
         if ((gDefensivelyOverrun == true) && (isMilitaryUnit == true))
         {
            totalValue = totalValue * 1.5; // Prioritize military units when under attack.
         }
         
         debugHCCards("We gave card " + kbGetTechName(tech) + " a total value of: " + totalValue);
         
         if (totalValue > bestCardValue)
         {
            bestCardValue = totalValue;
            bestCard = i;
            bestCardIsExtended = extended;
         }
      }
   }
   
   // We're aging up, are not under attack and are not missing any important shipment. Save this shipment for next age.
   if ((agingUp() == true) && (gDefensivelyOverrun == false) && (bestCardValue <= 450.0))
   {
      debugHCCards("We're aging up, delaying this shipment until then");
      return;
   }
   
   // Don't send more than 1 card in Exploration Age on hard+.
   if (cDifficultyCurrent >= cDifficultyHard)
   {
      static int numberCardsSentDuringAge1 = 0;
      if (age == cAge1)
      {
         if (numberCardsSentDuringAge1 >= 1)
         {
            debugHCCards("We only want 1 card at most during the Exploration Age");
            return;
         }
         numberCardsSentDuringAge1++;
      }
   }
   
   // We call this outside of the upcoming if statement for our debug to have the correct deck.
   if (bestCardIsExtended == false)
   {
      deck = gDefaultDeck;
   }
   else
   {
      deck = aiHCGetExtendedDeck();
   }
   
   if (bestCard >= 0)
   {
      // Where to drop shipment.
      if (cDifficultyCurrent >= cDifficultyExpert)
      {
         int gatherUnitID = -1;
         cardFlags = aiHCDeckGetCardFlags(deck, bestCard);
         
         isMilitaryUnit = (((cardFlags & cHCCardFlagMilitary) == cHCCardFlagMilitary) &&
            ((cardFlags & cHCCardFlagUnit) == cHCCardFlagUnit) && ((cardFlags & cHCCardFlagWater) == 0)) ||
            (kbProtoUnitIsType(cMyID, unitType, cUnitTypeLogicalTypeLandMilitary));
         
         if (isMilitaryUnit == true)
         {
            planID = aiPlanGetIDByTypeAndVariableType(cPlanCombat, cCombatPlanCombatType, cCombatPlanCombatTypeAttack);
            if ((planID >= 0) && (aiPlanGetVariableBool(planID, cCombatPlanAllowMoreUnitsDuringAttack, 0) == true))
            {
               if (cMyCiv == cCivJapanese)
               {
                  int daimyoQuery = createSimpleUnitQuery(cUnitTypeAbstractDaimyo, cMyID, cUnitStateAlive);
                  int numDaimyos = kbUnitQueryExecute(daimyoQuery);
                  for (i = 0; < numDaimyos)
                  {
                     int daimyoID = kbUnitQueryGetResult(daimyoQuery, i);
                     if (kbUnitGetPlanID(daimyoID) != planID)
                     {
                        continue;
                     }
                     gatherUnitID = daimyoID;
                  }
               }
               if (gatherUnitID < 0 && gForwardBaseID >= 0)
               {
                  gatherUnitID = findBestHCGatherUnit(gForwardBaseID);
               }
            }
         }
         
         if (gatherUnitID < 0)
         {
            gatherUnitID = findBestHCGatherUnit(kbBaseGetMainID(cMyID));
         }
         aiSetHCGatherUnit(gatherUnitID);
         debugHCCards("Setting HC gather point to unit: " + gatherUnitID + ".");
      }
      debugHCCards("Choosing card: " + kbGetTechName(aiHCDeckGetCardTechID(deck, bestCard)));
      aiHCDeckPlayCard(bestCard, bestCardIsExtended);
   }
}

//==============================================================================
// extraShipMonitor
// Watches for extra shipments... granted in bulk via scenario, or
// due to oversight in shipGrantedHandler()?
//==============================================================================
rule extraShipMonitor
inactive
minInterval 20
{
   if (kbResourceGet(cResourceShips) > 0)
   {
      shipGrantedHandler(); // Spend the surplus.
   }
}

//==============================================================================
// transportShipmentArrive()
// This is an event handler that gets called each time a HC shipment arrives.
//==============================================================================
void transportShipmentArrive(int techID = -1)
{
   debugHCCards("We've received a shipment with the name: " + kbGetTechName(techID));
   switch (techID)
   {
      case cTechDEHCREVCitizenshipHaiti:
      case cTechDEHCREVCitizenship:
      case cTechDEHCREVMinasGerais:
      case cTechDEHCREVAcehExports:
      case cTechDEHCREVDhimma:
      case cTechDEHCREVMXEmpresarioContracts:
      case cTechDEHCREVCitizenshipOutpost:
      case cTechDEHCREVCitizenshipChile:
      {
         // Intended core echo.
         debugCore("We've sent the card to enable our economy again!");
         cvOkToGatherFood = true;
         cvOkToGatherWood = true;
         cvOkToGatherGold = true;
         gRevolutionType = cRevolutionEconomic;
         gEconUnit = cUnitTypeSettler;
         gRevoltedAndCantBuild = false;
         if (gFishingBoatMaintainPlan > 0)
         {
            xsEnableRule("fishManager");
         }
         // Restore our Settler maintain nstuff.
         for (i = cAge1; <= cvMaxAge)
         {
            xsArraySetInt(gTargetSettlerCounts, i, xsArrayGetInt(gTargetSettlerCountsDefault, i));
         }
         // We have restored our array back to our default values but if our newly obtained gEconUnit has a lower bl than we saved
         // in our default array we need to adapt. For example the Dutch have >50 in their default array in cAge5 while their now
         // obtained Settler will have a 50 BL again.
         int buildLimit = kbGetBuildLimit(cMyID, gEconUnit);
         for (i = cAge1; <= cvMaxAge)
         {
            if (xsArrayGetInt(gTargetSettlerCounts, i) > buildLimit)
            {
               xsArraySetInt(gTargetSettlerCounts, i, buildLimit);
            }
         }
         updateSettlerCounts();
         popManager(false, true);
         break;
      }
      // These cards increases our Settler build limit by 5.
      case cTechHCBanks1:
      case cTechHCBanks2:
      {
         for (i = cAge1; <= cvMaxAge)
         {
            xsArraySetInt(gTargetSettlerCounts, i, xsArrayGetInt(gTargetSettlerCounts, i) + 5);
         }
         updateSettlersAndPopManager();
         break;
      }
      case cTechDEHCFedGoldRush: // USA Federal card that turns their Settler spawning into the Ottoman mechanic.
      {
         updateSettlersAndPopManager();
         // It only makes sense to enable this spawning tracker if we're not allowed to reach the build limit of our gEconUnit.
         int comparisonDifficulty = gSPC == true ? cDifficultyExpert : cDifficultyHard;
         if ((cDifficultyCurrent < comparisonDifficulty) || (cvMaxCivPop > -1))
         {
            debugHCCards("Turning on Rule 'toggleAutomaticSettlerSpawning' because we sent the Gold Rush card" +
               " and still have build limits to take into account");
            xsEnableRule("toggleAutomaticSettlerSpawning");
         }
         break;
      }
      case cTechHCGermantownFarmers:
      {
         createSimpleMaintainPlan(cUnitTypeSettlerWagon, kbGetBuildLimit(cMyID, cUnitTypeSettlerWagon), true,
            kbBaseGetMainID(cMyID), 1);
         break;
      }
      case cTechDEHCExtensiveFortificationsEuropean:
      {
         updateWantedTowers();
         break;
      }
      case cTechHCXPNewWaysSioux:    // Lakota New Ways card.
      case cTechHCXPNewWaysIroquois: // Haudenosaunee New Ways card.
      {
         xsEnableRule("arsenalUpgradeMonitor");
         break;
      }
      case cTechHCAdvancedArsenalGerman:
      case cTechHCAdvancedArsenal:
      case cTechDEHCSpringfieldArmory:
      case cTechDEHCMilaneseArsenal:
      {
         xsEnableRule("advancedArsenalUpgradeMonitor");
         // In case we get this card in Age2 we need to enable this rule now since otherwise
         // it won't be enabled until Age 3.
         xsEnableRule("arsenalUpgradeMonitor");
         xsEnableRule("arsenalConstructionMonitor");
         break;                                 
      }
      case cTechHCUnlockFactory:
      case cTechHCRobberBarons:
      case cTechHCUnlockFactoryGerman:
      case cTechHCRobberBaronsGerman:
      case cTechHCXPIndustrialRevolution:
      case cTechHCXPIndustrialRevolutionGerman:
      case cTechDEHCREVUnlockFactory:
      case cTechDEHCREVIndustrialRevolution:
      case cTechDEHCREVRobberBarons:
      case cTechDEHCFedNewHampshireManufacturing:
      case cTechDEHCPorfiriato:
      case cTechDEHCREVMXRobberBarons2:
      case cTechDEHCREVMXUnlockFactory:
      case cTechDEHCREVMXCaliforniaRobberBarons:
      case cTechDEHCREVFactoryPolish:
      case cTechDEHCREVFactoryPrussia:
      {
         if (cDifficultyCurrent >= cDifficultyHard)
         {
            if (xsIsRuleEnabled("factoryUpgradeMonitor") == false)
            {
               xsEnableRule("factoryUpgradeMonitor");
            }
         }
         if (xsIsRuleEnabled("factoryTacticMonitor") == false)
         {
            xsEnableRule("factoryTacticMonitor");
         }
         break;
      }
      case cTechHCUnlockFort:
      case cTechHCUnlockFortGerman:
      case cTechHCUnlockFortVauban:
      case cTechHCREVShipFortWagon:
      case cTechHCXPUnlockFort2:
      case cTechHCXPUnlockFort2German:
      case cTechDEHCREVShipFortWagonOutpost:
      case cTechDEHCKalmarCastle:
      case cTechDEHCImmigrantsRussian:
      case cTechDEHCFedPutnamEngineering:
      case cTechDEHCFedMXTriasFortifications:
      case cTechDEHCChapultepecCastle:
      case cTechDEHCREVMXShipFortWagon2:
      case cTechDEHCUnlockFort3:
      case cTechDEHCREVQuebec:
      case cTechDEHCVilniusFortifications:
      case cTechDEHCREVZaporozhianSich:
      case cTechDEHCREVTeutonCastle:
      {
         forwardBaseManager(); // Make sure our Fort Wagons are handled instantly.
         break;
      }
   }
}