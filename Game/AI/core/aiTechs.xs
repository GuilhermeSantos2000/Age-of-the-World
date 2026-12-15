//==============================================================================
/* aiTechs.xs

   This file contains stuffs for managing techs including age upgrades.

*/
//==============================================================================

//==============================================================================
// chooseEuropeanPolitician
// Chooses age-up politicians or revolutions for European civilizations
//==============================================================================
int chooseEuropeanPolitician()
{
   static int validRevolutions = -1; // List of Revolutions that are available to us this game.
   static int ageUpPoliticians = -1; // Array of available age-up politicians,
   static int politicianScores = -1; // Array used to calculate "scores" for different European politicians.
   if (validRevolutions == -1) // First run.
   {
      validRevolutions = xsArrayCreateInt(7, 0, "Valid Revolutions");
      ageUpPoliticians = xsArrayCreateInt(5, 0, "Ageup Politicians");
      politicianScores = xsArrayCreateInt(5, 0, "European Politicians");
   }
   
   int age = kbGetAge();
   int numPoliticianChoices = aiGetPoliticianListCount(age + 1);
   int numValidPoliticians = 0;
   int politician = -1;
   int randomizer = -1;
   int bestChoice = 0; // Only used for Fortress -> Industrial.
   int bestScore = 0;  // Only used for Fortress -> Industrial.

   int arraySize = xsArrayGetSize(ageUpPoliticians);
   for (int i = 0; i < arraySize; i++)
   {
      xsArraySetInt(ageUpPoliticians, i, -1); // Reset array.
   }
   
   debugTechs("Valid politicians:");
   switch (age)
   {
      case cAge1:
      {
         for (i = 0; i < numPoliticianChoices; i++)
         {
            politician = aiGetPoliticianListByIndex(cAge2, i);
            // Include certain politicians.
            if ((politician == cTechPoliticianQuartermaster) ||
               (politician == cTechPoliticianPhilosopherPrince) ||
               (politician == cTechPoliticianGovernor) ||
               (politician == cTechDEPoliticianLogisticianColonialDanish) ||
               (politician == cTechDEPoliticianLogisticianColonialPolish) ||
               (politician == cTechDEPoliticianLogisticianColonialRussian) ||
               (politician == cTechDEPoliticianLogisticianItalian) ||
               ((politician == cTechDEPoliticianInventorColonial) && (gStartOnDifferentIslands == true)))
            {
               debugTechs("" + kbGetTechName(politician));
               xsArraySetInt(ageUpPoliticians, numValidPoliticians, politician);
               numValidPoliticians++;
            }
         }
         randomizer = aiRandInt(numValidPoliticians);
         return (xsArrayGetInt(ageUpPoliticians, randomizer));
      }
      case cAge2:
      {
         for (i = 0; i < numPoliticianChoices; i++)
         {
            politician = aiGetPoliticianListByIndex(cAge3, i);
            // Only allow naval politicians on water maps.
            if (gHaveWaterSpawnFlag == false &&
               (politician == cTechPoliticianPirate ||
                politician == cTechPoliticianAdmiral ||
                politician == cTechPoliticianAdmiralMaltese ||
                politician == cTechPoliticianAdmiralOttoman))
            {
               continue;
            }

            // Exclude faster age up + merc politicians.
            if ((politician == cTechPoliticianExiledPrince) ||
               (politician == cTechDEPoliticianMercContractorFortress) ||
               (politician == cTechDEPoliticianMercContractorFortressDutch) ||
               (politician == cTechDEPoliticianMercContractorFortressOttoman) ||
               (politician == cTechDEPoliticianMercContractorFortressPortuguese) ||
               (politician == cTechDEPoliticianMercContractorFortressSwedish) ||
               (politician == cTechDEPoliticianMercContractorFortressBritish) ||
               (politician == cTechDEPoliticianMercContractorFortressPortuguese) ||
               (politician == cTechDEPoliticianMercContractorFortressItalian) ||
               (politician == cTechDEPoliticianMercContractorFortressMaltese))
            {
               continue;
            }
            debugTechs("" + kbGetTechName(politician));
            xsArraySetInt(ageUpPoliticians, numValidPoliticians, politician);
            numValidPoliticians++;
         }
         randomizer = aiRandInt(numValidPoliticians);
         return (xsArrayGetInt(ageUpPoliticians, randomizer));
      }
      case cAge3:
      {
         // Reset array, this is only needed for if we somehow have to create a plan for this age more than once.
         arraySize = xsArrayGetSize(politicianScores);
         for (i = 0; i < arraySize; i++)
         {
            xsArraySetInt(politicianScores, i, 0);
         }

         for (i = 0; i < numPoliticianChoices; i++)
         {
            // Include all politicians but weigh some more heavily.
            politician = aiGetPoliticianListByIndex(cAge4, i);
            debugTechs("" + kbGetTechName(politician));
            
            xsArraySetInt(ageUpPoliticians, numValidPoliticians, politician);
            if ((politician == cTechPoliticianEngineer) ||
                (politician == cTechPoliticianTycoon) ||
                (politician == cTechPoliticianEngineerPortuguese) ||
                (politician == cTechPoliticianViceroyPortuguese))
            {
               xsArraySetInt(politicianScores, i, 5);
            }

            // We don't want to pick a politician which ships a Fort Wagon when we're not allowed to build those.
            if (cvOkToBuildForts == false)
            {
               if ((politician == cTechDEPoliticianLogisticianRussian) ||
                  (politician == cTechDEPoliticianLogisticianOttoman) ||
                  (politician == cTechDEPoliticianLogistician))
               {
                  xsArraySetInt(politicianScores, i, -50);
               }
            }

            numValidPoliticians++;
            // Add a random bonus to every politician.
            randomizer = aiRandInt(10);
            xsArraySetInt(politicianScores, i, xsArrayGetInt(politicianScores, i) + randomizer);
         }
         
         // Choose politician with best score.
         for (i = 0; i < numValidPoliticians; i++)
         {
            if (xsArrayGetInt(politicianScores, i) >= bestScore)
            {
               bestScore = xsArrayGetInt(politicianScores, i);
               bestChoice = i;
            }
         }
         return (xsArrayGetInt(ageUpPoliticians, bestChoice));
      }
      case cAge4:
      {
         // Can't revolt in most HMs.
         // Can't revolt in independence mode.
         if ((cRandomMapName != "euItalianWars") && (cRandomMapName != "bphmthreekingdoms") && (cRandomMapName != "bpHMDanoSwedishWar") &&
             (cRandomMapName != "bpHMLivonianWar") && (cRandomMapName != "eunapoleonicwars") && (cRandomMapName != "eudeluge") &&
             (cRandomMapName != "eueightyyearswar") && (cRandomMapName != "eugreatnorthernwar") && (cRandomMapName != "eugreatturkishwar") &&
             (cRandomMapName != "eurussoturkwar") && aiGetGameMode() != cGameModeIndependence)
         {
            // Check if we can revolt.
            randomizer = aiRandInt(4); // 25% Chance.
            if ((cDifficultyCurrent >= cDifficultyModerate) && (gSPC == false) &&
               (randomizer == 0) && (gStartOnDifferentIslands == false) &&
               (xsGetTime() < 30 * 60 * 1000) && (aiTreatyActive() == false) && (kbGetPop() > gMaxPop * 0.60))
            {
               debugTechs("We've decided that we're going to revolt!");
               debugTechs("Valid revolutions:");
               int numValidRevolutions = 0;
               int revolution = -1;

               arraySize = xsArrayGetSize(gRevolutionList);
               for (i = 0; i < arraySize; i++)
               {
                  revolution = xsArrayGetInt(gRevolutionList, i);
                  if (kbTechGetStatus(revolution) == cTechStatusObtainable)
                  {
                     xsArraySetInt(validRevolutions, numValidRevolutions, revolution);
                     numValidRevolutions++;
                     debugTechs("" + kbGetTechName(revolution));
                  }
               }
               if (numValidRevolutions > 0) // Safety check or we research age0french XD.
               {
                  randomizer = aiRandInt(numValidRevolutions);
                  return (xsArrayGetInt(validRevolutions, randomizer));
               }
               else
               {
                  debugTechs("Found no valid revolutions, so never mind that idea.");
               }
            }
         }
         
         for (i = 0; i < numPoliticianChoices; i++)
         {
            politician = aiGetPoliticianListByIndex(cAge5, i);
            // Include certain politicians.
            if ((politician == cTechPoliticianGeneral) ||
                (politician == cTechPoliticianPresidente) ||
                (politician == cTechDEPoliticianInventor) ||
                (politician == cTechPoliticianGeneralBritish) ||
                (politician == cTechDEPoliticianRoyalistDanish) ||
                (politician == cTechDEPoliticianRoyalistDutch) ||
                (politician == cTechDEPoliticianRoyalistItalian) ||
                (politician == cTechDEPoliticianBlackDukeGerman) ||
                (politician == cTechDEPoliticianGeneralItalian) ||
                (politician == cTechPoliticianGeneralOttoman) ||
                (politician == cTechDEPoliticianRoyalistPolish) ||
                (politician == cTechDEPoliticianRoyalistRussian) ||
                (politician == cTechDEPoliticianGeneralSwedish) ||
                (politician == cTechDEPoliticianRoyalistSwedish))
            {
               debugTechs("" + kbGetTechName(politician));
               xsArraySetInt(ageUpPoliticians, numValidPoliticians, politician);
               numValidPoliticians++;
            }
         }
         
         // If we didn't revolt we use this logic.
         randomizer = aiRandInt(numValidPoliticians);
         return (xsArrayGetInt(ageUpPoliticians, randomizer));
      }
   }
   return -1; // This should never hit.
}

//==============================================================================
/* chooseNativeCouncilMember
   Chooses age-up council members for native civilizations.
 
   Aztec:
   1: The Messenger
   2: The Shaman
   3: The Warrior or The Wisewoman.
   4: The one we didn't pick at 3
   Ignore The Chief completely.
   
   Haud: 
   1: The Chief
   2: The Shaman
   3: The Wisewoman or The Warrior
   4: The one we didn't pick at 3
   Ignore The Messenger completely.
   
   Lakota: 
   1: The Chief
   2: The Wisewoman
   3: The Warrior or the Shaman
   4: The one we didn't pick at 3
   Ignore The Messenger completely.

   Inca:
   1: The Chief or The Elder
   2: The one we didn't pick at 1
   3: The Wise Woman or The Warrior
   4: The one we didn't pick at 3
   Ignore The Messenger completely.
*/
//==============================================================================
int chooseNativeCouncilMember()
{
   switch (kbGetAge())
   {
      case cAge1:
      {
         if (cMyCiv == cCivXPAztec)
         {
            return cTechTribalAztecYouth2;
         }
         else if (cMyCiv == cCivXPIroquois)
         {
            return cTechTribalIroquoisChief2;
         }
         else if (cMyCiv == cCivXPSioux)
         {
            return cTechTribalSiouxChief2;
         }
         else if (cMyCiv == cCivDEInca)
         {
            if (aiRandInt(2) == 0)
            {
               return cTechTribalIncaChief2;
            }
            else
            {
               return cTechTribalIncaShaman2;
            }
         }
         break;
      }
      case cAge2:
      {
         if (cMyCiv == cCivXPAztec)
         {
            return cTechTribalAztecShaman3;
         }
         else if (cMyCiv == cCivXPIroquois)
         {
            return cTechTribalIroquoisShaman3;
         }
         else if (cMyCiv == cCivXPSioux)
         {
            return cTechTribalSiouxWisewoman3;
         }
         else if (cMyCiv == cCivDEInca)
         {
            if (kbTechGetStatus(cTechTribalIncaChief2) == cTechStatusActive)
            {
               return cTechTribalIncaShaman3;
            }
            else
            {
               return cTechTribalIncaChief3;
            }
         }
         break;
      }
      case cAge3:
      {
         if (cMyCiv == cCivXPAztec)
         {
            if (aiRandInt(2) == 0)
            {
               return cTechTribalAztecWarrior4;
            }
            else
            {
               return cTechTribalAztecWisewoman4;
            }
         }
         else if (cMyCiv == cCivXPIroquois)
         {
            if (aiRandInt(2) == 0)
            {
               return cTechTribalIroquoisWarrior4;
            }
            else
            {
               return cTechTribalIroquoisWisewoman4;
            }
         }
         else if (cMyCiv == cCivXPSioux)
         {
            if (aiRandInt(2) == 0)
            {
               return cTechTribalSiouxWarrior4;
            }
            else
            {
               return cTechTribalSiouxShaman4;
            }
         }
         else if (cMyCiv == cCivDEInca)
         {
            if (aiRandInt(2) == 0)
            {
               return cTechTribalIncaWarrior4;
            }
            else
            {
               return cTechTribalIncaWisewoman4;
            }
         }
         break;
      }
      case cAge4:
      {
         if (cMyCiv == cCivXPAztec)
         {
            if (kbTechGetStatus(cTechTribalAztecWarrior4) == cTechStatusActive)
            {
               return cTechTribalAztecWisewoman5;
            }
            else
            {
               return cTechTribalAztecWarrior5;
            }
         }
         else if (cMyCiv == cCivXPIroquois)
         {
            if (kbTechGetStatus(cTechTribalIroquoisWarrior4) == cTechStatusActive)
            {
               return cTechTribalIroquoisWisewoman5;
            }
            else
            {
               return cTechTribalIroquoisWarrior5;
            }
         }
         else if (cMyCiv == cCivXPSioux)
         {
            if (kbTechGetStatus(cTechTribalSiouxWarrior4) == cTechStatusActive)
            {
               return cTechTribalSiouxShaman5;
            }
            else
            {
               return cTechTribalSiouxWarrior5;
            }
         }
         else if (cMyCiv == cCivDEInca)
         {
            if (kbTechGetStatus(cTechTribalIncaWarrior4) == cTechStatusActive)
            {
               return cTechTribalIncaWisewoman5;
            }
            else
            {
               return cTechTribalIncaWarrior5;
            }
         }
         break;
      }
   }
   return -1; // This should never hit.
}

//==============================================================================
/* chooseAsianWonder
   Chooses age-up Wonders for Asian civilizations.
   
   Chinese:
   1: Summer Palace or Porcelain Tower
   2: The one we didn't pick at 1
   3: Confucian or Temple of Heaven
   4: The one we didn't pick at 3
   Ignore White Pagoda completely.
   
   India:
   1: Agra Fort
   2: Taj Mahal or Tower of Victory
   3: Karni Mata or Charminar Gate
   4: The one we didn't pick at 2 or 3.
   
   Japanese:
   1: Torii Gates or Toshogu Shrine
   2: Golden Pavilion
   3: Shogunate
   4: Giant Buddha or the one we didn't pick at 1.
*/
//==============================================================================
int chooseAsianWonder()
{
   switch (kbGetAge())
   {
      case cAge1:
      {
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWCSummerPalace2;
            }
            else
            {
               return cUnitTypeypWCPorcelainTower2;
            }
         }
         else if (cMyCiv == cCivIndians || cMyCiv == cCivSPCIndians)
         {
            return cUnitTypeypWIAgraFort2;
         }
         else if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWJToriiGates2;
            }
            else
            {
               return cUnitTypeypWJToshoguShrine2;
            }
         }
         break;
      }
      case cAge2:
      {
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            if (kbTechGetStatus(cTechYPWonderChineseSummerPalace3) == cTechStatusObtainable)
            {
               return cUnitTypeypWCSummerPalace3;
            }
            else
            {
               return cUnitTypeypWCPorcelainTower3;
            }
         }
         else if (cMyCiv == cCivIndians || cMyCiv == cCivSPCIndians)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWITajMahal3;
            }
            else
            {
               return cUnitTypeypWITowerOfVictory3;
            }
         }
         else if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
         {
            return cUnitTypeypWJGoldenPavillion3;
         }
         break;
      }
      case cAge3:
      {
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWCConfucianAcademy4;
            }
            else
            {
               return cUnitTypeypWCTempleOfHeaven4;
            }
         }
         else if (cMyCiv == cCivIndians || cMyCiv == cCivSPCIndians)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWIKarniMata4;
            }
            else
            {
               return cUnitTypeypWICharminarGate4;
            }
         }
         else if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
         {
            return cUnitTypeypWJShogunate4;
         }
         break;
      }
      case cAge4:
      {
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            if (kbTechGetStatus(cTechYPWonderChineseConfucianAcademy5) == cTechStatusObtainable)
            {
               return cUnitTypeypWCConfucianAcademy5;
            }
            else
            {
               return cUnitTypeypWCTempleOfHeaven5;
            }
         }
         else if (cMyCiv == cCivIndians || cMyCiv == cCivSPCIndians)
         {
            if (aiRandInt(2) == 0)
            {
               if (kbTechGetStatus(cTechYPWonderIndianTajMahal5) == cTechStatusObtainable)
               {
                  return cUnitTypeypWITajMahal5;
               }
               else
               {
                  return cUnitTypeypWITowerOfVictory5;
               }
            }
            else
            {
               if (kbTechGetStatus(cTechYPWonderIndianKarniMata5) == cTechStatusObtainable)
               {
                  return cUnitTypeypWIKarniMata5;
               }
               else
               {
                  return cUnitTypeypWICharminarGate5;
               }
            }
         }
         else if (cMyCiv == cCivJapanese || cMyCiv == cCivSPCJapanese || cMyCiv == cCivSPCJapaneseEnemy)
         {
            if (aiRandInt(2) == 0)
            {
               return cUnitTypeypWJGiantBuddha5;
            }
            else
            {
               if (kbTechGetStatus(cTechYPWonderJapaneseToriiGates5) == cTechStatusObtainable)
               {
                  return cUnitTypeypWJToriiGates5;
               }
               else
               {
                  return cUnitTypeypWJToshoguShrine5;
               }
            }
         }
         break;
      }
   }
   
   return -1; // This should never hit.
}

//==============================================================================
// chooseAfricanAlliance
// Chooses age-up alliance for African civilizations.
//==============================================================================
int chooseAfricanAlliance()
{
   int age = kbGetAge();
   int numAllianceChoices = aiGetPoliticianListCount(age + 1);
   int numValidAlliances = 0;
   int alliance = -1;
   static int africanAlliances = -1;
   if (africanAlliances == -1)
   {
      africanAlliances = xsArrayCreateInt(8, 0, "African Alliances");
   }
   for (i = 0; < 8)
   {
      xsArraySetInt(africanAlliances, i, -1); // Reset array.
   }
   
   // Fill the array with Alliances that are deemed suitable to chose from.
   // Exclude the ones we don't want is what's done below.
   switch (age)
   {
      case cAge1:
      {
         for (i = 0; < numAllianceChoices)
         {
            alliance = aiGetPoliticianListByIndex(cAge2, i);
            if ((alliance != cTechDEAllegianceJesuit2) && (alliance != cTechDEAllegianceHabesha2) &&
               (alliance != cTechDEAllegianceMoroccan2) && (alliance != cTechDEAllegianceAkan2))
            {
               xsArraySetInt(africanAlliances, numValidAlliances, alliance);
               numValidAlliances++;
            }
         }
         break;
      }
      case cAge2:
      {
         for (i = 0; < numAllianceChoices)
         {
            alliance = aiGetPoliticianListByIndex(cAge3, i);
            if ((alliance != cTechDEAllegianceHabesha3) && (alliance != cTechDEAllegianceIndian3) &&
               (alliance != cTechDEAllegianceMoroccan3) && (alliance != cTechDEAllegianceFulani3))
            {
               xsArraySetInt(africanAlliances, numValidAlliances, alliance);
               numValidAlliances++;
            }
         }
         break;
      }
      case cAge3:
      {
         for (i = 0; < numAllianceChoices)
         {
            alliance = aiGetPoliticianListByIndex(cAge4, i);
            if ((alliance != cTechDEAllegianceHabesha4) && (alliance != cTechDEAllegianceIndian4) &&
               (alliance != cTechDEAllegianceFulani4) && (alliance != cTechDEAllegianceMoroccan4) &&
               (alliance != cTechDEAllegianceYoruba4))
            {
               xsArraySetInt(africanAlliances, numValidAlliances, alliance);
               numValidAlliances++;
            }
         }
         break;
      }
      case cAge4:
      {
         for (i = 0; < numAllianceChoices)
         {
            alliance = aiGetPoliticianListByIndex(cAge5, i);
            if ((alliance != cTechDEAllegianceHabesha5) && (alliance != cTechDEAllegianceIndian5) &&
               (alliance != cTechDEAllegianceArab5) && (alliance != cTechDEAllegianceFulani5) &&
               (alliance != cTechDEAllegianceMoroccan5) && (alliance != cTechDEAllegianceYoruba5))
            {
               xsArraySetInt(africanAlliances, numValidAlliances, alliance);
               numValidAlliances++;
            }
         }
         break;
      }
   }
   
   alliance = xsArrayGetInt(africanAlliances, aiRandInt(numValidAlliances));
   
   debugTechs("Alliances to chose from:");
   for (i = 0; < numValidAlliances)
   {
      debugTechs(kbGetTechName(xsArrayGetInt(africanAlliances, i)));
   }
   
   return alliance;
}

//==============================================================================
// chooseAmericanFederalState
// Chooses age-up Federal States for the United States civilization.
//==============================================================================
int chooseAmericanFederalState()
{
   int age = kbGetAge();
   int numFederalStateChoices = aiGetPoliticianListCount(age + 1);
   int numValidFederalStates = 0;
   int federalState = -1;
   static int americanFederalStates = -1;
   if (americanFederalStates == -1)
   {
      americanFederalStates = xsArrayCreateInt(0, 0, "United States Federal States");
   }
   xsArrayResizeInt(americanFederalStates, numFederalStateChoices);
   for (int i = 0; i < numValidFederalStates; i++)
   {
      xsArraySetInt(americanFederalStates, i, -1); // Reset array.
   }
   
   // Fill the array with Alliances that are deemed suitable to chose from.
   // Exclude the ones we don't want is what's done below.
   switch (age)
   {
      case cAge1:
      {
         for (i = 0; i < numFederalStateChoices; i++)
         {
            federalState = aiGetPoliticianListByIndex(cAge2, i);
            if ((federalState != cTechDEPoliticianFederalMassachusetts) &&
               (federalState != cTechDEPoliticianFederalVirginia) &&
               (federalState != cTechDEPoliticianFederalPennsylvania) &&
               (federalState != cTechDEPoliticianFederalRhodeIsland))
            {  // Basically we always age up with Delaware.
                  xsArraySetInt(americanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge2:
      {
         for (i = 0; i < numFederalStateChoices; i++)
         {
            federalState = aiGetPoliticianListByIndex(cAge3, i);
            if ((federalState != cTechDEPoliticianFederalIndiana) &&
               (federalState != cTechDEPoliticianFederalMaryland))
            {
               xsArraySetInt(americanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge3:
      {
         for (i = 0; i < numFederalStateChoices; i++)
         {
            federalState = aiGetPoliticianListByIndex(cAge4, i);
            if ((federalState != cTechDEPoliticianFederalVermont) &&
               (federalState != cTechDEPoliticianFederalCalifornia))
            {
               xsArraySetInt(americanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge4:
      {
         for (i = 0; i < numFederalStateChoices; i++)
         {
            federalState = aiGetPoliticianListByIndex(cAge5, i);
            if (federalState != cTechDEPoliticianFederalNewYork)
            {
               if (((federalState != cTechDEPoliticianFederalTexas) && (federalState != cTechDEPoliticianFederalFlorida)) ||
                  (cvOkToBuildForts == true))
               {
                  xsArraySetInt(americanFederalStates, numValidFederalStates, federalState);
                  numValidFederalStates++;
               }
            }
         }
         break;
      }
   }
   
   federalState = xsArrayGetInt(americanFederalStates, aiRandInt(numValidFederalStates));
   
   debugTechs("Federal States to chose from:");
   for (i = 0; i < numValidFederalStates; i++)
   {
      debugTechs(kbGetTechName(xsArrayGetInt(americanFederalStates, i)));
   }
   
   return federalState;
}

//==============================================================================
// chooseMexicanFederalState
// Chooses age-up Federal States for the Mexican civilization.
//==============================================================================
int chooseMexicanFederalState()
{
   int age = kbGetAge();
   int numFederalStateChoices = aiGetPoliticianListCount(age + 1);
   int numValidFederalStates = 0;
   int federalState = -1;
   static int mexicanFederalStates = -1;
   if (mexicanFederalStates == -1)
   {
      mexicanFederalStates = xsArrayCreateInt(0, 0, "Mexican Federal States");
   }
   xsArrayResizeInt(mexicanFederalStates, numFederalStateChoices);
   for (i = 0; < numFederalStateChoices)
   {
      xsArraySetInt(mexicanFederalStates, i, -1); // Reset array.
   }
   
   // Fill the array with Alliances that are deemed suitable to chose from.
   // Exclude the ones we don't want is what's done below.
   switch (age)
   {
      case cAge1:
      {
         for (i = 0; < numFederalStateChoices)
         {
            federalState = aiGetPoliticianListByIndex(cAge2, i);
            if ((federalState != cTechDEPoliticianFederalMXDurango) &&
               ((federalState != cTechDEPoliticianFederalMXMichoacan) || (gNavyMap == true)))
            {
               xsArraySetInt(mexicanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge2:
      {
         for (i = 0; < numFederalStateChoices)
         {
            federalState = aiGetPoliticianListByIndex(cAge3, i);
            if ((federalState != cTechDEPoliticianFederalMXSinaloa) ||
               (gNavyMap == true) && (federalState != cTechDEPoliticianFederalMXSonora) ||
               ((gTimeForPlantations == false) && (gTimeToFarm == false)))
            {
               xsArraySetInt(mexicanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge3:
      {
         for (i = 0; < numFederalStateChoices)
         {
            federalState = aiGetPoliticianListByIndex(cAge4, i);
            if ((federalState != cTechDEPoliticianFederalMXTamaulipas) || (gNavyMap == true))
            {
               xsArraySetInt(mexicanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
      case cAge4:
      {
         for (i = 0; < numFederalStateChoices)
         {
            federalState = aiGetPoliticianListByIndex(cAge5, i);
            if (((federalState != cTechDEPoliticianFederalMXPuebla) && (federalState != cTechDEPoliticianFederalMXVeracruz)) ||
               (cvOkToBuildForts == true))
            {
               xsArraySetInt(mexicanFederalStates, numValidFederalStates, federalState);
               numValidFederalStates++;
            }
         }
         break;
      }
   }
   
   federalState = xsArrayGetInt(mexicanFederalStates, aiRandInt(numValidFederalStates));
   
   debugTechs("Federal States to chose from:");
   for (i = 0; < numValidFederalStates)
   {
      debugTechs(kbGetTechName(xsArrayGetInt(mexicanFederalStates, i)));
   }
   
   return federalState;
}

//==============================================================================
/* ageUpgradeMonitor
   In this rule we decide what age up option we must go for,
   and what resource priority we must give it.
*/
//==============================================================================
rule ageUpgradeMonitor
inactive
group tcComplete
minInterval 10
{
   int wonderToBuild = -1; // Used for Asian logic.
   int politician = -1;    // Used for non-Asian logic.
   int age = kbGetAge();
   int time = xsGetTime();
   int firstAgeUpTime = xsArrayGetInt(gFirstAgeTime, age + 1);
   int timeWeEnteredThisAge = xsArrayGetInt(gMyAgeTime, age);
   
   debugTechs("--- Running rule ageUpgradeMonitor ---");
   if (age >= aiGetMaxAge())
   {
      debugTechs("We've reached the max age we're allowed to reach, disabling.");
      xsDisableRule("ageUpgradeMonitor");
      return;
   }
   if (age >= cvMaxAge)
   {
      debugTechs("We're already in our cvMaxAge.");
      return;
   }

   // 12 -> 10 -> 8 -> 6 -> 5 -> 4 minutes.
   int maxSlackingDuration = selectByDifficulty(12 * 60 * 1000, 10 * 60 * 1000, 8 * 60 * 1000, 6 * 60 * 1000, 5 * 60 * 1000, 4 * 60 * 1000);
   // 20 -> 15 -> 12 -> 10 -> 9 -> 8 minutes.
   int maxWantedDuration = selectByDifficulty(20 * 60 * 1000, 15 * 60 * 1000, 12 * 60 * 1000, 10 * 60 * 1000, 9 * 60 * 1000, 8 * 60 * 1000);
   if (age >= cAge4)
   {
      // Reaching Imperial can take a while.
      maxWantedDuration *= 2;
      maxSlackingDuration *= 2;
   }
   int ageUpPriority = 48; // Start at 48, potentially increase.
   if (gDefensivelyOverrun == false || age == cAge1)
   {
      if (age == cAge1)
      {
         ageUpPriority = 52;
         debugTechs("We're in the Exploration Age, we always want high age up priority.");
      }
      else if (firstAgeUpTime != -1 && (firstAgeUpTime + maxSlackingDuration) < time)
      {
         ageUpPriority = 52;
         debugTechs("Another player has aged up long before us, we need to catch up, increasing age up priority.");
      }
      else if ((timeWeEnteredThisAge + maxWantedDuration) < time)
      {
         ageUpPriority = 52;
         debugTechs("We've been in this age since " + turnNumberIntoTimeDisplay(timeWeEnteredThisAge) +
            ", we need to move on, increasing age up priority.");
      }
   }
   else
   {
      debugTechs("We're defensively overrun, don't even consider bumping up our priority.");
   }
   
   debugTechs("Our ageUpPriority (resource priority) is: " + ageUpPriority + ".");
   
   // If we already have a plan let's see if it's still valid, otherwise destroy.
   if (aiPlanGetIsIDValid(gAgeUpResearchPlan) == true)
   {
      aiPlanSetDesiredResourcePriority(gAgeUpResearchPlan, ageUpPriority);
   }
   // We have no plan yet so create one.
   else
   {
      if (civIsAsian() == false)
      {
         // Try to research the preferred politician / council member / alliance / federal state.
         if (civIsNative() == true)
         {
            politician = chooseNativeCouncilMember();
         }
         else if (civIsAfrican() == true)
         {
            politician = chooseAfricanAlliance();
         }
         else if (cMyCiv == cCivDEAmericans)
         {
            politician = chooseAmericanFederalState();
         }
         else if (cMyCiv == cCivDEMexicans)
         {
            politician = chooseMexicanFederalState();
         }
         else // European.
         {
            politician = chooseEuropeanPolitician();
         }
         
         if (politician < 0) // We somehow failed to get a valid age up option so chose the one at index 0.
         {
            politician = aiGetPoliticianListByIndex(age + 1, 0);
            aiEchoWarning("We failed to pick an age up option! Choosing first option from failsafe: " + kbGetTechName(politician));
         }
         
         // We have managed to pick a politician / council member / alliance / federal state (or got defaulted to index 0).
         // So let's create the research plan. If we somehow still don't have one we just don't make a plan.
         if (politician >= 0)
         {
            // We search for buildings with AgeUpBuilding abstract type which includes the command post in historical maps.
            gAgeUpResearchPlan = createSimpleResearchPlan(politician, cUnitTypeAgeUpBuilding, cEmergencyEscrowID, 99, ageUpPriority);
            aiPlanSetEventHandler(gAgeUpResearchPlan, cPlanEventStateChange, "ageUpEventHandler");
         }
         else
         {
            aiEchoWarning("We completely failed to pick an age up option to make an age up plan for, how could this happen?");
         }
      }
      else
      {
         int mainBaseID = kbBaseGetMainID(cMyID);
         if (mainBaseID == -1)
         {
            debugTechs("We have no mainbase, can't build a Wonder either.");
            return;
         }
         // We are Asian, time to build a Wonder.
         wonderToBuild = chooseAsianWonder();
         if (wonderToBuild >= 0)
         {
            gAgeUpResearchPlan = createSimpleBuildPlan(wonderToBuild, 1, 100, true, cEmergencyEscrowID, mainBaseID, 4);
            aiPlanSetDesiredResourcePriority(gAgeUpResearchPlan, ageUpPriority);
            aiPlanSetEventHandler(gAgeUpResearchPlan, cPlanEventStateChange, "ageUpEventHandler");
            debugTechs("Created build plan for " + kbGetProtoUnitName(wonderToBuild) + ".");
         }
         else
         {
            aiEchoWarning("We failed to pick a Wonder, how could this happen?");
         }
      }
   }
}

//==============================================================================
// ageUpEventHandler
//==============================================================================
void ageUpEventHandler(int planID = -1)
{
   int state = aiPlanGetState(planID);
   // We save the Wonder we are going to construct in this variable.
   static int buildingPUID = -1;
   
   if (state == -1)
   {
      // Also make sure this building exists, because invalid state could also mean the plan failed.
      if ((civIsAsian() == true) && (getUnit(buildingPUID, cMyID, cUnitStateAlive) >= 0))
      {
         if ((cMyCiv == cCivChinese) || (cMyCiv == cCivSPCChinese))
         {
            switch (buildingPUID)
            {
               case cUnitTypeypWCWhitePagoda2:
               case cUnitTypeypWCWhitePagoda3:
               case cUnitTypeypWCWhitePagoda4:
               case cUnitTypeypWCWhitePagoda5:
               {
                  gWhitePagodaPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gWhitePagodaPUID));
                  break;
               }
               case cUnitTypeypWCSummerPalace2:
               case cUnitTypeypWCSummerPalace3:
               case cUnitTypeypWCSummerPalace4:
               case cUnitTypeypWCSummerPalace5:
               {
                  gSummerPalacePUID = buildingPUID;
                  xsEnableRule("summerPalaceTacticMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gSummerPalacePUID));
                  break;
               }
               case cUnitTypeypWCConfucianAcademy2:
               case cUnitTypeypWCConfucianAcademy3:
               case cUnitTypeypWCConfucianAcademy4:
               case cUnitTypeypWCConfucianAcademy5:
               {
                  gConfucianAcademyPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gConfucianAcademyPUID));
                  break;
               }
               case cUnitTypeypWCTempleOfHeaven2:
               case cUnitTypeypWCTempleOfHeaven3:
               case cUnitTypeypWCTempleOfHeaven4:
               case cUnitTypeypWCTempleOfHeaven5:
               {
                  gTempleOfHeavenPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gTempleOfHeavenPUID));
                  break;
               }
               case cUnitTypeypWCPorcelainTower2:
               case cUnitTypeypWCPorcelainTower3:
               case cUnitTypeypWCPorcelainTower4:
               case cUnitTypeypWCPorcelainTower5:
               {
                  gPorcelainTowerPUID = buildingPUID;
                  xsEnableRule("porcelainTowerTacticMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gPorcelainTowerPUID));
                  break;
               }
            }
         }
         else if ((cMyCiv == cCivIndians) || (cMyCiv == cCivSPCIndians))
         {
            switch (buildingPUID)
            {
               case cUnitTypeypWIAgraFort2:
               case cUnitTypeypWIAgraFort3:
               case cUnitTypeypWIAgraFort4:
               case cUnitTypeypWIAgraFort5:
               {
                  gAgraFortPUID = buildingPUID;
                  xsEnableRule("agraFortUpgradeMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gAgraFortPUID));
                  break;
               }
               case cUnitTypeypWICharminarGate2:
               case cUnitTypeypWICharminarGate3:
               case cUnitTypeypWICharminarGate4:
               case cUnitTypeypWICharminarGate5:
               {
                  gCharminarGatePUID = buildingPUID;
                  xsEnableRule("mansabdarMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gCharminarGatePUID));
                  break;
               }
               case cUnitTypeypWIKarniMata2:
               case cUnitTypeypWIKarniMata3:
               case cUnitTypeypWIKarniMata4:
               case cUnitTypeypWIKarniMata5:
               {
                  gKarniMataPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gKarniMataPUID));
                  break;
               }
               case cUnitTypeypWITajMahal2:
               case cUnitTypeypWITajMahal3:
               case cUnitTypeypWITajMahal4:
               case cUnitTypeypWITajMahal5:
               {
                  gTajMahalPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gTajMahalPUID));
                  break;
               }
               case cUnitTypeypWITowerOfVictory2:
               case cUnitTypeypWITowerOfVictory3:
               case cUnitTypeypWITowerOfVictory4:
               case cUnitTypeypWITowerOfVictory5:
               {
                  gTowerOfVictoryPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gTowerOfVictoryPUID));
                  break;
               }
            }
         }
         else // We're Japanese.
         {
            switch (buildingPUID)
            {
               case cUnitTypeypWJGiantBuddha2:
               case cUnitTypeypWJGiantBuddha3:
               case cUnitTypeypWJGiantBuddha4:
               case cUnitTypeypWJGiantBuddha5:
               {
                  gGreatBuddhaPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gGreatBuddhaPUID));
                  break;
               }
               case cUnitTypeypWJGoldenPavillion2:
               case cUnitTypeypWJGoldenPavillion3:
               case cUnitTypeypWJGoldenPavillion4:
               case cUnitTypeypWJGoldenPavillion5:
               {
                  gGoldenPavilionPUID = buildingPUID;
                  // The default tactic of the Golden Pavilion is good otherwise (ranged damage).
                  if (cDifficultyCurrent < gDifficultyExpert)
                  {
                     int goldenPavilionID = getUnit(gGoldenPavilionPUID, cMyID, cUnitStateAlive);
                     // It's nearly impossible that this fails of course.
                     if (goldenPavilionID >= 0)
                     {
                        aiUnitSetTactic(goldenPavilionID, cTacticUnitHitpoints);
                     }
                  }
                  xsEnableRule("advancedArsenalUpgradeMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gGoldenPavilionPUID));
                  break;
               }
               case cUnitTypeypWJShogunate2:
               case cUnitTypeypWJShogunate3:
               case cUnitTypeypWJShogunate4:
               case cUnitTypeypWJShogunate5:
               {
                  gTheShogunatePUID = buildingPUID;
                  xsEnableRule("daimyoMonitor");
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gTheShogunatePUID));
                  break;
               }
               case cUnitTypeypWJToriiGates2:
               case cUnitTypeypWJToriiGates3:
               case cUnitTypeypWJToriiGates4:
               case cUnitTypeypWJToriiGates5:
               {
                  gToriiGatesPUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gToriiGatesPUID));
                  break;
               }
               case cUnitTypeypWJToshoguShrine2:
               case cUnitTypeypWJToshoguShrine3:
               case cUnitTypeypWJToshoguShrine4:
               case cUnitTypeypWJToshoguShrine5:
               {
                  gToshoguShrinePUID = buildingPUID;
                  debugTechs("Wonder I built: " + kbGetProtoUnitName(gToshoguShrinePUID));
                  break;
               }
            }
         }
      }
      
      gAgeUpResearchPlan = -1;
   }
   else if (civIsAsian() == true)
   {
      buildingPUID = aiPlanGetVariableInt(planID, cBuildPlanBuildingTypeID, 0);
      debugTechs("We are planning to construct this Wonder : " + kbGetProtoUnitName(buildingPUID));
   }
   
   // Force an update of resource distribution to prepare for stuffs after aging up.
   if (cDifficultyCurrent <= cDifficultyHard)
   {
      return;
   }
   if ((state == cPlanStateResearch) || (state == cPlanStateBuild))
   {
      if (xsIsRuleEnabled("ageTransitionManager") == false)
      {
         xsEnableRule("ageTransitionManager");
      }
   }
}

//==============================================================================
// ageUpHandler
//==============================================================================
void ageUpHandler(int playerID = -1)
{
   debugTechs("ageUpHandler is called, player " + playerID + " aged up!");
   int age = kbGetAgeForPlayer(playerID);
   bool firstToAge = true; // Set true if this player is the first to reach that age, false otherwise.
   bool lastToAge = true;  // Set true if this player is the last to reach this age, false otherwise.
   int slowestPlayer = -1;
   int lowestAge = 100000;
   int lowestCount = 0; // How many players are still in the lowest age?
   static int foundFirstInAge = 0;

   if (playerID == cMyID)
   {
      xsArraySetInt(gMyAgeTime, age, xsGetTime());
      switch (age)
      {
         // Interval of 0 means we pick up this age up instantly.
         case cAge2:
         {
            xsSetRuleMinInterval("age2Monitor", 0);
            break;
         }
         case cAge3:
         {
            xsSetRuleMinInterval("age3Monitor", 0);
            break;
         }
         case cAge4:
         {
            xsSetRuleMinInterval("age4Monitor", 0);
            break;
         }
         case cAge5:
         {
            xsSetRuleMinInterval("age5Monitor", 0);
            break;
         }
      }
   }

   if ((foundFirstInAge & (1 << age)) == 0)
   {
      foundFirstInAge |= 1 << age;
   }
   else
   {
      firstToAge = false;
   }
   
   for (index = 1; < cNumberPlayers)
   {
      if (index != playerID)
      {
         if (kbGetAgeForPlayer(index) < age)
         {
            lastToAge = false; // Someone is still behind playerID.
         }
      }
      if (kbGetAgeForPlayer(index) < lowestAge)
      {
         lowestAge = kbGetAgeForPlayer(index);
         slowestPlayer = index;
         lowestCount = 1;
      }
      else
      {
         if (kbGetAgeForPlayer(index) == lowestAge)
         {
            lowestCount = lowestCount + 1;
         }
      }
   }
   
   if ((firstToAge == true) && (age >= cAge3))
   {
      switch (age) // We don't save times for first to Commerce since we don't use that info.
      {
         case cAge3:
         {
            xsArraySetInt(gFirstAgeTime, cAge3, xsGetTime());
            debugTechs("Time the first player reached the Fortress Age: " + xsArrayGetInt(gFirstAgeTime, cAge3));
            break;
         }
         case cAge4:
         {
            xsArraySetInt(gFirstAgeTime, cAge4, xsGetTime());
            debugTechs("Time the first player reached the Industrial Age: " + xsArrayGetInt(gFirstAgeTime, cAge4));
            break;
         }
         case cAge5:
         {
            xsArraySetInt(gFirstAgeTime, cAge5, xsGetTime());
            debugTechs("Time the first player reached the Imperial Age: " + xsArrayGetInt(gFirstAgeTime, cAge5));
            break;
         }
      }
   }
   
   if ((firstToAge == true) && (age == cAge2))
   {
      if ((kbIsPlayerAlly(playerID) == true) && (playerID != cMyID))
      {
         sendStatement(playerID, cAICommPromptToAllyHeReachesAge2First);
      }
      if (kbIsPlayerEnemy(playerID) == true)
      {
         sendStatement(playerID, cAICommPromptToEnemyHeReachesAge2First);
      }
      return;
   }
   if ((lastToAge == true) && (age == cAge2))
   {
      if ((kbIsPlayerAlly(playerID) == true) && (playerID != cMyID))
      {
         sendStatement(playerID, cAICommPromptToAllyHeReachesAge2Last);
      }
      if (kbIsPlayerEnemy(playerID) == true)
      {
         sendStatement(playerID, cAICommPromptToEnemyHeReachesAge2Last);
      }
      return;
   }
   
   // Check to see if there is a lone player that is behind everyone else
   if ((lowestCount == 1) && (slowestPlayer != cMyID))
   {
      // This player is slowest, nobody else is still in that age, and it's not me,
      // so set the globals and activate the rule...unless it's already active.
      // This will cause a chat to fire later (currently 120 sec mininterval) if
      // this player is still lagging behind.
      if (gLateInAgePlayerID < 0)
      {
         if (xsIsRuleEnabled("lateInAge") == false)
         {
            gLateInAgePlayerID = slowestPlayer;
            gLateInAgeAge = lowestAge;
            xsEnableRule("lateInAge");
            return;
         }
      }
   }
   
   // Check to see if either an ally or an enemy advanced before me.
   if (age > kbGetAgeForPlayer(cMyID))
   {
      if (kbIsPlayerAlly(playerID) == true)
      {
         sendStatement(playerID, cAICommPromptToAllyHeAdvancesAhead);
      }
      else if (kbIsPlayerEnemy(playerID) == true)
      {
         sendStatement(playerID, cAICommPromptToEnemyHeAdvancesAhead);
      }
   }
}

//==============================================================================
// updateChosenAfricanAlliances
//==============================================================================
void updateChosenAfricanAlliances()
{
   switch (kbGetAge())
   {
      case cAge2:
      {
         if (cMyCiv == cCivDEHausa)
         {
            if (kbTechGetStatus(cTechDEAllegianceBerber2) == cTechStatusActive)
            {
               xsEnableRule("maintainBerberNomads");
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceBerbersIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex, false);

            }
            else if (kbTechGetStatus(cTechDEAllegianceHausa2) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceHausaIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceSonghai2) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSonghaiIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSonghaiIndex, false);
            }
            break;
         }
         else
         {
            if (kbTechGetStatus(cTechDEAllegianceSomali2) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSomalisIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegiancePortuguese2) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAlliancePortugueseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex, false);
               xsEnableRule("arsenalUpgradeMonitor");
               xsEnableRule("arsenalConstructionMonitor");
            }
            else if (kbTechGetStatus(cTechDEAllegianceSudanese2) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSudaneseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex, false);
            }
            break;
         }
      }
      case cAge3:
      {
         if (cMyCiv == cCivDEHausa)
         {
            if (kbTechGetStatus(cTechDEAllegianceBerber3) == cTechStatusActive)
            {
               xsEnableRule("maintainBerberNomads");
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceBerbersIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceHausa3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceHausaIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceSonghai3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSonghaiIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSonghaiIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceAkan3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceAkanIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceAkanIndex, false);
            }
            break;
         }
         else
         {
            if (kbTechGetStatus(cTechDEAllegianceSomali3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSomalisIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegiancePortuguese3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAlliancePortugueseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex, false);
               xsEnableRule("arsenalUpgradeMonitor");
               xsEnableRule("arsenalConstructionMonitor");
            }
            else if (kbTechGetStatus(cTechDEAllegianceSudanese3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSudaneseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceJesuit3) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceJesuitIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceJesuitIndex, false);
            }
            break;
         }
      }
      case cAge4:
      {
         if (cMyCiv == cCivDEHausa)
         {
            if (kbTechGetStatus(cTechDEAllegianceBerber4) == cTechStatusActive)
            {
               xsEnableRule("maintainBerberNomads");
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceBerbersIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceHausa4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceHausaIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceSonghai4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSonghaiIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSonghaiIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceAkan4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceAkanIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceAkanIndex, false);
            }
            break;
         }
         else
         {
            if (kbTechGetStatus(cTechDEAllegianceSomali4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSomalisIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegiancePortuguese4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAlliancePortugueseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex, false);
               xsEnableRule("arsenalUpgradeMonitor");
               xsEnableRule("arsenalConstructionMonitor");
            }
            else if (kbTechGetStatus(cTechDEAllegianceSudanese4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSudaneseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceJesuit4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceJesuitIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceJesuitIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceOromo4) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceOromoIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceOromoIndex, false);
            }
            break;
         }
      }
      case cAge5:
      {
         if (cMyCiv == cCivDEHausa)
         {
            if (kbTechGetStatus(cTechDEAllegianceBerber5) == cTechStatusActive)
            {
               xsEnableRule("maintainBerberNomads");
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceBerbersIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceHausa5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceHausaIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceSonghai5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSonghaiIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSonghaiIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceAkan5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceAkanIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceAkanIndex, false);
            }
            // We don't get any upgrades from the British so don't set the bool to false.
            else if (kbTechGetStatus(cTechDEAllegianceBritish5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceBritishIndex, true);
               xsEnableRule("arsenalUpgradeMonitor");
               xsEnableRule("arsenalConstructionMonitor");
            }
            break;
         }
         else if (cMyCiv == cCivDEEthiopians)
         {
            if (kbTechGetStatus(cTechDEAllegianceSomali5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSomalisIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegiancePortuguese5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAlliancePortugueseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex, false);
               xsEnableRule("arsenalUpgradeMonitor");
               xsEnableRule("arsenalConstructionMonitor");
            }
            else if (kbTechGetStatus(cTechDEAllegianceSudanese5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceSudaneseIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceJesuit5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceJesuitIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceJesuitIndex, false);
            }
            else if (kbTechGetStatus(cTechDEAllegianceOromo5) == cTechStatusActive)
            {
               xsArraySetBool(gAfricanAlliancesAgedUpWith, cAllianceOromoIndex, true);
               xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceOromoIndex, false);
            }
            break;
         }
      }
   }
}

//==============================================================================
// settlerUpgradeMonitor
//==============================================================================
rule settlerUpgradeMonitor
inactive
minInterval 180 // Research to be started 3 minutes into the Commerce Age.
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }

   debugTechs("--- Running rule settlerUpgradeMonitor ---");
   // Quit if there is no Market.
   if (kbUnitCount(cMyID, gMarketUnit, cUnitStateAlive) < 1)
   {
      debugTechs("We have no " + kbGetProtoUnitName(gMarketUnit) + " alive, quiting.");
      return;
   }
   
   int villagerHPTechID = -1;
   
   if (civIsNative() == true)
   {
      villagerHPTechID = cTechSpiritMedicine;
   }
   else if (civIsAsian() == true)
   {
      villagerHPTechID = cTechypMarketSpiritMedicine;
   }
   else if ((cMyCiv == cCivDEAmericans) || (cMyCiv == cCivDEMexicans))
   {
      villagerHPTechID = cTechDEFrontiersmen;
   }
   else if (civIsAfrican() == true)
   {
      villagerHPTechID = cTechDEAfricanVillagerHitpoints;
   }
   else if (cMyCiv == cCivRapaNuy)
   {
      villagerHPTechID = cTechPolynesianHerbology;
   }
   else if (cMyCiv == cCivDEMexicans)
   {
      villagerHPTechID = cTechVillagePatrols;
   }
   else if (civIsEuropean() == true)
   {
      villagerHPTechID = cTechGreatCoat;
   }
   else
   {
      aiEchoWarning("Unhandled civ.");
      return;
   }
   
   if (researchSimpleTech(villagerHPTechID, gMarketUnit) == true)
   {
      xsDisableRule("settlerUpgradeMonitor");
   }
}

//==============================================================================
// militaryLineUpgradeManager
// Oh lovely randInt.
//==============================================================================
rule militaryLineUpgradeManager
inactive
priority 49 // Force militaryMaintainMonitor to go first.
minInterval 30
{
   if (cvOkToResearchMilitaryUpgrades == false || cvOkToTrainArmy == false || gLandUnitPicker == -1)
   {
      return;
   }
   debugTechs("--- Running rule militaryLineUpgradeManager ---");

   if (gDefensivelyOverrun == true)
   {
      aiPlanDestroy(gMilitaryResearchPlanID);
      aiPlanDestroy(gMilitaryResearchPlanNotMaintainedID);
      debugTechs("We're defensively overrun, don't start any new military tech plans.");
      return;
   }

   bool haveAnyValidUnitUpgrades = true;
   static int validUpgrades = -1;
   int numValidTechs = 0;
   if (validUpgrades == -1)
   {
      validUpgrades = xsArrayCreateInt(0, -1, "Valid military upgrades");
   }

   int militaryPopLimit = aiGetMilitaryPop();
   if (militaryPopLimit <= 0)
   {
      debugTechs("We have no available military population, don't research anything.");
      return;
   }
   int currentMilitaryPop = militaryPopLimit - aiGetAvailableMilitaryPop();
   float aliveArmyPercentage = xsIntToFloat(currentMilitaryPop) / xsIntToFloat(militaryPopLimit);
   int prio = 50;
   if (aliveArmyPercentage < 0.2)
   {
      prio = 49;
   }
   else if (aliveArmyPercentage > 0.6)
   {
      prio = 51;
   }
   debugTechs("We have " + aliveArmyPercentage + " of our wanted army alive, this gives our research plans a prio of: " + prio + ".");

   // Decide if we go for regular soldiers or artillery upgrades this run.
   int maintainPlanArray = gArmyUnitMaintainPlans;
   int buildingArray = gArmyUnitBuildings;
   int unitsNotMaintainedArray = gArmyUnitsNotMaintained;
   // There are some conditions that prevent us from researching artillery upgrades, like Africans not having any.
   if (civIsAfrican() == false && cMyCiv != cCivXPAztec && cMyCiv != cCivDEInca && cMyCiv != cCivXPSioux && aiRandInt(5) <= 1)
   {
      buildingArray = gArtilleryBuildings;
      maintainPlanArray = gArtilleryMaintainPlans;
      unitsNotMaintainedArray = gArtilleryNotMaintained;
      debugTechs("Decided we will look for artillery upgrades.");
   }
   else
   {
      debugTechs("Decided we will look for regular soldier upgrades.");
   }

   debugTechs("*** Part 1: Looking at units we're actively maintaining.");
   if (aiPlanGetIsIDValid(gMilitaryResearchPlanID) == true)
   {
      // Only update the priority.
      debugTechs("We already have a research plan we're just going to update priority on: " +
         aiPlanGetName(gMilitaryResearchPlanID) + ".");
      aiPlanSetDesiredResourcePriority(gMilitaryResearchPlanID, prio);
   }
   else
   {
      int numMaintainPlans = xsArrayGetSize(maintainPlanArray);
      for (int i = 0; i < numMaintainPlans; i++)
      {
         int maintainPlanID = xsArrayGetInt(maintainPlanArray, i);
         if (aiPlanGetIsIDValid(maintainPlanID) == false)
         {
            continue;
         }
         int trainFromPUID = xsArrayGetInt(buildingArray, i);
         if (trainFromPUID == -1)
         {
            continue;
         }
         int maintainPUID = aiPlanGetVariableInt(maintainPlanID, cTrainPlanUnitType, 0);
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            maintainPUID = getPUIDFromBannerArmy(maintainPUID);
         }
         int cheapestTechID = kbTechTreeGetCheapestUnitUpgrade(maintainPUID, trainFromPUID);
         if (cheapestTechID == -1)
         {
            debugTechs("Found no valid cheapest upgrade for " + kbGetProtoUnitName(maintainPUID) + ".");
            continue;
         }
         debugTechs("Valid cheapest upgrade for " + kbGetProtoUnitName(maintainPUID) + " is: " + kbGetTechName(cheapestTechID) + ".");
         numValidTechs++;
         xsArrayResizeInt(validUpgrades, numValidTechs);
         xsArraySetInt(validUpgrades, numValidTechs - 1, cheapestTechID);
      }

      if (numValidTechs > 0)
      {
         gMilitaryResearchPlanID = createSimpleResearchPlan(xsArrayGetInt(validUpgrades, aiRandInt(numValidTechs)), -1, -1, prio, prio);
      }
      else
      {
         haveAnyValidUnitUpgrades = false;
         debugTechs("Found no valid cheapest unit upgrades.");
      }
   }

   debugTechs("*** Part 2: Looking at units we're not maintaining.");
   // And now for the units we're not maintaining!
   int numMilitaryBuildings = xsArrayGetSize(gMilitaryBuildings);

   if (aiPlanGetIsIDValid(gMilitaryResearchPlanNotMaintainedID) == true)
   {
      // Only update the priority.
      debugTechs("We already have a research plan we're just going to update priority on: " +
         aiPlanGetName(gMilitaryResearchPlanNotMaintainedID) + ".");
      aiPlanSetDesiredResourcePriority(gMilitaryResearchPlanNotMaintainedID, prio);
   }
   else
   {
      // Don't always make a research plan for units we're not actively maintaining, this is more sporadic.
      // Well if we couldn't find an upgrade for maintained units we can just go :D
      // And if we have excess we can make another plan :)
      if (haveAnyValidUnitUpgrades == true && gExcessResources == false)
      {
         if (aliveArmyPercentage < 0.4)
         {
            debugTechs("We have too few alive army percentage " + aliveArmyPercentage +
               "/0.4 not to make a research plan for a unit we're not maintaining.");
            return;
         }
         if (aiRandInt(2) == 1)
         {
            debugTechs("Randomly decided not to make a research plan for a unit we're not maintaining.");
            return;
         }
      }

      if (buildingArray == gArmyUnitBuildings && 
          ((cvNumArmyUnitTypes == 1 && cvPrimaryArmyUnit != -1) ||
          (cvNumArmyUnitTypes == 2 && cvPrimaryArmyUnit != -1 && cvSecondaryArmyUnit != -1) ||
          (cvNumArmyUnitTypes == 3 && cvPrimaryArmyUnit != -1 && cvSecondaryArmyUnit != -1 && cvTertiaryArmyUnit != -1)))
      {
         debugTechs("No point in researching upgrades for units not maintained because our cv locks us to specific units anyway.");
         return;
      }
      if (buildingArray == gArtilleryBuildings && cvPrimaryArtyUnit != -1)
      {
         debugTechs("No point in researching upgrades for arty not maintained because our cv locks us to specific arty anyway.");
         return;
      }

      numValidTechs = 0;
      xsArrayResizeInt(validUpgrades, 0);
      int numNotMaintainedUnits = xsArrayGetSize(unitsNotMaintainedArray);
      for (i = 0; i < numNotMaintainedUnits; i++)
      {
         int notMaintainedPUID = xsArrayGetInt(unitsNotMaintainedArray, i);
         if (cMyCiv == cCivChinese || cMyCiv == cCivSPCChinese)
         {
            notMaintainedPUID = getPUIDFromBannerArmy(notMaintainedPUID);
         }
         if (notMaintainedPUID == -1)
         {
            aiEchoWarning("unitsNotMaintainedArray array corruption.");
            continue;
         }
         int trainerPUID = -1;
         for (j = 0; < numMilitaryBuildings)
         {
            int buildingPUID = xsArrayGetInt(gMilitaryBuildings, j);
            if (kbProtoUnitCanTrain(buildingPUID, notMaintainedPUID) == true)
            {
               trainerPUID = buildingPUID;
               break;
            }
         }
         if (trainerPUID == -1)
         {
            continue;
         }
         cheapestTechID = kbTechTreeGetCheapestUnitUpgrade(notMaintainedPUID, trainerPUID);
         if (cheapestTechID == -1)
         {
            debugTechs("Found no valid cheapest upgrade for " + kbGetProtoUnitName(notMaintainedPUID) + ".");
            continue;
         }
         debugTechs("Valid cheapest upgrade for " + kbGetProtoUnitName(notMaintainedPUID) + " is: " + kbGetTechName(cheapestTechID) + ".");
         numValidTechs++;
         xsArrayResizeInt(validUpgrades, numValidTechs);
         xsArraySetInt(validUpgrades, numValidTechs - 1, cheapestTechID);
      }

      if (numValidTechs > 0)
      {
         gMilitaryResearchPlanNotMaintainedID = createSimpleResearchPlan(xsArrayGetInt(validUpgrades, aiRandInt(numValidTechs)), -1, -1, prio, prio);
      }
      else
      {
         debugTechs("Found no valid cheapest unit upgrades.");
      }
   }
}

//=============================================================================
// nativeLineUpgradeManager
// Oh lovely randInt.
//==============================================================================
rule nativeLineUpgradeManager
inactive
priority 49 // Force nativeMaintainMonitor to go first.
minInterval 30
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule nativeLineUpgradeManager ---");

   if (aiPlanGetIsIDValid(gNativeMaintainPlanID) == false)
   {
      debugTechs("We are not actively maintaining any native units, quiting.");
      if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
      {
         aiPlanDestroy(gNativeMilitaryResearchPlanID);
      }
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
      {
         aiPlanDestroy(gNativeMilitaryResearchPlanID);
      }
      debugTechs("We're defensively overrun, don't start any new military tech plans.");
      return;
   }
   if (btBiasNative < 0.5 && gExcessResources == false)
   {
      if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
      {
         aiPlanDestroy(gNativeMilitaryResearchPlanID);
      }
      debugTechs("We don't have a 0.5 native bias or more and don't have excess resources, we don't upgrade them.");
      return;
   }

   int militaryPopLimit = aiGetMilitaryPop();
   if (militaryPopLimit <= 0)
   {
      debugTechs("We have no available military population, don't research anything.");
      return;
   }
   int currentMilitaryPop = militaryPopLimit - aiGetAvailableMilitaryPop();
   float aliveArmyPercentage = xsIntToFloat(currentMilitaryPop) / xsIntToFloat(militaryPopLimit);
   int prio = 50;
   if (aliveArmyPercentage < 0.2)
   {
      prio = 49;
   }
   else if (aliveArmyPercentage > 0.6)
   {
      prio = 51;
   }
   debugTechs("We have " + aliveArmyPercentage + " of our wanted army alive, this gives our research plans a prio of: " + prio + ".");

   int maintainPUID = aiPlanGetVariableInt(gNativeMaintainPlanID, cTrainPlanUnitType, 0);
   int cheapestTechID = kbTechTreeGetCheapestUnitUpgrade(maintainPUID, cUnitTypeTradingPost);
   if (cheapestTechID == -1)
   {
      if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
      {
         aiPlanDestroy(gNativeMilitaryResearchPlanID);
      }
      debugTechs("Found no valid cheapest upgrade for " + kbGetProtoUnitName(maintainPUID) + ".");
      return;
   }

   if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
   {
      if (aiPlanGetVariableInt(gNativeMilitaryResearchPlanID, cResearchPlanTechID, 0) != cheapestTechID)
      {
         if (aiPlanGetIsIDValid(gNativeMilitaryResearchPlanID) == true)
         {
            aiPlanDestroy(gNativeMilitaryResearchPlanID);
         }
         gNativeMilitaryResearchPlanID = -1;
      }
   }

   if (gNativeMilitaryResearchPlanID == -1)
   {
      gNativeMilitaryResearchPlanID = createSimpleResearchPlan(cheapestTechID, cUnitTypeTradingPost, -1, prio, prio);
   }
   else
   {
      // Only update the priority.
      debugTechs("We already have a research plan we're just going to update priority on: " +
            aiPlanGetName(gNativeMilitaryResearchPlanID) + ".");
      aiPlanSetDesiredResourcePriority(gNativeMilitaryResearchPlanID, prio);
   }
}

//==============================================================================
// bigNativeUpgradeMonitor
//==============================================================================
rule bigNativeUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false || cvOkToTrainArmy == false)
   {
      return;
   }
   // Don't upgrade natives if we have no bias for it, but if we have infinite resources leggo!
   if (btBiasNative < 0.0 && aiGetGameStartingResources() != cGameStartingResourcesInfinite)
   {
      return;
   }

   debugTechs("--- Running rule bigNativeUpgradeMonitor ---");

   int techID = -1;
   if (civIsAsian() == true)
   {
      techID = cTechypImpLegendaryNatives2;
   }
   else if (civIsNative() == true)
   {
      techID = cTechImpLegendaryNativesNatives;
   }
   else if (civIsEuropean() == true)
   {
      techID = cTechImpLegendaryNatives;
   }
   else
   {
      aiEchoWarning("Unrecognized civ.");
      xsDisableRule("bigNativeUpgradeMonitor");
      return;
   }

   if (kbTechGetStatus(techID) == cTechStatusObtainable)
   {
      researchSimpleTechByCondition(techID,
         []() -> bool { return (gDefensivelyOverrun == false &&
            xsArrayGetFloat(gResourceNeeds, cResourceFood) < -3000 && xsArrayGetFloat(gResourceNeeds, cResourceWood) < -3000); });
      return;
   }

   debugTechs("We've gotten the big native upgrade, disabling rule.");
   xsDisableRule("bigNativeUpgradeMonitor");
}

//==============================================================================
// econUpgradeMonitor
// Make sure we always have an econ upgrade plan running. Go cheapest first.
//==============================================================================
rule econUpgradeMonitor
inactive
group tcComplete
minInterval 30 // This interval is referenced in African only logic.
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule econUpgradeMonitor ---");

   if (aiPlanGetIsIDValid(gEconUpgradePlan) == true && aiPlanGetState(gEconUpgradePlan) == cPlanStateResearch)
   {
      debugTechs("Our existing econ upgrade plan is already researching, leave that be.");
      return;
   }
   if (gDefensivelyOverrun == true)
   {
      aiPlanDestroy(gEconUpgradePlan);
      debugTechs("We're defensively overrun, don't start any new econ tech plans.");
      return;
   }

   int age = kbGetAge();
   int techToGet = -1;
   float lowestCost = 1000000.0;
   static int gatherTargets = -1;     // Array to hold the list of things we gather from, i.e. mill, tree, etc.
   static int gatherTargetTypes = -1; // Array.  If gatherTargets(x) == mill, then gatherTargetTypes(x) = cResourceFood.
   static int gatherTargetNames = -1;
   int target = -1;                   // Index used to step through arrays.

   if (gatherTargets < 0) // First run.
   {                      // Set up our list of target units (what we gather from) and their resource categories.
      gatherTargets = xsArrayCreateInt(8, -1, "Gather Targets");
      gatherTargetTypes = xsArrayCreateInt(8, -1, "Gather Target Types");
      gatherTargetNames = xsArrayCreateString(8, "INVALID", "Gather Target Names");
      
      xsArraySetInt(gatherTargets, 0, gFarmUnit); // Mills generate food.
      if (cMyCiv == cCivDEPolish)
      {
         xsArraySetInt(gatherTargets, 0, cUnitTypeAbstractFolwark); // The farming upgrades target this, and not our gFarmUnit.
      }
      xsArraySetInt(gatherTargetTypes, 0, cResourceFood);
      xsArraySetString(gatherTargetNames, 0, "Mills");

      xsArraySetInt(gatherTargets, 1, cUnitTypeTree); // Trees generate wood.
      xsArraySetInt(gatherTargetTypes, 1, cResourceWood);
      xsArraySetString(gatherTargetNames, 1, "Trees");

      xsArraySetInt(gatherTargets, 2, cUnitTypeAbstractMine); // Mines generate gold.
      xsArraySetInt(gatherTargetTypes, 2, cResourceGold);
      xsArraySetString(gatherTargetNames, 2, "Mines");

      if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
      {
         xsArraySetInt(gatherTargets, 3, cUnitTypeHuntable); // Huntables generate food, not for the Japanese!
         xsArraySetString(gatherTargetNames, 3, "Huntables");
      }
      else
      {
         xsArraySetInt(gatherTargets, 3, cUnitTypeypBerryBuilding); // Cherry orchards.
         xsArraySetString(gatherTargetNames, 3, "Cherry Orchard");
      }
      xsArraySetInt(gatherTargetTypes, 3, cResourceFood);
      
      xsArraySetInt(gatherTargets, 4, cUnitTypeBerryBush);
      xsArraySetInt(gatherTargetTypes, 4, cResourceFood);
      xsArraySetString(gatherTargetNames, 4, "Berries");
      
      xsArraySetInt(gatherTargets, 5, gPlantationUnit); // Plantations generate gold.
      xsArraySetInt(gatherTargetTypes, 5, cResourceGold);
      xsArraySetString(gatherTargetNames, 5, "Estates");

      xsArraySetInt(gatherTargets, 6, cUnitTypeAbstractFish); // Fish generate food.
      xsArraySetInt(gatherTargetTypes, 6, cResourceFood);
      xsArraySetString(gatherTargetNames, 6, "Fish");

      xsArraySetInt(gatherTargets, 7, cUnitTypeAbstractWhale); // Whale generates gold.
      xsArraySetInt(gatherTargetTypes, 7, cResourceGold);
      xsArraySetString(gatherTargetNames, 7, "Whales");
   }

   int techID = -1;           // The cheapest tech for the current target unit type.
   float rawCost = -1.0;      // The cost of the upgrade.
   float relCost = -1.0;      // The cost, relative to some estimate of the number of gatherers.
   float numGatherers = -1.0; // Number of gatherers assigned to the resource type (i.e food).
   /*
      Step through the array of gather targets.  For each, calculate the cost of the upgrade
      relative to the number of gatherers that would benefit. Choose the one with the best payoff.
   */
   for (target = 0; < 8)
   {
      debugTechs("Checking cheapest upgrade for " + xsArrayGetString(gatherTargetNames, target) + ":");
      techID = kbTechTreeGetCheapestEconUpgrade(xsArrayGetInt(gatherTargets, target),
         xsArrayGetInt(gatherTargetTypes, target));
      if (techID < 0) // No tech available for this target type.
      {
         debugTechs("   Found no available upgrade.");
         continue;
      }
      rawCost = kbGetTechAICost(techID);
      
      if (target < 6)
      {
         numGatherers = aiGetNumberGatherers(cUnitTypeAbstractVillager,
            xsArrayGetInt(gatherTargetTypes, target), -1, xsArrayGetInt(gatherTargets, target));
      }
      else
      {
         numGatherers = aiGetNumberGatherers(cUnitTypeAbstractFishingBoat,
            xsArrayGetInt(gatherTargetTypes, target), -1, xsArrayGetInt(gatherTargets, target));
      }
      
      // Calculate the relative cost.
      switch (xsArrayGetInt(gatherTargets, target))
      {
         case cUnitTypeHuntable:
         {
            // Assume all food gatherers are hunting unless we have a mill.
            if (numGatherers > 0 && gTimeToFarm == false)
            {
               relCost = rawCost / numGatherers;
            }
            else
            {
               relCost = -1.0;
            }
            break;
         }
         default: // All other resources.
         {
            if (numGatherers > 0.0)
            {
               relCost = rawCost / numGatherers;
            }
            else
            {
               relCost = -1.0;
            }
            break;
         }
      }
      
      if (relCost == -1.0)
      {
         debugTechs("   Tech " + kbGetTechName(techID) + " is currently completely not worth it (because we have 0 gatherers for it).");
      }
      else
      {
         debugTechs("   Tech " + kbGetTechName(techID) + " has a cost of: " + relCost + ".");
      }
      // We now have the relative cost for the cheapest tech that gathers from this target type.
      // See if it's > 0, and the cheapest so far. If so, save the stats.
      if ((techID >= 0) && (relCost < lowestCost) && (relCost >= 0.0))
      {
         lowestCost = relCost;
         techToGet = techID;
      }
   }

   int prio = 50;
   if (btRushBoom < 0.0)
   {
      prio = 51;
   }

   // If we have an existing plan that is set to the wrong upgrade, and isn't currently already researching, cancel it.
   // If we have a valid existing plan, only adjust prio potentially.
   if (aiPlanGetIsIDValid(gEconUpgradePlan) == true)
   {
      if (aiPlanGetVariableInt(gEconUpgradePlan, cResearchPlanTechID, 0) != techToGet)
      {
         debugTechs("Destroying econ upgrade plan ID: " + gEconUpgradePlan + " because it's for the wrong upgrade now.");
         aiPlanDestroy(gEconUpgradePlan);
      }
      else
      {
         aiPlanSetDesiredResourcePriority(gEconUpgradePlan, prio);
         debugTechs("Our existing econ upgrade plan is already for the correct tech, do nothing.");
         return;
      }
   }
      
   // Adjust the relCost based on whether we're in a higher age so we still get stuff like imp techs, otherwise too expensive.
   if (techToGet >= 0 && age >= cAge3)
   {
      lowestCost = lowestCost / (0.5 * age + 1.0);
   }
   
   if ((techToGet >= 0) &&
      ((lowestCost < 40.0) || // We have a tech, and it doesn't cost more than 40 per gatherer.
      (aiTreatyGetEnd() > xsGetTime() + 10 * 60 * 1000))) // Keep researching economy upgrades during treaty.
   {
      // Research Market upgrades in age1 immediately if we can afford without tasking Villagers.
      if ((age == cAge1) && (kbUnitCount(cMyID, gMarketUnit, cUnitStateAlive) > 0) &&
          (kbCanAffordTech(techToGet, cEconomyEscrowID) == true))
      {
         aiTaskUnitResearch(getUnit(gMarketUnit), techToGet);
         return;
      }
      int existingPlanID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, techToGet);
      if (existingPlanID != -1)
      {
         debugTechs("We already have a research plan for this tech somehow.");
      }
      else
      {
         gEconUpgradePlan = createSimpleResearchPlan(techToGet, -1, -1, prio, prio);
      }
   }
   else
   {
      debugTechs("Found no valid technology to research.");
   }
}

//==============================================================================
/* towerUpgradeMonitor
   Research the two upgrades for our Towers.
   The Aztecs have 2 types of Tower buildings and we can only research upgrades for one of them here.
   This forces us to have a separate rule for the War Hut upgrades that the Lakota also use instead of this one.
*/
//==============================================================================
rule towerUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchTowerUpgrades == false)
   {
      return;
   }

   debugTechs("--- Running rule towerUpgradeMonitor ---");
   // We only start upgrading Towers when we're 5 minutes away from Treaty ending.
   if (aiTreatyGetEnd() > xsGetTime() + 5 * 60 * 1000)
   {
      debugTechs("It's still too early in treaty, quiting.");
      return;
   }
   
   // Defaults are the nonspecial European upgrades.
   int towerUpgrade1 = -1;
   int towerUpgrade2 = -1;
   if (cMyCiv == cCivRussians)
   {
      towerUpgrade1 = cTechFrontierBlockhouse;
      towerUpgrade2 = cTechFortifiedBlockhouse;
   }
   else if ((cMyCiv == cCivXPIroquois) || (cMyCiv == cCivXPSioux) || (cMyCiv == cCivXPAztec) || (cMyCiv == cCivDEInca) || (cMyCiv == cCivCaribsMain) || (cMyCiv == cCivCherokeeMain) || (cMyCiv == cCivMayans) || (cMyCiv == cCivCharrua) || (cMyCiv == cCivCalusa) || (cMyCiv == cCivInuitsMain) || (cMyCiv == cCivMuisca))
   {
	  towerUpgrade1 = cTechStrongSentryPost;
      towerUpgrade2 = cTechMightySentryPost;
   }
   else if (cMyCiv == cCivPirates)
   {
      towerUpgrade1 = cTechNewFrontierOutpost;
      towerUpgrade2 = cTechNewFortifiedOutpost;
   }
   else if (cMyCiv == cCivTupiMain)
   {
      towerUpgrade1 = cTechTupiStrongSentryPost;
      towerUpgrade2 = cTechTupiMightySentryPost;
   }
   else if (cMyCiv == cCivRapaNuy)
   {
      towerUpgrade1 = cTechStrongSentryTower;
      towerUpgrade2 = cTechMightySentryTower;
   }
   else if (civIsAsian() == true)
   {
      towerUpgrade1 = cTechypFrontierCastle;
      towerUpgrade2 = cTechypFortifiedCastle;
   }
   else if (civIsAfrican() == true)
   {
      towerUpgrade1 = cTechDESentryTower;
      towerUpgrade2 = cTechDEGuardTower;
   }
   else if (cMyCiv == cCivZulu)
   {
      towerUpgrade1 = cTechSentryTower;
      towerUpgrade2 = cTechGuardTower;
   }
   else if (civIsEuropean() == true)
   {
      towerUpgrade1 = cTechFrontierOutpost;
      towerUpgrade2 = cTechFortifiedOutpost;
   }
   else
   {
      aiEchoWarning("Unhandled civ.");
      return;
   }
   
   bool canDisableSelf = researchSimpleTechByCondition(
      towerUpgrade1, []() -> bool { return (kbUnitCount(cMyID, gTowerUnit, cUnitStateABQ) >= 3); }, gTowerUnit);
   
   canDisableSelf &= ((researchSimpleTechByCondition(towerUpgrade2,
      []() -> bool { return (kbUnitCount(cMyID, gTowerUnit, cUnitStateABQ) >= 4); },
      gTowerUnit)) ||
      cvMaxAge < cAge4);
   
   if (canDisableSelf == true)
   {
      xsDisableRule("towerUpgradeMonitor");
   }
}

//==============================================================================
// SufiShariaEventHandler
//==============================================================================
void SufiShariaEventHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      if (kbTechGetStatus(cTechYPNatSufiSharia) == cTechStatusActive)
      {
         int settlerIncrease = gEconUnit == cUnitTypeCoureur ? 8 : 10;
         for (i = cAge1; <= cAge5)
         {
            xsArraySetInt(gTargetSettlerCounts, i, xsArrayGetInt(gTargetSettlerCounts, i) + settlerIncrease);
         }
         updateSettlersAndPopManager();
      }
   }
}

//==============================================================================
// nativeTribeUpgradeMonitor1
// We have enough monitors to handle 3 different native tribes on a map.
// These rules repeatedly call the lambda to research the associated upgrades.
//==============================================================================
rule nativeTribeUpgradeMonitor1
inactive
minInterval 60
{
   // I didn't implement tracking for economic/military on a per tech basis for all these natives.
   // If we're not allowed to get one of them we just do nothing.
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule nativeTribeUpgradeMonitor1 ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   int tradingPostID = checkAliveSuitableTradingPost(gNativeTribeCiv1);
   if (tradingPostID == -1)
   {
      debugTechs("We have no Trading Post alive that's linked to " + kbGetCivName(gNativeTribeCiv1) + ".");
      return;
   }
   if (gNativeTribeResearchTechs1(tradingPostID) == true)
   {
      debugTechs("We've researched all upgrades for " + kbGetCivName(gNativeTribeCiv1) + ".");
      xsDisableRule("nativeTribeUpgradeMonitor1");
   }
}

//==============================================================================
// nativeTribeUpgradeMonitor2
//==============================================================================
rule nativeTribeUpgradeMonitor2
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule nativeTribeUpgradeMonitor2 ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   int tradingPostID = checkAliveSuitableTradingPost(gNativeTribeCiv2);
   if (tradingPostID == -1)
   {
      debugTechs("We have no Trading Post alive that's linked to " + kbGetCivName(gNativeTribeCiv2) + ".");
      return;
   }
   if (gNativeTribeResearchTechs2(tradingPostID) == true)
   {
      debugTechs("We've researched all upgrades for " + kbGetCivName(gNativeTribeCiv2) + ".");
      xsDisableRule("nativeTribeUpgradeMonitor2");
   }
}

//==============================================================================
// nativeTribeUpgradeMonitor3
//==============================================================================
rule nativeTribeUpgradeMonitor3
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule nativeTribeUpgradeMonitor3 ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   int tradingPostID = checkAliveSuitableTradingPost(gNativeTribeCiv3);
   if (tradingPostID == -1)
   {
      debugTechs("We have no Trading Post alive that's linked to " + kbGetCivName(gNativeTribeCiv3) + ".");
      return;
   }
   if (gNativeTribeResearchTechs3(tradingPostID) == true)
   {
      debugTechs("We've researched all upgrades for " + kbGetCivName(gNativeTribeCiv3) + ".");
      xsDisableRule("nativeTribeUpgradeMonitor3");
   }
}

//==============================================================================
// setupNativeUpgrades
// Scan the map for minor native sockets and assign/activate the appropriate upgrade lambdas for them.
//==============================================================================
void setupNativeUpgrades()
{
   bool(int) tempLambdaStorage = nativeResearchTechsEmpty; // We need to store the lambda somewhere don't we!
   int nativeSocketType = -1;                              // Here we save the ID of the socket we found in the query.
   int amountOfUniqueNatives = 0; // We use this as a counter to determine what function pointer to assign the lambda to.
   int nativeCivFound = -1; // Every iteration we find a native socket and we assign the civ constant it belongs to to this
                            // variable. If it's not a duplicate we copy this to one of the gNativeTribeCiv variables.
   xsSetContextPlayer(0);
   int queryID = createSimpleGaiaUnitQuery(cUnitTypeNativeSocket);
   int numberResults = kbUnitQueryExecute(queryID);
   xsSetContextPlayer(cMyID);
   debugTechs("We found this many native sockets on the map: " + numberResults + ".");
   xsSetContextPlayer(0);

   for (i = 0; < numberResults)
   {
      nativeSocketType = kbUnitGetProtoUnitID(kbUnitQueryGetResult(queryID, i)); // Get the proto constant of the socket.
      switch (nativeSocketType)
      {
         //////////////////////////////
         // American natives.
         /////////////////////////////
         case cUnitTypeSocketApache:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatXPApacheCactus, -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechNatXPApacheEndurance,
                  []() -> bool { return kbGetAge() >= cAge3; },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivApache;
            break;
         }
         case cUnitTypeSocketCaribs:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatKasiriBeer,
                  []() -> bool {return (kbUnitCount(cMyID, cUnitTypeAbstractArcher, cUnitStateABQ) +
                     kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) >= 12); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechNatGarifunaDrums,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArcher, cUnitStateABQ) >= 12); },
                  -1, tradingPostID);

               canDisableSelf &= researchSimpleTechByCondition(cTechNatBlowgunnerAmbush,
                  []() -> bool { return (kbGetAge() >= cAge4); },
                  -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivCaribs;
            break;
         }
         case cUnitTypeSocketCherokee:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatBasketweaving, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivCherokee;
            break;
         }
         case cUnitTypeSocketCheyenne:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatXPCheyenneHorseTrading,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 5); },
                  -1, tradingPostID);
               
               canDisableSelf &= ((researchSimpleTechByCondition(cTechNatXPCheyenneHuntingGrounds,
                  []() -> bool { return (gTimeToFarm == false); }, -1, tradingPostID)) ||
                  (gTimeToFarm == true)); // Only get this when we're not yet farming.
               
               return canDisableSelf;
            };
            nativeCivFound = cCivCheyenne;
            break;
         }
         case cUnitTypeSocketComanche:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatTradeLanguage, -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechNatHorseBreeding,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 8 ||
                     kbUnitCount(cMyID, cUnitTypeAbstractLightInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               canDisableSelf &= (researchSimpleTechByCondition(cTechNatMustangs,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 8 ||
                     kbUnitCount(cMyID, cUnitTypeAbstractLightInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID));
               
               return canDisableSelf;
            };
            nativeCivFound = cCivComanche;
            break;
         }
         case cUnitTypeSocketCree:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatTanning, -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTech(cTechNatTextileCraftsmanship, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivCree;
            break;
         }
         case cUnitTypeSocketHuron:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               // Get after 30 minutes have passed.
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatXPHuronTradeMonopoly,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 1000); }, -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivHuron;
            break;
         }
         case cUnitTypedeSocketInuit:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechDENatInuitSleds, -1, tradingPostID);

               canDisableSelf &= researchSimpleTechByCondition(cTechDENatInuitQimmiit,
                  []() -> bool { return (kbGetAge() >= cAge4); },
                  -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivInuit;
            break;
         }
         case cUnitTypeSocketKlamath:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               // Get after 30 minutes have passed.
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatXPKlamathHuckleberryFeast,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 100); }, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivKlamath;
            break;
         }
         case cUnitTypedeSocketSPCLenape:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = true; // Get nothing.

               return canDisableSelf;
            };
            nativeCivFound = cCivDESPCLenape;
            break;
         }
         case cUnitTypeSocketMapuche:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatXPMapucheTactics,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) >= 10); },
                  -1, tradingPostID);
               
               // Get after 30 minutes have passed.
               canDisableSelf &= researchSimpleTechByCondition(cTechNatXPMapucheTreatyOfQuillin,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 100); },
                  -1, tradingPostID);
               
               // Only get it relatively late in the game, aka when we have 60% of our maxPop.
               canDisableSelf &= researchSimpleTech(cTechNatXPMapucheAdMapu, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivMapuche;
            break;
         }
         case cUnitTypeSocketMaya:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatCottonArmor,
                  []() -> bool {return (kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivMaya;
            break;
         }
         case cUnitTypeSocketNavajo:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatXPNavajoWeaving, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivNavajo;
            break;
         }
         case cUnitTypeSocketNootka:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatBarkClothing, -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivNootka;
            break;
         }
         case cUnitTypeSocketInca: // Rebranded as Quechuas.
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechNatChasquisMessengers,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID)) ||
                  (cvMaxAge < cAge3);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechNatRoadbuilding,
                  []() -> bool { return kbGetAge() >= cAge3; },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivIncas;
            break;
         }
         case cUnitTypedeSocketSami:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = true; // Get nothing.

               return canDisableSelf;
            };
            nativeCivFound = cCivSami;
            break;
         }
         case cUnitTypeSocketSeminole:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatBowyery,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArcher, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivSeminoles;
            break;
         }
         case cUnitTypeSocketTupi:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTech(cTechNatForestBurning, -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechNatPoisonArrowFrogs,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArcher, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivTupi;
            break;
         }
         case cUnitTypeSocketZapotec:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechNatXPZapotecCultOfTheDead,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               // Get after 30 minutes have passed.
               canDisableSelf &= researchSimpleTechByCondition(cTechNatXPZapotecCloudPeople,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 100); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivZapotec;
            break;
         }

         //////////////////////////////
         // Asian natives.
         /////////////////////////////

         // The Asian Dynasties minor natives.
         case cUnitTypeypSocketBhakti:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechYPNatBhaktiYoga,
                  []() -> bool {return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivBhakti;
            break;
         }
         case cUnitTypeypSocketJesuit:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechYPNatJesuitSmokelessPowder,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechYPNatJesuitFlyingButtress,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTech(cTechYPNatJesuitSchools, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivJesuit;
            break;
         }
         case cUnitTypeypSocketShaolin:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechYPNatShaolinClenchedFist,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractRangedInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivShaolin;
            break;
         }
         case cUnitTypeypSocketSufi:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               // Get after 30 minutes have passed.
               bool canDisableSelf = researchSimpleTechByCondition(cTechYPNatSufiPilgramage,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 100 && gTimeToFarm == false); },
                  -1, tradingPostID) ||
                  gTimeToFarm == true;
               
               int techStatus = kbTechGetStatus(cTechYPNatSufiSharia);
               
               if ((techStatus == cTechStatusActive) || (cDifficultyCurrent < cDifficultyHard))
               {
               }
               else if (techStatus == cTechStatusUnobtainable)
               {
                  canDisableSelf = false;
               }
               else // Obtainable
               {
                  // We only get this upgrade on difficulties where we max out our Villagers.
                  // And don't get it when we have a cvMaxCivPop set since that can mess with what the designer intended.
                  // And don't get it when we're a military revolt, don't disable the rule though we may re-enable Settlers.
                  if (kbGetAge() >= cAge3 && (cvMaxCivPop == -1) &&
                     ((gRevolutionType & cRevolutionMilitary) == 0)) 
                  {
                     int settlerShortfall = getSettlerShortfall();
                     int planID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, cTechYPNatSufiSharia);
                     if (planID < 0)
                     {
                        if (settlerShortfall < 10) // We're approaching our maximum Villagers so we can get this upgrade.
                        {
                           planID = createSimpleResearchPlanSpecificBuilding(cTechYPNatSufiSharia, tradingPostID);
                           aiPlanSetEventHandler(planID, cPlanEventStateChange, "SufiShariaEventHandler");
                        }
                     }
                     else if (settlerShortfall > 10) // We've lost Villagers again, first rebuild them then try this upgrade again.
                     {
                        aiPlanDestroy(planID);
                     }
                  }
                  canDisableSelf = false;
               }
               
               return canDisableSelf;
            };
            nativeCivFound = cCivSufi;
            break;
         }case cUnitTypedeSocketTengri:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatTengriWindHorses,
                  []() -> bool {return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 10 &&
                  kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               // Only get this when we're either farming or on Plantations.
               canDisableSelf &= researchSimpleTech(cTechDENatTengriDrums, -1, tradingPostID);

               canDisableSelf &= researchSimpleTechByCondition(cTechDENatTengriKumis,
                  []() -> bool { return (xsGetTime() >= 30 * 60 * 100 && gTimeToFarm == false); },
                  -1, tradingPostID) ||
                  gTimeToFarm == true;
               
               return canDisableSelf;
            };
            nativeCivFound = cCivTengri;
            break;
         }
         case cUnitTypeypSocketUdasi:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = true; // Get nothing.
               
               return canDisableSelf;
            };
            nativeCivFound = cCivUdasi;
            break;
         }
         case cUnitTypeypSocketZen:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechYPNatZenMasterLessons,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechYPNatZenMeritocracy,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivZen;
            break;
         }

         //////////////////////////////
         // African natives.
         /////////////////////////////

         case cUnitTypedeSocketAkan:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDENatAkanHeroSpawn,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID)) ||
                  (cvMaxAge < cAge3);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatAkanDrums,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               // Still get this upgrade here instead of auto systems, because it gives a mine which is nice.
               canDisableSelf &= ((researchSimpleTechByCondition(cTechDENatAkanGoldEconomy,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID)) ||
                  (gTimeForPlantations == true));
               
               return canDisableSelf;
            };
            nativeCivFound = cCivAkan;
            break;
         }
         case cUnitTypedeSocketBerbers:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDENatBerberDynasties,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID)) ||
                  (cvMaxAge < cAge3);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatBerberDesertKings,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               canDisableSelf &= ((researchSimpleTechByCondition(cTechDENatBerberSaltCaravans,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID)) ||
                  (cvMaxAge < cAge3));
               
               return canDisableSelf;
            };
            nativeCivFound = cCivBerbers;
            break;
         }
         case cUnitTypedeSocketSomali:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDENatSomaliEnableMerc,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID) ||
                  (cvMaxAge < cAge3));
               
               canDisableSelf &= (researchSimpleTechByCondition(cTechDENatSomaliOryxShields,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID));
               
               canDisableSelf &= (researchSimpleTechByCondition(cTechDENatSomaliJileDaggers,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID));
               
               // We as the AI can't really use the information we gain via the Lightouse effect so get it for our human friends.
               if (getHumanAllyCount() >= 1)
               {
                  canDisableSelf &= (researchSimpleTechByCondition(cTechDENatSomaliLighthouses,
                     []() -> bool { return ((kbGetAge() >= cAge4) && (getHumanAllyCount() >= 1)); },
                     -1, tradingPostID));
               }
               
               return canDisableSelf;
            };
            nativeCivFound = cCivSomali;
            break;
         }
         case cUnitTypedeSocketSudanese:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               // Expect we start farming/plantations somewhere in age 3 so get the price reduction then.
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatSudaneseHakura,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatSudaneseQuiltedArmor,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) +
                     kbUnitCount(cMyID, cUnitTypeAbstractLightInfantry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatSudaneseRedSeaTrade,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID);

               canDisableSelf &= researchSimpleTechByCondition(cTechDENatSudaneseEnableMerc,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID) ||
                  (cvMaxAge < cAge3);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivSudanese;
            break;
         }
         case cUnitTypedeSocketYoruba:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = true; // Get nothing.

               return canDisableSelf;
            };
            nativeCivFound = cCivYoruba;
            break;
         }

         //////////////////////////////
         // European natives.
         /////////////////////////////

         case cUnitTypedeSocketBourbon:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatBourbonRoyalTax,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeBuilding, cUnitStateABQ) >= 20); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivHabsburg;
            break;
         }
         case cUnitTypedeSocketHabsburg:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatHabsburgViennaCongress,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivHabsburg;
            break;
         }
         case cUnitTypedeSocketHanover:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatHanoverRoyalScotsGrey,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivHanover;
            break;
         }
         case cUnitTypedeSocketJagiellon:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatJagiellonPancerni,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandCavalry, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatJagiellonSarmatism,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArcher, cUnitStateABQ) +
                     kbUnitCount(cMyID, cUnitTypeShip, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivJagiellon;
            break;
         }
         case cUnitTypedeSocketOldenburg:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatOldenBurgKalthoffRepeaters,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractSkirmisher, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatOldenBurgArmedNeutrality,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivOldenburg;
            break;
         }
         case cUnitTypedeSocketPhanar:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatPhanarByzantineLegacy,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatPhanarArmatoli,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID);

               return canDisableSelf;
            };
            nativeCivFound = cCivPhanar;
            break;
         }
         case cUnitTypedeSocketStuart:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatStuartClaymores,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivStuart;
            break;
         }
         case cUnitTypedeSocketVasa:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDENatVasaGoldenLiberty,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID));
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDENatVasaTarKilns,
                  []() -> bool { return (kbGetAge() >= cAge3); }, -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivVasa;
            break;
         }
         case cUnitTypedeSocketWettin:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDENatWettinMarriagePolitics,
                  []() -> bool { return (kbGetAge() <= cAge4); }, -1, tradingPostID)) ||
                  (kbGetAge() == cAge5);

               return canDisableSelf;
            };
            nativeCivFound = cCivWettin;
            break;
         } 
         case cUnitTypedeSocketWittelsbach:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = researchSimpleTechByCondition(cTechDENatWittelsbachHuntingGear,
                  []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractSkirmisher, cUnitStateABQ) +
                     kbUnitCount(cMyID, cUnitTypedeNatMountainTrooper, cUnitStateABQ) >= 8); },
                  -1, tradingPostID);

               canDisableSelf &= (researchSimpleTechByCondition(cTechDENatWittelsbachDucalLancers,
                  []() -> bool { return (kbGetAge() >= cAge4); }, -1, tradingPostID)); 

               return canDisableSelf;
            };
            nativeCivFound = cCivWittelsbach;
            break;
         }

         //////////////////////////////
         // Historical Maps.
         /////////////////////////////

         case cUnitTypedeSPCSocketCityState:
         {
            tempLambdaStorage = [](int tradingPostID = -1) -> bool {
               bool canDisableSelf = (researchSimpleTechByCondition(cTechDESPCFortifiedCityState,
                  []() -> bool { return (kbGetAge() >= cAge3 && kbUnitCount(cMyID, cUnitTypedeSPCCityTower, cUnitStateAlive) >= 3); }, -1, tradingPostID)) ||
                  (cvMaxAge < cAge3);
               
               canDisableSelf &= researchSimpleTechByCondition(cTechDESPCArtilleryInnovations,
                  []() -> bool { return (kbGetAge() >= cAge3); },
                  -1, tradingPostID);
               
               return canDisableSelf;
            };
            nativeCivFound = cCivSPCCityState;
            break;
         }

         // Oops.
         default:
         {
            aiEchoWarning("Unhandled native site!");
            break;
         }
      }
      
      // We have found a native now let's see if we have already processed the ID before and it's a duplicate or if it's new and
      // assign it to an upgrade rule. There are sockets in the game which we don't handle here so guard for assigining -1.
      if ((amountOfUniqueNatives == 0) && (nativeCivFound != -1))
      {
         xsSetContextPlayer(cMyID);
         gNativeTribeCiv1 = nativeCivFound;
         gNativeTribeResearchTechs1 = tempLambdaStorage;
         amountOfUniqueNatives++;
         debugTechs("gNativeTribeCiv1 is: " + kbGetCivName(gNativeTribeCiv1) + ".");
         xsSetContextPlayer(0);
      }
      else if ((amountOfUniqueNatives == 1) && (gNativeTribeCiv1 != nativeCivFound) && (nativeCivFound != -1))
      {
         xsSetContextPlayer(cMyID);
         gNativeTribeCiv2 = nativeCivFound;
         gNativeTribeResearchTechs2 = tempLambdaStorage;
         amountOfUniqueNatives++;
         debugTechs("gNativeTribeCiv2 is: " + kbGetCivName(gNativeTribeCiv2) + ".");
         xsSetContextPlayer(0);
      }
      else if ((amountOfUniqueNatives == 2) && (gNativeTribeCiv1 != nativeCivFound) &&
         (gNativeTribeCiv2 != nativeCivFound) && (nativeCivFound != -1))
      {
         xsSetContextPlayer(cMyID);
         gNativeTribeCiv3 = nativeCivFound;
         gNativeTribeResearchTechs3 = tempLambdaStorage;
         amountOfUniqueNatives++;
         debugTechs("gNativeTribeCiv3 is: " + kbGetCivName(gNativeTribeCiv3) + ".");
         return; // We have hit the maximum of natives possible that we can handle, we can safely quit now.
      }
   }
   xsSetContextPlayer(cMyID);
}

//==============================================================================
// tradeRouteUpgradeMonitor
//==============================================================================
rule tradeRouteUpgradeMonitor
inactive
minInterval 30
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule tradeRouteUpgradeMonitor ---");

   // Start with updating our bool array by looking at what the first unit on the TR is,
   // if it's the last tier set the bool to true.
   int firstMovingUnit = -1;
   int firstMovingUnitProtoID = -1;
   for (i = 0; < gNumberTradeRoutes)
   {
      firstMovingUnit = kbTradeRouteGetUnit(i, 0);
      firstMovingUnitProtoID = kbUnitGetProtoUnitID(firstMovingUnit);
      if ((firstMovingUnitProtoID == cUnitTypedeTradingFluyt) || (firstMovingUnitProtoID == cUnitTypeTrainEngine) ||
         (firstMovingUnitProtoID == cUnitTypedeCaravanGuide) || (firstMovingUnitProtoID == cUnitTypedeTradingBarge))
      {
         xsArraySetBool(gTradeRouteIndexMaxUpgraded, i, true);
      }
   }
   
   // If all the values in the bool array are set to true it means we can disable this rule since we have all the upgrades
   // across all TRs on the map.
   bool canDisableSelf = true;
   for (i = 0; < gNumberTradeRoutes)
   {
      if (xsArrayGetBool(gTradeRouteIndexMaxUpgraded, i) == false)
      {
         canDisableSelf = false;
      }
   }
   if (canDisableSelf == true)
   {
      debugTechs("All trade routes are at the maximum level, disabling.");
      xsDisableRule("tradeRouteUpgradeMonitor");
      return;
   }
   
   int numberTradingPostsOnRoute = 0;
   int tradingPostID = -1;
   int playerID = -1;
   int ownedTradingPostID = -1;
   int numberAllyTradingPosts = 0;
   int numberEnemyTradingPosts = 0;
   int tradeRoutePrio = 48 + (btBiasTrade * 5.0);
   
   for (routeIndex = 0; < gNumberTradeRoutes)
   {
      debugTechs("Analyzing route: " + routeIndex + ".");
      if (xsArrayGetBool(gTradeRouteIndexMaxUpgraded, routeIndex) == true)
      {
         debugTechs("   This route is already maxed.");
         continue;
      }
      
      numberTradingPostsOnRoute = kbTradeRouteGetNumberTradingPosts(routeIndex);
      ownedTradingPostID = -1;
      numberAllyTradingPosts = 0;
      numberEnemyTradingPosts = 0;
      for (postIndex = 0; < numberTradingPostsOnRoute)
      {
         // This syscall needs no LOS and finds all IDs of (built / foundation) TPs currently on that route,
         // so no empty sockets are found.
         tradingPostID = kbTradeRouteGetTradingPostID(routeIndex, postIndex);
         playerID = kbUnitGetPlayerID(tradingPostID);
         if (playerID == cMyID)
         {
            ownedTradingPostID = tradingPostID;
            numberAllyTradingPosts++;
            continue;
         }
         if (kbIsPlayerAlly(playerID) == true)
         {
            numberAllyTradingPosts++;
            continue;
         }
         if (kbIsPlayerAlly(playerID) == false)
         {
            numberEnemyTradingPosts++;
         }
      }
      debugTechs("   Num claimed TPs on route: " + numberTradingPostsOnRoute + ", num allied: " + numberAllyTradingPosts +
         ", num enemy: " + numberEnemyTradingPosts + ".");
      if (ownedTradingPostID >= 0) // If we actually found a TP on this route that is ours, do the upgrade logic.
      {
         debugTechs("   Name of the first upgrade: " +
            kbGetTechName(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteFirstUpgrade + (routeIndex * 2))) + ".");
         if (kbBuildingTechGetStatus(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteFirstUpgrade + (routeIndex * 2)),
            ownedTradingPostID) == cTechStatusObtainable)
         {
            // We have 1 or more TPs on this route than the enemy, doesn't work for upgrade all special maps.
            if (numberAllyTradingPosts - numberEnemyTradingPosts >= 1)
            {
               researchSimpleTech(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteFirstUpgrade + (routeIndex * 2)),
                  -1, ownedTradingPostID, tradeRoutePrio);
            }
            else
            {
               debugTechs("   My team doesn't own enough TPs on this route to warrant an upgrade.");
            }
            return;
         }
         else
         {
            debugTechs("   First upgrade on this route has already been researched.");
         }

         debugTechs("   Name of the second upgrade: " +
            kbGetTechName(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteSecondUpgrade + (routeIndex * 2))) + ".");
         if ((kbBuildingTechGetStatus(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteSecondUpgrade + (routeIndex * 2)),
            ownedTradingPostID) == cTechStatusObtainable) &&
            (kbGetAge() >= cAge4))
         {
            if (numberAllyTradingPosts - numberEnemyTradingPosts >= 2)
            {
               researchSimpleTech(xsArrayGetInt(gTradeRouteUpgrades, cTradeRouteSecondUpgrade + (routeIndex * 2)),
                  -1, ownedTradingPostID, tradeRoutePrio);
            }
            else
            {
               debugTechs("   My team doesn't own enough TPs on this route to warrant an upgrade.");
            }
            return;
         }
         else
         {
            debugTechs("   Second upgrade on this route has already been researched.");
         }
      }
      else
      {
         debugTechs("   We don't own a TP on this route, can't research an upgrade for it.");
      }
   }
}

//==============================================================================
// navyUpgradeMonitor
//==============================================================================
rule navyUpgradeMonitor
inactive
minInterval 90
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule navyUpgradeMonitor ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   bool canDisableSelf = false;
   if (civIsAfrican() == true)
   {
      canDisableSelf = researchSimpleTechByCondition(cTechDERiverSkirmishes,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3); },
         gDockUnit);

      canDisableSelf &= researchSimpleTechByCondition(cTechDERiverboatHitpoints,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3); },
         gDockUnit);
   }
   else if (civIsNative() == true)
   {
      canDisableSelf = researchSimpleTechByCondition(cTechDEWarCanoeHitpoints,
         []() -> bool { return (kbUnitCount(cMyID, gCaravelUnit, cUnitStateABQ) >= 4); },
         gDockUnit);

      canDisableSelf &= researchSimpleTechByCondition(cTechDEWarCanoeDamage,
         []() -> bool { return (kbUnitCount(cMyID, gCaravelUnit, cUnitStateABQ) >= 4); },
         gDockUnit, -1, 45);

      canDisableSelf &= researchSimpleTechByCondition(cTechDELegendaryWarCanoes,
         []() -> bool { return (kbUnitCount(cMyID, gCaravelUnit, cUnitStateABQ) >= 6); },
         gDockUnit, -1, 45);
   }
   else // Europeans or Asians.
   {
      canDisableSelf = researchSimpleTechByCondition(cTechCarronade,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3); },
         gDockUnit, -1, 45);

      canDisableSelf &= researchSimpleTechByCondition(cTechPercussionLocks,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3); },
         gDockUnit, -1, 45);

      canDisableSelf &= researchSimpleTechByCondition(cTechArmorPlating,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3); },
         gDockUnit);

      // USA/Mexico have ironclads and need a separate tech
      if (cMyCiv == cCivDEAmericans || cMyCiv == cCivDEMexicans)
      {
         canDisableSelf &= researchSimpleTechByCondition(cTechDEShipHowitzersAmerican,
            []() -> bool { return (kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ) >= 1); },
            gDockUnit, -1, 45);

         canDisableSelf &= researchSimpleTechByCondition(cTechDEImperialIronclads,
            []() -> bool { return (
               kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ) >= 1 &&
               kbGetAge() >= cAge5 ); },
            gDockUnit) || cvMaxAge < cAge5;
      }
      else
      {
         canDisableSelf &= researchSimpleTechByCondition(cTechShipHowitzers,
            []() -> bool { return (kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ) >= 1); },
            gDockUnit, -1, 45);
      }

      // Add asian specific ship upgrades
      if (civIsAsian() == true)
      {
         canDisableSelf &= researchSimpleTechByCondition(cTechypImperialMonitors,
            []() -> bool { return (
               kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ) >= 1 &&
               kbGetAge() >= cAge5 ); },
            gDockUnit) || cvMaxAge < cAge5;

         if ((cMyCiv == cCivChinese) || (cMyCiv == cCivSPCChinese))
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechYPExaltedFuchuan,
               []() -> bool { return (kbUnitCount(cMyID, gFrigateUnit, cUnitStateABQ) >= 1); },
               gDockUnit) || cvMaxAge < cAge5;
         }
         else if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechYPExaltedTekkousen,
               []() -> bool { return (kbUnitCount(cMyID, gFrigateUnit, cUnitStateABQ) >= 1); },
               gDockUnit) || cvMaxAge < cAge5;
         }
         else if ((cMyCiv == cCivIndians) || (cMyCiv == cCivSPCIndians))
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechypImperialManOWar,
               []() -> bool { return (kbUnitCount(cMyID, gFrigateUnit, cUnitStateABQ) >= 1); },
               gDockUnit) || cvMaxAge < cAge5;
         }
      }
      else
      {  // man-o-war techs for everyone who is not asian, native, or african
         canDisableSelf &= researchSimpleTechByCondition(cTechImperialMonitors,
            []() -> bool { return (
               kbUnitCount(cMyID, gMonitorUnit, cUnitStateABQ) >= 1 &&
               kbGetAge() >= cAge5 ); },
            gDockUnit) || cvMaxAge < cAge5;

         canDisableSelf &= researchSimpleTechByCondition(cTechImperialManOWar,
            []() -> bool { return (
               kbUnitCount(cMyID, gFrigateUnit, cUnitStateABQ) >= 1 &&
               kbGetAge() >= cAge5 ); },
            gDockUnit) || cvMaxAge < cAge5;
      }
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("navyUpgradeMonitor");
   }
}

//==============================================================================
// arsenalUpgradeMonitor
//==============================================================================
rule arsenalUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule arsenalUpgradeMonitor ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   int researchBuildingPUID = -1;
   
   // New Ways cards.
   if ((cMyCiv == cCivXPIroquois) || (cMyCiv == cCivXPSioux))
   {
      researchBuildingPUID = cMyCiv == cCivXPIroquois ? cUnitTypeLonghouse : cUnitTypeTeepee;
   }
   // Dutch Consulate Arsenal.
   else if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
   {
      researchBuildingPUID = cUnitTypeypArsenalAsian;
      if (kbUnitCount(cMyID, cUnitTypeypArsenalAsian, cUnitStateABQ) == 0 &&
          aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, cTechypConsulateDutchArsenalWagon) == -1 &&
          kbUnitCount(cMyID, cUnitTypeypArsenalWagon, cUnitStateABQ) == 0)
      {
         debugTechs("We've lost our Arsenal, and can't get a new one, disabling.");
         xsDisableRule("arsenalUpgradeMonitor");
         return;
      }
   }
   // This means we're either European or African (Portuguese/British Alliance).
   else if (civIsEuropean() == true || civIsAfrican() == true)
   {
      researchBuildingPUID = cUnitTypeArsenal;
   }
   else
   {
      aiEchoWarning("Unrecognized civ, what Arsenal do we have?");
      xsDisableRule("arsenalUpgradeMonitor");
      return;
   }

   // Shared upgrades.
   bool canDisableSelf = researchSimpleTechByCondition(cTechCavalryCuirass,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHeavyCavalry, cUnitStateABQ) >= 8); },
      researchBuildingPUID);
   
   canDisableSelf &= researchSimpleTechByCondition(cTechInfantryBreastplate,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandInfantry, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypeAbstractFootArcher, cUnitStateABQ) >= 8); },
      researchBuildingPUID);
   
   // The Lakota don't have this upgrade.
   // Only get 'Heated Shot' upgrade on water maps.
   if ((cMyCiv != cCivXPSioux) && (gNavyMap == true))
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechHeatedShot,
         []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeAbstractArtillery, cUnitStateABQ) >= 2) &&
            (getUnitCountByLocation(cUnitTypeAbstractWarShip, cPlayerRelationEnemyNotGaia, cUnitStateAlive) >= 2)); },
         researchBuildingPUID);
   }
   
   // The Haudenosaunee and Lakota don't have these 2 upgrades.
   if ((cMyCiv != cCivXPIroquois) && (cMyCiv != cCivXPSioux))
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechGunnersQuadrant,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArtillery, cUnitStateABQ) >= 3); },
         researchBuildingPUID);
      
      canDisableSelf &= researchSimpleTechByCondition(cTechBayonet,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractMusketeer, cUnitStateABQ) >= 8); },
         researchBuildingPUID);
   }
   
   // The Japanese Arsenal doesn't have these 2 upgrades.
   if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechRifling,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractRifleman, cUnitStateABQ) >= 8); },
         researchBuildingPUID);
      
      canDisableSelf &= researchSimpleTechByCondition(cTechCaracole,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractLightCavalry, cUnitStateABQ) >= 8); },
         researchBuildingPUID);
   }
   
   // Other civs can only get this upgrade in the advanced Arsenal but for simplicity for the Lakota it's checked here just for them.
   if (cMyCiv == cCivXPSioux)
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechPillage,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandCavalry, cUnitStateABQ) >= 8); },
         researchBuildingPUID);
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("arsenalUpgradeMonitor");
   }
}

//==============================================================================
// advancedArsenalUpgradeMonitor
//==============================================================================
rule advancedArsenalUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule advancedArsenalUpgradeMonitor ---");
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   int researchBuildingID = -1;
   
   // We are Japanese and have a Golden Pavilion.
   if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapaneseEnemy))
   {
      researchBuildingID = getUnit(gGoldenPavilionPUID, cMyID, cUnitStateAlive);
      // We've lost our Golden Pavilion, so disable this rule.
      if (researchBuildingID == -1)
      {
         xsDisableRule("advancedArsenalUpgradeMonitor");
         return;
      }
   }
   // We are European and have sent the Advanced Arsenal card.
   else if (civIsEuropean() == true)
   {
      researchBuildingID = getUnit(cUnitTypeArsenal, cMyID, cUnitStateAlive);
   }
   else
   {
      aiEchoWarning("Unrecognized civ, what Arsenal do we have?");
      xsDisableRule("advancedArsenalUpgradeMonitor");
      return;
   }
   
   // Shared Upgrades.
   bool canDisableSelf = researchSimpleTechByCondition(cTechPaperCartridge,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractGunpowderTrooper, cUnitStateABQ) >= 8); },
      -1, researchBuildingID);
   
   canDisableSelf &= researchSimpleTechByCondition(cTechFlintlock,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractGunpowderTrooper, cUnitStateABQ) >= 8); },
      -1, researchBuildingID);
   
   canDisableSelf &= researchSimpleTechByCondition(cTechProfessionalGunners,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArtillery, cUnitStateABQ) >= 6); },
      -1, researchBuildingID);
   
   canDisableSelf &= researchSimpleTechByCondition(cTechPillage,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractHandCavalry, cUnitStateABQ) >= 8); },
      -1, researchBuildingID);
   
   // The Golden Pavilion doesn't have the following 2 upgrades so don't check.
   if ((cMyCiv != cCivJapanese) && (cMyCiv != cCivSPCJapanese) && (cMyCiv != cCivSPCJapaneseEnemy))
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechTrunion,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractArtillery, cUnitStateABQ) >= 6); },
         -1, researchBuildingID);
      
      // Only these civs have access to this upgrade from all the European civs.
      if ((cMyCiv == cCivBritish) || (cMyCiv == cCivDutch) || (cMyCiv == cCivOttomans) || (cMyCiv == cCivRussians) ||
         (cMyCiv == cCivDESwedish))
      {
         canDisableSelf &= researchSimpleTechByCondition(cTechIncendiaryGrenades,
            []() -> bool { return (kbUnitCount(cMyID, cUnitTypeGrenadier, cUnitStateABQ) >= 8); },
            -1, researchBuildingID);
      }
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("advancedArsenalUpgradeMonitor");
   }
}

//==============================================================================
/* churchUpgradeMonitor
   We don't get Bastion because the AI doesn't build Walls at this moment.
   We don't get Marcantilism because the AI isn't very good with shipments.
   We don't get Mission Fervor because the AI has no proper healing system.
   This monitor is also used for the specific Mexican Cathedral upgrades.
   We don't get the Padre specific technologies since the AI doesn't know how to use their effects.
   We don't get Holy Mass because the AI isn't very good with shipments.
   We don't get State Religion because we can't plan for this and it costs Gold here.

   TODO: - Support for all Royal Decree technologies.
*/
//==============================================================================
rule churchUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule churchUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   int churchID = getUnit(cUnitTypeChurch);
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypeypChurch);
   }
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypeShrine);
   }
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypedeCathedral);
   }
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypedeBasilica);
   }
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypedeChurchDanish);
   }
   if (churchID == -1)
   {
      churchID = getUnit(cUnitTypedeChurchPolish);
   }
   if (churchID == -1)
   {
      debugTechs("Found no valid Church type building to research from.");
      return;
   }
   int researchBuildingPUID = kbUnitGetProtoUnitID(churchID);

   // Just get the 2 LOS upgrades, still low priority upgrades.
   bool canDisableSelf = researchSimpleTech(cTechChurchTownWatch, researchBuildingPUID, -1, 49);
   
   canDisableSelf &= researchSimpleTech(cTechChurchGasLighting, researchBuildingPUID, -1, 49);
   
   // Get the 2 training time reduction upgrades once we already have 60% of our gMaxPop.
   canDisableSelf &= ((researchSimpleTechByCondition(cTechChurchMassCavalry,
      []() -> bool { return (kbGetPop() >= gMaxPop * 0.6); },
      researchBuildingPUID)) ||
      (cvMaxAge < cAge4));
   
   if (civIsAfrican() == true)
   {
      canDisableSelf &= ((researchSimpleTechByCondition(cTechChurchStandingArmyAfrican,
         []() -> bool { return (kbGetPop() >= gMaxPop * 0.6); },
         researchBuildingPUID)) ||
         (cvMaxAge < cAge4));
   }
   else
   {
      canDisableSelf &= ((researchSimpleTechByCondition(cTechChurchStandingArmy,
         []() -> bool { return (kbGetPop() >= gMaxPop * 0.6); },
         researchBuildingPUID)) ||
         (cvMaxAge < cAge4));
   }
   
   if (cMyCiv == cCivDEMexicans)
   {
      // Only get this upgrade when we're at max Houses. We will make less Houses on lower difficulties so account for that.
      canDisableSelf &= researchSimpleTechByCondition(cTechDEChurchSevenHouses,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeHouseMed, cUnitStateAlive) == gMaxPop / 10); },
         researchBuildingPUID);
      
      // Get at 500xp.
      canDisableSelf &= researchSimpleTechByCondition(cTechDEChurchDiaDeLosMuertos,
         []() -> bool { return (kbTechGetHCCardValuePerResource(cTechDEChurchDiaDeLosMuertos, cResourceXP) >= 500); },
         researchBuildingPUID);
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("churchUpgradeMonitor");
   }
}

//==============================================================================
// factoryUpgradeMonitor
//==============================================================================
rule factoryUpgradeMonitor
inactive
minInterval 45
{
   if (cvOkToResearchEconomicUpgrades == false && cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule factoryUpgradeMonitor ---");

   // We can rebuild Factories in Independence mode.
   if (aiGetGameMode() != cGameModeIndependence)
   {
      if ((kbUnitCount(cMyID, cUnitTypeFactory, cUnitStateABQ) < 1) &&
         (kbUnitCount(cMyID, cUnitTypeFactoryWagon, cUnitStateAlive) < 1))
      {
         debugTechs("We no longer have a Factory, disabling.");
         xsDisableRule("factoryUpgradeMonitor");
         return;
      }
   }
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   
   bool canDisableSelf = true;

   if (cvOkToResearchEconomicUpgrades == true)
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechFactoryCannery,
      []() -> bool { return (getUnitCountByTactic(cUnitTypeFactory, cMyID, cUnitStateAlive, cTacticFood) >= 1); },
      cUnitTypeFactory);
   
      canDisableSelf &= researchSimpleTechByCondition(cTechFactoryWaterPower,
         []() -> bool { return (getUnitCountByTactic(cUnitTypeFactory, cMyID, cUnitStateAlive, cTacticWood) >= 1); },
         cUnitTypeFactory);

      canDisableSelf &= researchSimpleTechByCondition(cTechFactorySteamPower,
         []() -> bool { return (getUnitCountByTactic(cUnitTypeFactory, cMyID, cUnitStateAlive, cTacticNormal) >= 1); },
         cUnitTypeFactory);
   }
   else
   {
      canDisableSelf = false;
   }
   
   if (cvOkToResearchMilitaryUpgrades == true)
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechFactoryMassProduction,
         []() -> bool { return (getUnitCountByTactic(cUnitTypeFactory, cMyID, cUnitStateAlive, cTacticCannon) >= 1); },
         cUnitTypeFactory);
   
      if (cvMaxAge == cAge5)
      {
         if (cMyCiv == cCivOttomans)
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechImperialBombard,
               []() -> bool { return (kbUnitCount(cMyID, cUnitTypeGreatBombard, cUnitStateAlive) >= 2); },
               cUnitTypeFactory);
         }
         else if (cMyCiv == cCivBritish)
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechImperialRocket,
               []() -> bool { return (kbUnitCount(cMyID, cUnitTypeRocket, cUnitStateAlive) >= 2); },
               cUnitTypeFactory);
         }
         else
         {
            canDisableSelf &= researchSimpleTechByCondition(cTechImperialCannon,
               []() -> bool { return (kbUnitCount(cMyID, cUnitTypeCannon, cUnitStateAlive) >= 2); },
               cUnitTypeFactory);
         }
      }
      else
      {
         canDisableSelf = false;
      }
   }
   else
   {
      canDisableSelf = false;
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("factoryUpgradeMonitor");
   }
}

//==============================================================================
// GalataTowerDistrictEventHandler
//==============================================================================
void GalataTowerDistrictEventHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      if (kbTechGetStatus(cTechChurchGalataTowerDistrict) == cTechStatusActive)
      {
         updateSettlersAndPopManager();
      }
   }
}

//==============================================================================
// TopkapiEventHandler
//==============================================================================
void TopkapiEventHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      if (kbTechGetStatus(cTechChurchTopkapi) == cTechStatusActive)
      {
         updateSettlersAndPopManager();
      }
   }
}

//==============================================================================
// TanzimatEventHandler
//==============================================================================
void TanzimatEventHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      if (kbTechGetStatus(cTechChurchTanzimat) == cTechStatusActive)
      {
         updateSettlersAndPopManager();
      }
   }
}

//==============================================================================
/* ottomanMonitor
   This Rule is a little bit more complex since we don't want to get Settler BL increases
   when that would put our BL above our own Settler limits.
   But our Settler limits change when we're playing SPC so we must take all that into account.
*/
//==============================================================================
rule ottomanMonitor
inactive
minInterval 25
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule ottomanMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   
   // If we have no Mosque we're done.
   int mosqueID = getUnit(cUnitTypeChurch, cMyID, cUnitStateAlive);
   if (mosqueID < 0)
   {
      debugTechs("Currently don't own a Mosque.");
      return;
   }
   
   bool canDisableSelf = researchSimpleTech(cTechChurchMilletSystem, -1, mosqueID, 70);
   
   if (cDifficultyCurrent >= cDifficultyModerate)
   {
      canDisableSelf &= researchSimpleTech(cTechChurchKopruluViziers, -1, mosqueID);
      
      canDisableSelf &= researchSimpleTech(cTechChurchAbbassidMarket, -1, mosqueID);
      
      // 25 Settler limit to 45.
      canDisableSelf &= researchSimpleTechByConditionEventHandler(cTechChurchGalataTowerDistrict,
         []() -> bool { return (kbGetBuildLimit(cMyID, cUnitTypeSettler) -
            kbUnitCount(cMyID, cUnitTypeSettler, cUnitStateABQ) <= 5); },
         "GalataTowerDistrictEventHandler", -1, mosqueID, 70);
      
      if ((cDifficultyCurrent >= cDifficultyHard) ||
         ((cDifficultyCurrent == cDifficultyModerate) && (gSPC == false)))
      {
         // 45 Settler limit to 70.
         canDisableSelf &= researchSimpleTechByConditionEventHandler(cTechChurchTopkapi,
            []() -> bool { return (kbGetBuildLimit(cMyID, cUnitTypeSettler) -
               kbUnitCount(cMyID, cUnitTypeSettler, cUnitStateABQ) <= 7); },
            "TopkapiEventHandler", -1, mosqueID, 70);
         
         if ((cDifficultyCurrent >= cDifficultyExpert) ||
            ((cDifficultyCurrent == cDifficultyHard) && (gSPC == false)))
         {
            // 70 Settler limit to 99.
            canDisableSelf &= researchSimpleTechByConditionEventHandler(cTechChurchTanzimat,
               []() -> bool { return (kbGetBuildLimit(cMyID, cUnitTypeSettler) -
                  kbUnitCount(cMyID, cUnitTypeSettler, cUnitStateABQ) < 10); },
               "TanzimatEventHandler", -1, mosqueID, 70);
         }
      }
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("ottomanMonitor");
      return;
   }
}

//==============================================================================
// warHutUpgradeMonitor
// Separate from Tower upgrades, intended.
//==============================================================================
rule warHutUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule warHutUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }
   
   bool canDisableSelf = researchSimpleTechByCondition(cTechStrongWarHut,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) >= 3); },
      cUnitTypeWarHut);
   
   canDisableSelf &= ((researchSimpleTechByCondition(cTechMightyWarHut,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) >= 4); },
      cUnitTypeWarHut)) ||
      cvMaxAge < cAge4);
   
   if (canDisableSelf == true)
   {
      xsDisableRule("warHutUpgradeMonitor");
   }
}

//==============================================================================
// bigButtonAztecMonitor
// This rule researches all the big button upgrades for the Aztecs.
// Excluding the raiding parties, those are used as minutemen in useWarParties.
// Cipactli Worship just too expensive for naval warfare.
//==============================================================================
rule bigButtonAztecMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule bigButtonAztecMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Only get these upgrades if we have a healthy economy.
   float maxEcoPop = aiGetEconomyPop();
   if (maxEcoPop <= 0.0)
   {
      return;
   }
   float currentEcoPop = aiGetCurrentEconomyPop();
   if (currentEcoPop / maxEcoPop < 0.5)
   {
      debugTechs("Our economy is too weak to consider big button upgrades.");
      return;
   }
   
   // Cheap upgrade, just get it and hope our War Chief stays alive.
   bool canDisableSelf = researchSimpleTechByCondition(cTechBigFirepitFounder,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeCommunityPlaza, cUnitStateABQ) >= 1); },
      cUnitTypeCommunityPlaza);
   
   // Get at least 8 Otontin Slingers.
   canDisableSelf &= researchSimpleTechByCondition(cTechBigHouseCoatlicue,
      []() -> bool { return ( (xsGetTime() >= 16 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeHouseAztec, cUnitStateABQ) >= 1) &&
         (indexProtoUnitInUnitPicker(cUnitTypexpMacehualtin) > -1)); },
      cUnitTypeHouseAztec);
   
   // Get at least 12 Puma Spearmen.
   canDisableSelf &= researchSimpleTechByCondition(cTechBigWarHutBarometz,
      []() -> bool { return ((xsGetTime() >= 24 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) >= 1) &&
         (indexProtoUnitInUnitPicker(cUnitTypexpPumaMan) > -1)); },
      cUnitTypeWarHut);
   
   // Get at least 10 Eagle Runner Knights.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigFarmCinteotl,
      []() -> bool {return ((xsGetTime() >= 20 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeFarm, cUnitStateABQ) >= 1) &&
         (indexProtoUnitInUnitPicker(cUnitTypexpMacehualtin) > -1)); },
      cUnitTypeFarm));
   
   // Get at least 10 Arrow Knights.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigNoblesHutWarSong,
      []() -> bool {return ((xsGetTime() >= 20 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeNoblesHut, cUnitStateABQ) >= 1) &&
         (indexProtoUnitInUnitPicker(cUnitTypexpArrowKnight) > -1)); },
      cUnitTypeNoblesHut));
   
   // Get at least 7 Skull Knights.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigPlantationTezcatlipoca,
      []() -> bool { return ((xsGetTime() >= 28 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypePlantation, cUnitStateABQ) >= 1)); },
      cUnitTypePlantation));

   // ADDED: Nov 8, 2025
   // Use Aztec big button to overpop on the build limit, lower priority upgrade just because it's naval.
   canDisableSelf &= ((researchSimpleTechByCondition(cTechBigDockCipactli,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeDock, cUnitStateAlive) >= 1) &&
      (kbUnitCount(cMyID, cUnitTypexpTlalocCanoe, cUnitStateAlive) >= 3) && kbGetAge() == cAge5); },
      cUnitTypeDock, -1, 45)) ||
      (gNavyMap == false));
   
   if (canDisableSelf == true)
   {
      xsDisableRule("bigButtonAztecMonitor");
   }
}

//==============================================================================
// AotWTechsMonitor
//==============================================================================
rule AotWTechsMonitor
inactive
minInterval 60
{
   if (cMyCiv == cCivJesuits)
   {
      bool canDisableSelf = ((researchSimpleTech(cTechBigCommunityPlazaJesuits, cUnitTypeCommunityPlaza, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivInuitsMain)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBigCommunityPlazaInuit, cUnitTypeCommunityPlaza, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivCharrua)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBigCorralCharrua, cUnitTypeCharruaCorral, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivTupiMain)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBigCommunityPlazaTupi, cUnitTypeCommunityPlaza, -1, 100)) ||
      (cvMaxAge < cAge2));
	  
	  canDisableSelf &= ((researchSimpleTech(cTechBigCorralTupi, cUnitTypeAnimalPen, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivCherokeeMain)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBigMarketCherokee, cUnitTypeMarket, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivCalusa)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBigDockCalusa, cUnitTypeCalusaWatercourt, -1, 100)) ||
      (cvMaxAge < cAge3));
   }
   if (cMyCiv == cCivCowboys)
   {
      canDisableSelf &= ((researchSimpleTech(cTechCowboysRanchUpgrades, cUnitTypeCowboyRanch, -1, 100)) ||
      (cvMaxAge < cAge2));
   }
   if (cMyCiv == cCivBurgundians)
   {
      canDisableSelf &= ((researchSimpleTech(cTechBurgundianFlemishMovement, cUnitTypeTownCenter, -1, 100)) ||
      (cvMaxAge < cAge3));
	  
	  canDisableSelf &= ((researchSimpleTech(cTechBurgundianFlemishUprising, cUnitTypeTownCenter, -1, 100)) ||
      (cvMaxAge < cAge4));
	  
	  if (cDifficultyCurrent >= cDifficultyHard)
	  {
		canDisableSelf &= ((researchSimpleTech(cTechBurgundianFlemishRevolt, cUnitTypeTownCenter, -1, 100)) ||
		(cvMaxAge < cAge5));
	  }
   }
}

//==============================================================================
// bigButtonIncaMonitor
// This rule researches all the big button upgrades for the Incas.
// Excluding the raiding parties, those are used as minutemen in useWarParties.
// We don't get Queen's Festival since it's just underpowered right now.
// We don't get Inti Festival since the AI isn't particularly good at using shipments anyway.
// We don't get Viracocha Worship since we don't have a specific strategy on what to do with those 2 builders.
// We don't get Urcuchillay Worship since we don't have a resource strategy to base this upgrade on.
//==============================================================================
rule bigButtonIncaMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule bigButtonIncaMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Only get these upgrades if we have a healthy economy.
   float maxEcoPop = aiGetEconomyPop();
   if (maxEcoPop <= 0.0)
   {
      return;
   }
   float currentEcoPop = aiGetCurrentEconomyPop();
   if (currentEcoPop / maxEcoPop < 0.5)
   {
      debugTechs("Our economy is too weak to consider big button upgrades.");
      return;
   }
   
   // Get at least 4 Fishing Boats & Chincha Rafts.
   bool canDisableSelf = ((researchSimpleTechByCondition(cTechdeBigDockTotora,
      []() -> bool { return ((xsGetTime() >= 20 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeDock, cUnitStateABQ) >= 1)); },
      cUnitTypeDock)) ||
      (gNavyMap == false));
   
   // Have at least 10 Infantry before we get this upgrade.
   canDisableSelf &= (researchSimpleTechByCondition(cTechdeBigWarHutHualcana,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeAbstractInfantry, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypeAbstractLightInfantry, cUnitStateABQ) >= 10) &&
         (kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) >= 1)); },
      cUnitTypeWarHut));
   
   // Get at least 6 Macemen.
   canDisableSelf &= (researchSimpleTechByCondition(cTechdeBigFirePitRoyalFestival,
      []() -> bool { return ((xsGetTime() >= 24 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeCommunityPlaza, cUnitStateABQ) >= 1) &&
         (indexProtoUnitInUnitPicker(cUnitTypedeMaceman) > -1)); },
      cUnitTypeCommunityPlaza));
   
   // We're already in Industrial and have 2+ Estates, still a low priority upgrade.
   canDisableSelf &= (researchSimpleTechByCondition(cTechdeBigPlantationCoca,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypePlantation, cUnitStateABQ) >= 2); },
      cUnitTypePlantation, -1, 45));
   
   // Expensive upgrade so make sure we're already progressed pretty far in the game.
   canDisableSelf &= (researchSimpleTechByCondition(cTechdeBigStrongholdThunderbolts,
      []() -> bool {return ((kbGetAge() >= cAge4) &&
         (kbUnitCount(cMyID, cUnitTypedeIncaStronghold, cUnitStateABQ) >= 1) &&
         (kbGetPop() >= gMaxPop * 0.6)); },
      cUnitTypedeIncaStronghold));
   
   if (canDisableSelf == true)
   {
      xsDisableRule("bigButtonIncaMonitor");
   }
}

//==============================================================================
// bigButtonLakotaMonitor
// This rule researches all the big button upgrades for the Lakota.
// Excluding the raiding parties, those are used as minutemen in useWarParties.
// We don't get Battle Anger since it's pretty expensive and our War Chief micro/macro isn't good enough.
// We don't get New Year Festival since the AI isn't particularly good at using shipments anyway.
//==============================================================================
rule bigButtonLakotaMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule bigButtonLakotaMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Only get these upgrades if we have a healthy economy.
   float maxEcoPop = aiGetEconomyPop();
   if (maxEcoPop <= 0.0)
   {
      return;
   }
   float currentEcoPop = aiGetCurrentEconomyPop();
   if (currentEcoPop / maxEcoPop < 0.5)
   {
      debugTechs("Our economy is too weak to consider big button upgrades.");
      return;
   }
   
   // Get the upgrade if we have 12 or more cavalry units.
   bool canDisableSelf = researchSimpleTechByCondition(cTechBigFarmHorsemanship,
      []() -> bool {return ((kbUnitCount(cMyID, cUnitTypeFarm, cUnitStateABQ) >= 1) &&
         (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 12)); },
      cUnitTypeFarm);
   
   // Get the upgrade if we see at least 2 enemy artillery, since we're Lakota we can assume we will train cavalry to counter
   // the artillery.
   canDisableSelf &= researchSimpleTechByCondition(cTechBigCorralBonepipeArmor,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeCorral, cUnitStateABQ) >= 1) &&
         (getUnitCountByLocation(cUnitTypeAbstractArtillery, cPlayerRelationEnemyNotGaia, cUnitStateAlive) >= 2)); },
      cUnitTypeCorral);
   
   // Just get the upgrade when in Fortress age, still a low priority upgrade.
   canDisableSelf &= (researchSimpleTechByCondition(cTechDEBigTribalMarketplaceCoopLakota,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeFurTrade, cUnitStateABQ) >= 1 && kbGetAge() >= cAge3); },
      cUnitTypedeFurTrade, -1, 45));
   
   // Get the upgrade if we have atleast 3 War ships, lower priority upgrade just because it's naval.
   canDisableSelf &= ((researchSimpleTechByCondition(cTechBigDockFlamingArrows,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeDock, cUnitStateABQ) >= 1) &&
         (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3)); },
      cUnitTypeDock, -1, 45)) ||
      (gNavyMap == false));
   
   // Just get the upgrade when in Fortress age, still a low priority upgrade.
   canDisableSelf &= (researchSimpleTech(cTechBigWarHutWarDrums, cUnitTypeWarHut, -1, 45));
   
   // Get the upgrade if we have at least 10 Rifle units.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigPlantationGunTrade,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypePlantation, cUnitStateABQ) >= 1) &&
         ((kbUnitCount(cMyID, cUnitTypexpWarRifle, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypexpRifleRider, cUnitStateABQ) >= 10))); },
      cUnitTypePlantation));
   
   if (canDisableSelf == true)
   {
      xsDisableRule("bigButtonLakotaMonitor");
   }
}

//==============================================================================
// bigButtonHaudenosauneeMonitor
// This rule researches all the big button upgrades for the Haudenosaunee.
// Excluding the raiding parties, those are used as minutemen in useWarParties.
// We don't get Secret Society since the AI has no real strategy for healing units and it will
//     just lose its War Chief anyway and not retreat it to use it as a healer.
// We don't get New Year Festival since the AI isn't particularly good at using shipments anyway.
//==============================================================================
rule bigButtonHaudenosauneeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule bigButtonHaudenosauneeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Only get these upgrades if we have a healthy economy.
   float maxEcoPop = aiGetEconomyPop();
   if (maxEcoPop <= 0.0)
   {
      return;
   }
   float currentEcoPop = aiGetCurrentEconomyPop();
   if (currentEcoPop / maxEcoPop < 0.5)
   {
      debugTechs("Our economy is too weak to consider big button upgrades.");
      return;
   }
   
   // Get the upgrade if we have 8 or more cavalry units.
   bool canDisableSelf = researchSimpleTechByCondition(cTechBigCorralHorseSecrets,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeCorral, cUnitStateABQ) >= 1) &&
         (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 8)); },
      cUnitTypeCorral);
   
   // Get the upgrade if we have 25 or more affected units or if 20 minutes have passed and we have 10 or more affected units,
   // it's a great upgrade so we kinda need it.
   int techStatus = kbTechGetStatus(cTechBigWarHutLacrosse);
   if (techStatus == cTechStatusObtainable)
   {
      int planID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, cTechBigWarHutLacrosse);
      bool buildingAlive = kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateAlive) >= 1;
      int unitCount = kbUnitCount(cMyID, cUnitTypexpAenna, cUnitStateAlive) +
         kbUnitCount(cMyID, cUnitTypexpTomahawk, cUnitStateAlive) +
         kbUnitCount(cMyID, cUnitTypexpMusketWarrior, cUnitStateAlive);
      if (planID >= 0)
      {
         if ((buildingAlive == false) || (unitCount < 10))
         {
            aiPlanDestroy(planID);
         }
      }
      else if ((buildingAlive == true) && ((unitCount >= 25) || ((xsGetTime() >= 20 * 60 * 1000) && (unitCount >= 10))))
      {
         createSimpleResearchPlan(cTechBigWarHutLacrosse, cUnitTypeWarHut);
      }
   }
   canDisableSelf &= techStatus == cTechStatusActive;
   
   // Just get the upgrade when in Fortress age, still a low priority upgrade.
   canDisableSelf &= (researchSimpleTechByCondition(cTechDEBigTribalMarketplaceCoopHaudenosaunee,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeFurTrade, cUnitStateABQ) >= 1 && kbGetAge() >= cAge3); },
      cUnitTypedeFurTrade, -1, 45));

   // Get the upgrade if we have atleast 3 War ships, lower priority upgrade just because it's naval.
   canDisableSelf &= ((researchSimpleTechByCondition(cTechBigDockRawhideCovers,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeDock, cUnitStateABQ) >= 1) &&
         (kbUnitCount(cMyID, cUnitTypeAbstractWarShip, cUnitStateABQ) >= 3)); },
      cUnitTypeDock, -1, 45)) ||
      (gNavyMap == false));
   
   // Get this upgrade later in the game since it's not that good.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigSiegeshopSiegeDrill,
      []() -> bool { return ((kbUnitCount(cMyID, cUnitTypeArtilleryDepot, cUnitStateABQ) >= 1) &&
         (kbUnitCount(cMyID, cUnitTypexpRam, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypexpMantlet, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypexpLightCannon, cUnitStateABQ) >= 8)); },
      cUnitTypeArtilleryDepot));
      
   // Get maximum amount of coin.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigPlantationMapleFestival,
      []() -> bool { return ((xsGetTime() >= 30 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypePlantation, cUnitStateABQ) >= 1)); },
      cUnitTypePlantation));
      
   // Get maximum amount of food.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigFarmStrawberry,
      []() -> bool { return ((xsGetTime() >= 30 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeFarm, cUnitStateABQ) >= 1)); },
      cUnitTypeFarm));
      
   // Get maximum amount of wood.
   canDisableSelf &= (researchSimpleTechByCondition(cTechBigLonghouseWoodlandDwellers,
      []() -> bool { return ((xsGetTime() >= 30 * 60 * 1000) &&
         (kbUnitCount(cMyID, cUnitTypeLonghouse, cUnitStateABQ) >= 1)); },
      cUnitTypeLonghouse));
   
   if (canDisableSelf == true)
   {
      xsDisableRule("bigButtonHaudenosauneeMonitor");
   }
}

//==============================================================================
// tamboUpgradeMonitor
//==============================================================================
rule tamboUpgradeMonitor
inactive
minInterval 90
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule tamboUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   bool canDisableSelf = researchSimpleTechByCondition(cTechdeMightyTambos,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypeTradingPost, cUnitStateABQ) >= 2); },
      cUnitTypeTradingPost);
   
   if (canDisableSelf == true)
   {
      xsDisableRule("tamboUpgradeMonitor");
   }
}

//==============================================================================
// strongholdUpgradeMonitor
//==============================================================================
rule strongholdUpgradeMonitor
inactive
minInterval 75
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule strongholdUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   bool canDisableSelf = researchSimpleTechByCondition(cTechdePukaras,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeIncaStronghold, cUnitStateAlive) +
         kbUnitCount(cMyID, cUnitTypeWarHut, cUnitStateABQ) +
         kbUnitCount(cMyID, cUnitTypeTradingPost, cUnitStateABQ) >= 3); },
      cUnitTypedeIncaStronghold);
   
   if (cDifficultyCurrent >= cDifficultyHard)
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechdeSacsayhuaman,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeIncaStronghold, cUnitStateAlive) >= 3); },
         cUnitTypedeIncaStronghold);
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("strongholdUpgradeMonitor");
   }
}

//==============================================================================
// cercadoUpgradeMonitor
//==============================================================================
rule cercadoUpgradeMonitor
inactive
minInterval 75
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule cercadoUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

      bool canDisableSelf = researchSimpleTechByCondition(cTechMuiscaCercadoArrowslits,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeMuiscaCercado, cUnitStateAlive) >= 1); },
         cUnitTypeMuiscaCercado);
   
   if (cDifficultyCurrent >= cDifficultyHard)
   {
      canDisableSelf &= researchSimpleTechByCondition(cTechMuiscaCercadoWoodenPalisades,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeMuiscaCercado, cUnitStateAlive) >= 3); },
         cUnitTypeMuiscaCercado);
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("cercadoUpgradeMonitor");
   }
}

//==============================================================================
// monasteryUpgradeMonitor
//==============================================================================
rule monasteryUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule monasteryUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // If we don't have a Monastery alive we are done here.
   int monasteryID = getUnit(cUnitTypeypMonastery, cMyID);
   if (monasteryID < 0)
   {
      debugTechs("Currently don't have a Monastery, can't research anything.");
      return;
   }
   
   bool canDisableSelf = true;
   
   // We don't get the 2 upgrades to increase the strength of the Monk because we have no micro for him.
   if ((cMyCiv == cCivChinese) || (cMyCiv == cCivSPCChinese))
   {
      canDisableSelf = researchSimpleTechByCondition(cTechypMonasteryDiscipleAura,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeypMonkDisciple, cUnitStateABQ) >= 8); },
         -1, monasteryID);
      
      canDisableSelf &= researchSimpleTechByCondition(cTechypMonasteryShaolinWarrior,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeypMonkDisciple, cUnitStateABQ) >= 8); },
         -1, monasteryID);
   }
   
   // We don't get the Tiger because that is just wasting resources for us.
   // We don't get the healing upgrade because we have no logic to use the Monks as healers and not lose them.
   // We don't get Crushing Force because we don't micro the Monks and will probably lose them.
   else if ((cMyCiv == cCivIndians) || (cMyCiv == cCivSPCIndians))
   {
      canDisableSelf = researchSimpleTechByCondition(cTechypMonasteryIndianSpeed,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateABQ) >= 15); },
         -1, monasteryID);
   }
   
   // else // We are Japanese.
   //{
   // We don't get anything from the Japanese because all their upgrades are about improving the Monks.
   //}
   
   if (canDisableSelf == true)
   {
      xsDisableRule("monasteryUpgradeMonitor");
   }
}

//==============================================================================
// chooseConsulateFlag
// We try to take some cv into account when choosing but it isn't 100% safe.
//==============================================================================
void chooseConsulateFlag(int consulateID = -1)
{
   int consulatePlanID = -1;
   int randomizer = aiRandInt(100); // 0-99.
   int flag_button_id = -1;

   if (gConsulateFlagTechID < 0)
   {
      // Choice biased towards Russians.
      if ((cMyCiv == cCivChinese) || (cMyCiv == cCivSPCChinese))
      {
         if (randomizer < 52) // 52% Probability.
         {
            if (cvOkToBuild == true)
            {
               flag_button_id = cTechypBigConsulateRussians;
            }
            else // All techs are buildings so makes no sense to chose it when false.
            {
               flag_button_id = cTechypBigConsulateBritish;
            }
         }
         else if (randomizer < 68) // 16% Probability.
         {
            flag_button_id = cTechypBigConsulateBritish;
         }
         else if (randomizer < 84) // 16% Probability.
         {
            flag_button_id = cTechypBigConsulateFrench;
         }
         else // 16% Probability.
         {
            flag_button_id = cTechypBigConsulateGermans;
         }
      }
      
      // Choice biased towards Portuguese on water maps, towards others on land maps.
      if ((cMyCiv == cCivIndians) || (cMyCiv == cCivSPCIndians))
      {
         if (gHaveWaterSpawnFlag == true) // Water map with a spawn point.
         {
            if (randomizer < 52) // 52 % probability
            {
               flag_button_id = cTechypBigConsulatePortuguese;
            }
            else if (randomizer < 68) // 16 % probability
            {
               flag_button_id = cTechypBigConsulateBritish;
            }
            else if (randomizer < 84) // 16 % probability
            {
               flag_button_id = cTechypBigConsulateFrench;
            }
            else // 16 % probability
            {
               flag_button_id = cTechypBigConsulateOttomans;
               xsEnableRule("consulateLevy");
            }
         }
         else // Land map, ignore Portuguese since all their techs need a spawn flag.
         {
            if (randomizer < 44) // 44% Probability.
            {
               if (cvOkToTrainArmy == true)
               {
                  flag_button_id = cTechypBigConsulateBritish;
               }
               else
               {
                  flag_button_id = cTechypBigConsulateFrench;
               }
            }
            else if (randomizer < 72) // 28% Probability.
            {
               flag_button_id = cTechypBigConsulateFrench;
            }
            else // 28% Probability.
            {
               flag_button_id = cTechypBigConsulateOttomans;
               xsEnableRule("consulateLevy");
            }
         }
      }
      
      // Choice biased towards Portuguese on water maps, towards Isolation on land maps
      if ((cMyCiv == cCivJapanese) || (cMyCiv == cCivSPCJapanese) || (cMyCiv == cCivSPCJapanese))
      {
         if (gHaveWaterSpawnFlag == true) // Water map with a spawn point.
         {
            if (randomizer < 40) // 40% Probability.
            {
               flag_button_id = cTechypBigConsulatePortuguese;
            }
            else if (randomizer < 60) // 20% Probability.
            {
               flag_button_id = cTechypBigConsulateJapanese;
            }
            else if (randomizer < 80) // 20% Probability.
            {
               if (cvOkToBuild == true) // All techs are buildings so makes no sense to chose it when false.
               {
                  flag_button_id = cTechypBigConsulateDutch;
               }
               else
               {
                  flag_button_id = cTechypBigConsulateJapanese;
               }
            }
            else // 20% Probability.
            {
               flag_button_id = cTechypBigConsulateSpanish;
            }
         }
         else // Land map, ignore Portuguese since all their techs need a spawn flag.
         {
            if (randomizer < 68) // 68% Probability.
            {
               flag_button_id = cTechypBigConsulateJapanese;
            }
            else if (randomizer < 84) // 16% Probability.
            {
               if (cvOkToBuild == true) // All techs are buildings so makes no sense to chose it when false.
               {
                  flag_button_id = cTechypBigConsulateDutch;
               }
               else
               {
                  flag_button_id = cTechypBigConsulateJapanese;
               }
            }
            else // 16% Probability.
            {
               flag_button_id = cTechypBigConsulateSpanish;
            }
         }
      }
      
      gConsulateFlagTechID = flag_button_id;
   }
   
   if (kbTechGetStatus(gConsulateFlagTechID) == cTechStatusObtainable)
   {
      consulatePlanID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, gConsulateFlagTechID);
      if (consulatePlanID < 0)
      {
         debugTechs("Our chosen Consulate flag is: " + kbGetTechName(gConsulateFlagTechID) + ".");
         consulatePlanID = createSimpleResearchPlanSpecificBuilding(gConsulateFlagTechID, consulateID, cEconomyEscrowID, 40);
         aiPlanSetEventHandler(consulatePlanID, cPlanEventStateChange, "consulateFlagHandler");
      }
   }
}

//==============================================================================
// consulateFlagHandler
//==============================================================================
void consulateFlagHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      // Done.
      if (kbTechGetStatus(gConsulateFlagTechID) == cTechStatusActive)
      {
         debugTechs("We've successfully allied with Consulate: " + kbGetTechName(gConsulateFlagTechID) + ".");
         gConsulateFlagChosen = true;
      }
   }
}

//==============================================================================
// russianFortHandler
//==============================================================================
void russianFortHandler(int planID = -1)
{
   if (aiPlanGetState(planID) == -1)
   {
      // Done.
      if (kbTechGetStatus(cTechypConsulateRussianFortWagon) == cTechStatusActive)
      {
         forwardBaseManager(); // Handle the Fort Wagon.
      }
   }
}

//==============================================================================
/* consulateMonitor
   TODO:
   General rule: get all technologies before we move on to the next ally.

   China:
   - Start with Germans
   - Russian
   - French
   - End game on British, ignore Surgeons and Spies can get the brigade.

   India:
   - Start with Ottomans, only get 4 Settlers
   - Only Portuguese on water maps, get the Ironclad
   - French
   - Back to Ottoman for the Bombard
   - End game on British, ignore Surgeons and Spies can get the brigade.
   
   Japanese:
   - Start with Portuguese on a water map, don't get the Ironclad
   - Spanish
   - Dutch don't get livestock pen
   - If water map go back to Portuguese and get the Ironclad
   - End game on Japanese isolation, ignore Meji Restoration.
*/
//==============================================================================
rule consulateMonitor
inactive
minInterval 45
{
   if (cvOkToResearchEconomicUpgrades == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule consulateMonitor ---");

   int consulateID = getUnit(cUnitTypeypConsulate, cMyID, cUnitStateAlive);
   if (consulateID < 0)
   {
      debugTechs("Have no Consulate alive, do nothing.");
      return;
   }
   // If no option has been chosen already, choose one now
   if (gConsulateFlagChosen == false)
   {
      chooseConsulateFlag(consulateID);
      return;
   }
   if (gConsulateHaveAllUpgrades == true)
   {
      debugTechs("We have all the technologies we want from our Consulate allies, disabling.");
      xsDisableRule("consulateMonitor");
      return;
   }

   if (gDefensivelyOverrun == true)
   {
      debugTechs("Currently defensively overrun, don't research anything.");
      return;
   }

   switch (gConsulateFlagTechID)
   {
      case cTechypBigConsulateBritish:
      {
         if (cvOkToTrainArmy == true)
         {
            // 5 Petards.
            gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateBritishLifeGuards, -1, consulateID);
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         break;
      }
      case cTechypBigConsulateDutch: // We can only get this when we're allowed to build.
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateDutchSaloonWagon, -1, consulateID); // Bank Wagon.
         
         if (researchSimpleTech(cTechypConsulateDutchArsenalWagon, -1, consulateID) == true)
         {
            xsEnableRule("arsenalUpgradeMonitor");
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         
         if (researchSimpleTech(cTechypConsulateDutchChurchWagon, -1, consulateID) == false)
         {
            gConsulateHaveAllUpgrades = false;
         }
         break;
      }
      case cTechypBigConsulateFrench:
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateFrenchWoodCrates, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateFrenchCoinCrates, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateFrenchFoodCrates, -1, consulateID);
         break;
      }
      case cTechypBigConsulateGermans:
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateGermansCoinTrickle, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateGermansWoodTrickle, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateGermansFoodTrickle, -1, consulateID);
         break;
      }
      case cTechypBigConsulateJapanese:
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateJapaneseMasterTraining, -1, consulateID);
         if (cvOkToBuild == true)
         {
            gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateJapaneseMilitaryRickshaw, -1, consulateID);
         }
         break;
      }
      case cTechypBigConsulatePortuguese:
      {
         if ((gTimeToFish == true) && (researchSimpleTech(cTechypConsulatePortugueseFishingFleet, -1, consulateID) == true))
         {
            gConsulateHaveAllUpgrades = true;
         }
         if (cvOkToTrainNavy == true)
         {
            // Caravel.
            gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulatePortugueseExplorationFleet, -1, consulateID);
            // Ironclad.
            gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulatePortugueseExpeditionaryFleet, -1, consulateID);
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         break;
      }
      case cTechypBigConsulateOttomans:
      {
         // 4 Settlers.
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateOttomansInfantrySpeed, -1, consulateID);
         if (cvOkToTrainArmy == true)
         {
            // Great Bombards.
            gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateOttomansGunpowderSiege, -1, consulateID);
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         break;
      }
      case cTechypBigConsulateRussians: // We can only get this when we're allowed to build.
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateRussianFactoryWagon, -1, consulateID);
         if (cvOkToFortify == true)
         {
            // Blockhouse Wagon.
            gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateRussianOutpostWagon, -1, consulateID);
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         if (cvOkToBuildForts == true)
         {
            gConsulateHaveAllUpgrades &= researchSimpleTechByConditionEventHandler(cTechypConsulateRussianFortWagon,
               []() -> bool { return (true); }, "russianFortHandler", -1, consulateID, 50);
         }
         else
         {
            gConsulateHaveAllUpgrades = false;
         }
         break;
      }
      case cTechypBigConsulateSpanish:
      {
         gConsulateHaveAllUpgrades = researchSimpleTech(cTechypConsulateSpanishFasterShipments, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateSpanishEnhancedProfits, -1, consulateID);
         gConsulateHaveAllUpgrades &= researchSimpleTech(cTechypConsulateSpanishMercantilism, -1, consulateID);
         break;
      }
   }
}

//==============================================================================
// agraFortUpgradeMonitor
//==============================================================================
rule agraFortUpgradeMonitor
inactive
minInterval 90
{
   // Dynamically activated for Indians.
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule agraFortUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Check for the Agra Fort, if we don't find one we've lost it and we can disable this Rule.
   int agraFortID = getUnit(gAgraFortPUID);
   if (agraFortID < 0)
   {
      debugTechs("We've lost our Agra Fort, disabling.");
      xsDisableRule("agraFortUpgradeMonitor");
      return;
   }
   
   bool canDisableSelf = researchSimpleTech(cTechypFrontierAgra, -1, agraFortID);
   
   if (cDifficultyCurrent >= cDifficultyModerate)
   {
      canDisableSelf &= researchSimpleTech(cTechypFortifiedAgra, -1, agraFortID);
   }
   
   if (canDisableSelf == true)
   {
      xsDisableRule("agraFortUpgradeMonitor");
   }
}

//==============================================================================
// shrineUpgradeMonitor
//==============================================================================
rule shrineUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule shrineUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   // Disable Rule once the upgrade is active.
   if (kbTechGetStatus(cTechypShrineFortressUpgrade) == cTechStatusActive)
   {
      debugTechs("We've got the final upgrade, disabling.");
      xsDisableRule("shrineUpgradeMonitor");
      return;
   }
   int threshold = 15;
   int toshoguShrineID = getUnit(gToshoguShrinePUID);
   // Check for the Toshogu Shrine, this building boosts our Shrines so can have a lower threshold.
   if (toshoguShrineID >= 0)
   {
      threshold = 10;
   }
   
   int shrineCount = kbUnitCount(cMyID, cUnitTypeypShrineJapanese, cUnitStateABQ);
   
   int planID = aiPlanGetIDByTypeAndVariableType(cPlanResearch, cResearchPlanTechID, cTechypShrineFortressUpgrade);
   if (planID >= 0)
   {
      if (shrineCount < threshold)
      {
         aiPlanDestroy(planID);
      }
   }
   else
   {
      if (shrineCount >= threshold)
      {
         researchSimpleTech(cTechypShrineFortressUpgrade, cUnitTypeypShrineJapanese);
      }
   }
}

//==============================================================================
// allianceUpgradeMonitor
// Researches upgrades gained via alliances for the African civilizations.
// Also researches 2 upgrades which are baseline inside the University / Mountain Monastery.
//==============================================================================
rule allianceUpgradeMonitor
inactive
minInterval 45
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule allianceUpgradeMonitor ---");

   int age = kbGetAge();
   // If all the values in the bool array are set to true it means we can disable this rule, but first make sure we actually
   // can't research any more Alliances.
   if (age == cAge5)
   {
      bool canDisableSelf = true;
      for (i = cAge1; < cAge5 + 1)
      {
         if (xsArrayGetBool(gAfricanAlliancesUpgrades, i) == false)
         {
            canDisableSelf = false;
         }
      }
      if (cMyCiv == cCivDEEthiopians &&
          kbTechGetStatus(cTechDESolomonicDynasty) != cTechStatusActive)
      {
         canDisableSelf = false;
      }
      if (canDisableSelf == true)
      {
         debugTechs("We've gotten all African alliance upgrades, disabling.");
         xsDisableRule("allianceUpgradeMonitor");
         return;
      }
   }
   
   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, not researching any technologies.");
      return;
   }

   bool bothTechsActive = false;
   if (cMyCiv == cCivDEHausa)
   {
      // Quit if we have no University.
      int universityID = getUnit(cUnitTypedeUniversity, cMyID);
      if (universityID < 0)
      {
         debugTechs("Currently have no University alive.");
         return;
      }
      
      if (age != cvMaxAge)
      {
         // Give the AI some space to get it in time.
         researchSimpleTechByCondition(cTechDETimbuktuManuscripts,
            []() -> bool { return (kbGetTechPercentComplete(gAgeUpResearchPlan) < 5); },
            -1, universityID, 99);
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex) == false)
      {
         if (researchSimpleTech(cTechDENatBerberDesertKings, -1, universityID) == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceBerbersIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex) == false)
      {
         bothTechsActive = researchSimpleTech(cTechDEAllegianceHausaKanoChronicle, -1, universityID);
         
         bothTechsActive &= researchSimpleTech(cTechDEAllegianceHausaArewa, -1, universityID);
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceSonghaiIndex) == false)
      {
         bothTechsActive = researchSimpleTechByCondition(cTechDEAllegianceSonghaiTimbuktuChronicle,
            []() -> bool { return (kbTechGetHCCardValuePerResource(cTechDEAllegianceSonghaiMansaMusaEpic, cResourceInfluence)
               >= 1000); }, -1, universityID);
         
         bothTechsActive &= researchSimpleTechByCondition(cTechDEAllegianceSonghaiMansaMusaEpic,
            []() -> bool { return (kbTechGetHCCardValuePerResource(cTechDEAllegianceSonghaiMansaMusaEpic, cResourceGold)
               >= 1000); }, -1, universityID);
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceHausaIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceAkanIndex) == false)
      {
         if (researchSimpleTech(cTechDENatAkanGoldEconomy, -1, universityID) == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceAkanIndex, true);
         }
      }
   }
   else // Ethiopia.
   {
      int mountainMonasteryID = getUnit(cUnitTypedeMountainMonastery, cMyID);
      if (mountainMonasteryID < 0)
      {
         debugTechs("Currently have no Mountain Monastery alive.");
         return;
      }
      
      if (age != cvMaxAge)
      {
         // Give the AI some space to get it in time.
         researchSimpleTechByCondition(cTechDEAxumChronicle,
            []() -> bool { return (kbGetTechPercentComplete(gAgeUpResearchPlan) < 5); },
            -1, mountainMonasteryID, 99);
      }
      
      researchSimpleTech(cTechDESolomonicDynasty, -1, mountainMonasteryID);
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex) == false)
      {
         bothTechsActive = true;

         if (gHaveWaterSpawnFlag == true)
         {
            bothTechsActive &= researchSimpleTech(cTechDENatSomaliBerberaSeaport, -1, mountainMonasteryID);
         }
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSomalisIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex) == false)
      {
         bothTechsActive = researchSimpleTech(cTechDEAllegiancePortugueseCrusaders, -1, mountainMonasteryID);
         
         bothTechsActive &= researchSimpleTechByCondition(cTechDEAllegiancePortugueseOrgans,
            []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeMountainMonastery, cUnitStateAlive) >= 3); },
            -1, mountainMonasteryID);
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAlliancePortugueseIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex) == false)
      {
         bothTechsActive = researchSimpleTech(cTechDENatSudaneseRedSeaTrade, -1, mountainMonasteryID);
         
         bothTechsActive &= researchSimpleTechByCondition(cTechDENatSudaneseQuiltedArmor,
            []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractCavalry, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypeAbstractLightInfantry, cUnitStateAlive) >= 8); },
            -1, mountainMonasteryID);
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceSudaneseIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceJesuitIndex) == false)
      {
         bothTechsActive = researchSimpleTech(cTechYPNatJesuitSchools, -1, mountainMonasteryID);
         
         bothTechsActive &= researchSimpleTechByCondition(cTechYPNatJesuitSmokelessPowder,
            []() -> bool { return (kbUnitCount(cMyID, cUnitTypeAbstractGunpowderTrooper, cUnitStateAlive) +
               kbUnitCount(cMyID, cUnitTypeAbstractArtillery, cUnitStateAlive) >= 10); },
            -1, mountainMonasteryID);
         
         if (bothTechsActive == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceJesuitIndex, true);
         }
      }
      
      if (xsArrayGetBool(gAfricanAlliancesUpgrades, cAllianceOromoIndex) == false)
      {
         if (researchSimpleTech(cTechDEAllegianceOromoUnits, -1, mountainMonasteryID) == true)
         {
            xsArraySetBool(gAfricanAlliancesUpgrades, cAllianceOromoIndex, true);
         }
      }
   }
}

//==============================================================================
// customsHouseUpgradeMonitor
//==============================================================================
rule customsHouseUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule customsHouseUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, don't research these techs.");
      return;
   }

   if (kbTechGetStatus(cTechDETollRegister) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDETollRegister, cUnitTypedeCustomsHouse);
      return;
   }
   if (kbTechGetStatus(cTechDEBorsen) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDEBorsen, cUnitTypedeCustomsHouse);
      return;
   }
   debugTechs("We've gotten all technologies we want from the Customs House, disabling rule.");
   xsDisableRule("customsHouseUpgradeMonitor");
}

//==============================================================================
// africanArtilleryUnlock
//==============================================================================
rule africanArtilleryUnlock
inactive
minInterval 60
{
   if (cvOkToTrainArtillery == false || cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }

   debugTechs("--- Running rule africanArtilleryUnlock ---");

   if (kbTechGetStatus(cTechDEImportedCannons) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDEImportedCannons, cUnitTypedePalace);
      return;
   }
   if (kbGetAge() <= cAge3)
   {
      return;
   }
   if (kbTechGetStatus(cTechDEImprovedCannonTrade) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDEImprovedCannonTrade, cUnitTypedePalace);
      return;
   }
   debugTechs("We've gotten all technologies to unlock African artillery, disabling rule.");
   xsDisableRule("africanArtilleryUnlock");
}

//==============================================================================
// africanLivestockUpgradeMonitor
//==============================================================================
rule africanLivestockUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }

   debugTechs("--- Running rule africanLivestockUpgradeMonitor ---");

   if (kbTechGetStatus(cTechSelectiveBreeding) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechSelectiveBreeding, cUnitTypedeLivestockMarket);
      return;
   }
   if (kbTechGetStatus(cTechDECowLoans) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDECowLoans, cUnitTypedeLivestockMarket);
      return;
   }
   if (kbTechGetStatus(cTechDETranshumance) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechDETranshumance, cUnitTypedeLivestockMarket);
      return;
   }
   debugTechs("We've gotten all technologies for the Livestock Market, disabling rule.");
   xsDisableRule("africanLivestockUpgradeMonitor");
}

//==============================================================================
// gunRunningUpgradeMonitor
//==============================================================================
rule gunRunningUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false || cvOkToTrainArtillery == false || btBiasArt == -1.0)
   {
      return;
   }
   debugTechs("--- Running rule gunRunningUpgradeMonitor ---");

   if (gDefensivelyOverrun == true)
   {
      debugTechs("We're defensively overrun, don't research Gun Running.");
      return;
   }

   if (kbTechGetStatus(cTechdeBigEmbassyGunRunning) == cTechStatusObtainable)
   {
      researchSimpleTech(cTechdeBigEmbassyGunRunning, cUnitTypeNativeEmbassy);
      return;
   }
   debugTechs("We've got Gun Running, disabling rule.");
   xsDisableRule("gunRunningUpgradeMonitor");
}

//==============================================================================
// sacredFieldUpgradeMonitor
//==============================================================================
rule sacredFieldUpgradeMonitor
inactive
minInterval 30
{
   if (cvOkToResearchEconomicUpgrades == false)
   {
      return;
   }
   debugTechs("--- Running rule sacredFieldUpgradeMonitor ---");

   if (kbTechGetStatus(cTechypLivestockHoliness) == cTechStatusObtainable)
   {
      researchSimpleTechByCondition(cTechypLivestockHoliness,
         []() -> bool { return (kbUnitCount(cMyID, cUnitTypeypSacredField, cUnitStateABQ) >= 1 &&
            kbUnitCount(cMyID, cUnitTypeHerdable, cUnitStateABQ) >= 5 && gDefensivelyOverrun == false); },
            cUnitTypeypSacredField);
      return;
   }
   debugTechs("We've got Ritual Bovine, disabling rule.");
   xsDisableRule("sacredFieldUpgradeMonitor");
}

//==============================================================================
// outlawUpgradeMonitor
//==============================================================================
rule outlawUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false || cvOkToTrainOutlawsAndMercenaries == false)
   {
      return;
   }

   debugTechs("--- Running rule outlawUpgradeMonitor ---");

   int techID = cTechDETavernFolkHeroes;
   if (civIsAsian() == true)
   {
      techID = cTechypMonasteryCompunction;
   }
   else if (civIsAfrican() == true)
   {
      techID = cTechDEImprovedOutlaws;
   }
   else if (cMyCiv == cCivDEAmericans || cMyCiv == cCivDEMexicans)
   {
      techID = cTechSaloonWildWest;
   }

   if (kbTechGetStatus(techID) == cTechStatusObtainable)
   {
      researchSimpleTech(techID);
      return;
   }
   if (cMyCiv != cCivDEAmericans && cMyCiv != cCivDEMexicans)
   {
      debugTechs("We've gotten our one and only Outlaw upgrade, disabling.");
      xsDisableRule("outlawUpgradeMonitor");
      return;
   }

   if (kbTechGetStatus(cTechDESaloonPeacemakers) == cTechStatusObtainable)
   {
      // Low prio upgrade.
      researchSimpleTech(cTechDESaloonPeacemakers, cUnitTypeSaloon, -1, 45);
      return;
   }

   if (kbGetAge() <= cAge3)
   {
      return;
   }

   if (kbTechGetStatus(cTechDESaloonBeverages) == cTechStatusObtainable)
   {
      // Low prio upgrade.
      researchSimpleTech(cTechDESaloonBeverages, cUnitTypeSaloon, -1, 45);
      return;
   }
   debugTechs("We've gotten all technologies for the Saloon, disabling rule.");
   xsDisableRule("outlawUpgradeMonitor");
}

//////////////////////
// Historical Maps support.
//////////////////////

//==============================================================================
// cityTowerUpgradeMonitor
//==============================================================================
rule cityTowerUpgradeMonitor
inactive
minInterval 60
{
   if (cvOkToResearchMilitaryUpgrades == false)
   {
      return;
   }

   debugTechs("--- Running rule cityTowerUpgradeMonitor ---");

   // Research once we have towers on every socket we owned.
   bool canDisableSelf = researchSimpleTechByCondition( cTechDESPCCannonTowers,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeSPCCityTower, cUnitStateABQ) >=
      kbUnitCount(cMyID, cUnitTypedeSPCSocketCityTower, cUnitStateAny)); },
      -1, getUnit(cUnitTypedeSPCCityTower));
   
   canDisableSelf &= researchSimpleTechByCondition(cTechDESPCTraceItalienne,
      []() -> bool { return (kbUnitCount(cMyID, cUnitTypedeSPCCityTower, cUnitStateABQ) >=
      kbUnitCount(cMyID, cUnitTypedeSPCSocketCityTower, cUnitStateAny)); },
      -1, getUnit(cUnitTypedeSPCCityTower));
   
   if (canDisableSelf == true)
   {
      xsDisableRule("cityTowerUpgradeMonitor");
   }
}