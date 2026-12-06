INCLUDE Irvine32.inc

; ============================================================
;  RACING CAR GAME  -  COAL Final Project
;  Student  : Shadab              Roll no. : 24i-3053
;  University: FAST NUCES Islamabad
;  Language : MASM, x86 (32 bit), Irvine32 library
;  Console  : 120 columns x 30 rows
; ============================================================
;
;  CONTROLS
;     A / D   steer left / right          W / S   faster / slower
;     P       pause the race              X       leave the race
;     M       sound and music on / off
;
;  WHAT THE GAME HAS
;     - poster-style intro, start screen, instructions, name screen,
;       difficulty screen (Easy / Normal / Hard), race screen, pause
;       screen, animated finish and a result screen
;     - 2 levels: Level 1 grass (wide track), Level 2 desert (narrow
;       track, opponents change lanes); 5 lanes, 5 cars, 3 laps
;     - coins, obstacles, speed boosters, fuel cans, car collisions,
;       penalties, lap bonus, finish bonus, race timer
;     - fuel system, mini-map, textured ground and scenery
;     - top-5 leaderboard saved in the file leaderboard.dat
;
;  AUDIO (optional: if a file is missing, that sound is simply silent)
;     Music (MP3, looped):  music_menu.mp3  (intro and menus)
;                           music_race.mp3  (during the race)
;     Effects (WAV):        sfx_coin  sfx_crash  sfx_boost  sfx_fuel  sfx_beep
;                           sfx_go    sfx_lap    sfx_win    sfx_lose
;     The files must be in the folder where the program runs (the same folder
;     as leaderboard.dat). Music uses the Windows MCI interface (mciSendString),
;     effects use PlaySound; both come from winmm.lib.
;
;  HOW THE PROGRAM IS ORGANISED
;     main                  start screen -> name -> difficulty -> level
;                           -> finish animation -> result -> (next level
;                           / race again / cancel)
;     RaceLoop              one pass = one frame (about 40 ms):
;                             ReadKey (never waits) -> UpdateWorld -> Delay
;     UpdateWorld           moves the cars, checks items / collisions,
;                           fuel, laps, then redraws only what changed
;     All cars, items and scenery live in arrays; the whole race is a
;     "world" measured in distance (1/8 of a screen row). Only the player
;     stays on screen row 25: everything else is drawn relative to it.
;     Everything that differs between levels or difficulties is a
;     variable (laneW, trackW, coinsPerLap, penalties ...), so the same
;     procedures run both levels.
;
;  PROCEDURES BY TOPIC
;     Screens        ShowIntro, DrawPoster, ShowStart, ShowInstructions,
;                    GetName, ShowDifficulty, ShowResult, PauseGame,
;                    ShowFinishAnimation
;     Race setup     StartRace, InitCars, ApplyDifficulty, LoadScenery,
;                    GenerateItems, AddItems, Countdown
;     Race loop      RaceLoop, UpdateWorld, MoveOpponents, LaneBlocked
;     Items/crashes  CheckItems, HandleHit, CheckCarCollisions, SubScore,
;                    HitBoundary, BurnFuel, SpeedUp, SpeedDown
;     Laps/ranking   ComputeLines, RecordFinishers, BuildRanking,
;                    FinishRace, UpdateTimer
;     Drawing        DrawTrack, DrawGround, DrawDividers, DrawItems,
;                    DrawAllCars, DrawCarAt, DrawLines, DrawHUD,
;                    DrawFuelBar, EraseCell, EraseOld... (redraw only
;                    the leftovers, so nothing blinks)
;     Mini-map       DrawMapFrame, UpdateMap, BuildMapPixels,
;                    RenderMapCell, RenderMapRect, GetPixelColor
;     Leaderboard    LoadLeaderboard, SaveLeaderboard, FindRank,
;                    AddToLeaderboard, DrawLeaderboard
;     Helpers        PrintRepeat, ClearBlack, CursorOn/Off, WriteTime,
;                    WriteDifficulty, ScaleValue, DrawGlyph, DrawMidGlyph
; ============================================================

includelib winmm.lib
mciSendStringA PROTO, lpstrCommand:PTR BYTE, lpstrReturnString:PTR BYTE, uReturnLength:DWORD, hwndCallback:DWORD
PlaySoundA     PROTO, pszSound:PTR BYTE, hmod:DWORD, fdwSound:DWORD
SND_ASYNC      = 1
SND_NODEFAULT  = 2
SND_FILENAME   = 20000h

PLAYER_ROW  = 25
MAP_BOX_L   = 2
MAP_BOX_R   = 29
MAP_BOX_T   = 1
MAP_BOX_B   = 15
MAPX        = 3
MAPY        = 2
MAPW        = 26
MAPH        = 13
MAP_N       = 68
INTRO_FRAMES = 70
CAR_W       = 38
CAR_H       = 12
CAR_X       = 22
CAR_Y       = 16
LB_COUNT    = 5
LB_REC      = 26
LB_SIZE     = LB_COUNT * LB_REC
NUM_CONF    = 40
NUM_CARS    = 5
TOTAL_LAPS  = 3
LAP_UNITS   = 2400
TOTAL_UNITS = TOTAL_LAPS * LAP_UNITS
FINISH_OFF  = 2
MAX_SPEED   = 8
MIN_SPEED   = 2
MAX_ITEMS   = 200
FUEL_MAX    = 3200
FUEL_SEG    = 320

ITEM_COIN   = 0
ITEM_OBST   = 1
ITEM_BOOST  = 2
ITEM_FUEL   = 3
ITEM_TREE   = 4
ITEM_BUSH   = 5
ITEM_TREE2  = 6

ATTR_GRASS  = black+(green*16)
ATTR_LEAF   = lightGreen+(green*16)
ATTR_LEAFY  = yellow+(green*16)
ATTR_DARK   = black+(green*16)
ATTR_TRUNK  = brown+(green*16)
ATTR_FLOWER = lightRed+(green*16)
ATTR_SAND   = black+(yellow*16)
ATTR_CACTUS = green+(yellow*16)
ATTR_ROCK   = gray+(yellow*16)
ATTR_ROCKHI = lightGray+(yellow*16)
ATTR_SHAD   = brown+(yellow*16)
SPR_W       = 5
SPR_H       = 4
SPR_CELLS   = SPR_W * SPR_H
BOOST_FRAMES = 75

.data

promptName  BYTE "Enter your name: ",0

hudPlayer   BYTE "Player: ",0
hudLevel    BYTE "LEVEL: ",0
hudLap      BYTE "LAP: ",0
hudOf       BYTE " / 3",0
hudSpeed    BYTE "SPEED: ",0
hudScore    BYTE "SCORE: ",0
hudTime     BYTE "TIME: ",0

instr0      BYTE "HOW TO PLAY",0
instr1      BYTE "A / D  :  steer left / right",0
instrWS     BYTE "W / S  :  speed up / slow down",0
instr2      BYTE "X      :  quit the race",0
instr3      BYTE "Touching the track edge, an obstacle or another car costs points and slows you down.",0
instrP      BYTE "P      :  pause the race",0
instr4      BYTE "Finish 3 laps ahead of the 4 opponents!",0
instr5      BYTE "Gold coin = +10     Red/white barrier = -10     Green arrow pad = speed booster",0
instrAny    BYTE "Press any key to go back...",0

level       BYTE 1
trackW      BYTE 41
trackL      BYTE 39
laneW       BYTE 8
laneInner   BYTE 7
carOff      BYTE 3
oppChange   BYTE 0
groundAttr  DWORD 0

playerName  BYTE 21 DUP(0)
score       DWORD 0
boundaryHits DWORD 0

laneOf      BYTE 2,0,1,3,4
carX          BYTE NUM_CARS DUP(0)
drawnX      BYTE NUM_CARS DUP(0)
cDist       SDWORD NUM_CARS DUP(0)
cSpeed      SDWORD 4,3,5,4,6
baseSpeed   SDWORD 4,3,5,4,6
newRow      SDWORD NUM_CARS DUP(25)
drawnRow    SDWORD NUM_CARS DUP(-100)
cColor      DWORD red+(gray*16), lightBlue+(gray*16), yellow+(gray*16), lightMagenta+(gray*16), lightCyan+(gray*16)

row         BYTE ?
scrollRow   SDWORD 0
newScroll   SDWORD 0
scrollChanged BYTE 0
changed     BYTE 0
hitFlag     BYTE 0
dirMove     SDWORD 0

lineNew     SDWORD 2 DUP(-100)
lineDrawn   SDWORD 2 DUP(-100)
lapIdx      DWORD 0
curLap      DWORD 1
raceOver    BYTE 0
speedTimer  DWORD 0
position    DWORD 1

scoreFile   BYTE "leaderboard.dat",0
leaderboard BYTE LB_SIZE DUP(0)
fileHandle  DWORD 0
defaultName BYTE "Player",0

soundOn     BYTE 1
musicScene  BYTE 0
crashCool   DWORD 0
mciOpenMenu BYTE 'open "music_menu.mp3" type mpegvideo alias bgm',0
mciOpenRace BYTE 'open "music_race.mp3" type mpegvideo alias bgm',0
mciPlayLoop BYTE "play bgm repeat",0
mciStopCmd  BYTE "stop bgm",0
mciCloseCmd BYTE "close bgm",0
mciPauseCmd BYTE "pause bgm",0
mciResumeCmd BYTE "resume bgm",0
sfxCoin     BYTE "sfx_coin.wav",0
sfxCrash    BYTE "sfx_crash.wav",0
sfxBoost    BYTE "sfx_boost.wav",0
sfxFuel     BYTE "sfx_fuel.wav",0
sfxBeep     BYTE "sfx_beep.wav",0
sfxGo       BYTE "sfx_go.wav",0
sfxLap      BYTE "sfx_lap.wav",0
sfxWin      BYTE "sfx_win.wav",0
sfxLose     BYTE "sfx_lose.wav",0
instrM      BYTE "M      :  sound and music on / off",0
lbI         DWORD 0
lbRow0      DWORD 17
lbPos       DWORD 0
resultChoice DWORD 0
lbTitle     BYTE "TOP 5 PLAYERS",0
lbEmpty     BYTE "---",0
resRank     BYTE "Leaderboard: ",0
resRankIn   BYTE "rank #",0
resRankNote BYTE "  (saved when you stop playing)",0
resRankOut  BYTE "not in the top 5 yet",0

raceStartMs DWORD 0
raceSec     DWORD 0
lastSec     DWORD 0

carCollisions DWORD 0
touching    BYTE NUM_CARS DUP(0)
finOrder    BYTE NUM_CARS DUP(0)
placed      BYTE NUM_CARS DUP(0)
finCount    DWORD 0

pauseTitle  BYTE "P A U S E D",0
pauseOpt1   BYTE "1. Resume   (or press P again)",0
pauseOpt2   BYTE "2. Quit to Start screen",0

resTitle    BYTE "R E S U L T",0
resPlayer   BYTE "Player: ",0
resLevel    BYTE "     Level completed: ",0
resDiff     BYTE "     Difficulty: ",0
resPos      BYTE "Final position: ",0
resOf       BYTE " of 5",0
resTime     BYTE "     Race time: ",0
resOrder    BYTE "Finishing order:",0
resYou      BYTE "  (you)",0
resScore    BYTE "Score: ",0
resBonus    BYTE "     Finish bonus: +",0
resCoins    BYTE "Coins collected: ",0
resColl     BYTE "Car collisions: ",0
resBound    BYTE "     Boundary hits: ",0
resObst     BYTE "     Obstacle hits: ",0
resPen      BYTE "Total penalties: ",0
resOpt1     BYTE "1.  Next Level",0
resOpt2     BYTE "2.  Race Again",0
resOpt3     BYTE "3.  Cancel (back to Start screen)",0

opp1        BYTE "Opponent 1",0
opp2        BYTE "Opponent 2",0
opp3        BYTE "Opponent 3",0
opp4        BYTE "Opponent 4",0
ord1        BYTE "1st",0
ord2        BYTE "2nd",0
ord3        BYTE "3rd",0
ord4        BYTE "4th",0
ord5        BYTE "5th",0
carNames    DWORD OFFSET playerName, OFFSET opp1, OFFSET opp2, OFFSET opp3, OFFSET opp4
ordTable    DWORD OFFSET ord1, OFFSET ord2, OFFSET ord3, OFFSET ord4, OFFSET ord5
srI         DWORD 0

decW        BYTE 5,4,5
decH        BYTE 4,2,4
decChar     BYTE 60 DUP(0)
decAttr     BYTE 60 DUP(ATTR_GRASS)

sc1W        BYTE 5,4,5
sc1H        BYTE 4,2,4
sc1Char     BYTE 0,220,219,220,0,    220,178,177,178,220,   223,177,178,177,223,   0,176,219,176,0
            BYTE 0,220,220,0,0,      220,178,'*',220,0,     0,0,0,0,0,            0,0,0,0,0
            BYTE 0,0,220,0,0,        0,220,177,220,0,       220,177,177,177,220,  0,0,219,0,0
sc1Attr     BYTE ATTR_GRASS,ATTR_LEAF,ATTR_LEAF,ATTR_LEAF,ATTR_GRASS
            BYTE ATTR_LEAF,ATTR_LEAF,ATTR_LEAFY,ATTR_LEAF,ATTR_LEAF
            BYTE ATTR_LEAF,ATTR_LEAF,ATTR_LEAF,ATTR_LEAF,ATTR_LEAF
            BYTE ATTR_GRASS,ATTR_DARK,ATTR_TRUNK,ATTR_DARK,ATTR_GRASS
            BYTE ATTR_GRASS,ATTR_LEAF,ATTR_LEAF,ATTR_GRASS,ATTR_GRASS
            BYTE ATTR_LEAF,ATTR_LEAF,ATTR_FLOWER,ATTR_LEAF,ATTR_GRASS
            BYTE ATTR_GRASS,ATTR_GRASS,ATTR_GRASS,ATTR_GRASS,ATTR_GRASS
            BYTE ATTR_GRASS,ATTR_GRASS,ATTR_GRASS,ATTR_GRASS,ATTR_GRASS
            BYTE ATTR_GRASS,ATTR_GRASS,ATTR_DARK,ATTR_GRASS,ATTR_GRASS
            BYTE ATTR_GRASS,ATTR_DARK,ATTR_DARK,ATTR_DARK,ATTR_GRASS
            BYTE ATTR_DARK,ATTR_DARK,ATTR_DARK,ATTR_DARK,ATTR_DARK
            BYTE ATTR_GRASS,ATTR_GRASS,ATTR_TRUNK,ATTR_GRASS,ATTR_GRASS

sc2W        BYTE 5,4,5
sc2H        BYTE 4,2,3
sc2Char     BYTE 0,0,220,0,220,      220,0,219,219,219,     219,219,219,0,0,      0,0,219,223,0
            BYTE 0,220,220,0,0,      220,219,219,176,0,     0,0,0,0,0,            0,0,0,0,0
            BYTE 0,220,219,220,0,    220,219,178,219,220,   0,223,223,223,0,      0,0,0,0,0
sc2Attr     BYTE ATTR_SAND,ATTR_SAND,ATTR_CACTUS,ATTR_SAND,ATTR_CACTUS
            BYTE ATTR_CACTUS,ATTR_SAND,ATTR_CACTUS,ATTR_CACTUS,ATTR_CACTUS
            BYTE ATTR_CACTUS,ATTR_CACTUS,ATTR_CACTUS,ATTR_SAND,ATTR_SAND
            BYTE ATTR_SAND,ATTR_SAND,ATTR_CACTUS,ATTR_SHAD,ATTR_SAND
            BYTE ATTR_SAND,ATTR_ROCKHI,ATTR_ROCK,ATTR_SAND,ATTR_SAND
            BYTE ATTR_ROCK,ATTR_ROCK,ATTR_ROCK,ATTR_SHAD,ATTR_SAND
            BYTE ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND
            BYTE ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND
            BYTE ATTR_SAND,ATTR_ROCKHI,ATTR_ROCKHI,ATTR_ROCK,ATTR_SAND
            BYTE ATTR_ROCK,ATTR_ROCK,ATTR_ROCK,ATTR_ROCK,ATTR_ROCK
            BYTE ATTR_SAND,ATTR_SHAD,ATTR_SHAD,ATTR_SHAD,ATTR_SAND
            BYTE ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND,ATTR_SAND

mapPts      BYTE 12,22,13,22,14,22,15,22,16,22,17,22,18,22,19,22
            BYTE 20,22,21,21,21,20,22,20,23,19,23,18,23,17,23,16
            BYTE 23,15,23,14,22,13,21,12,20,11,19,11,18,10,18,9
            BYTE 19,8,20,7,20,6,19,5,18,4,17,4,16,3,15,3
            BYTE 14,3,13,3,12,3,11,3,10,4,9,4,8,5,7,5
            BYTE 7,6,6,7,6,8,6,9,7,9,8,10,9,10,10,11
            BYTE 9,12,8,12,7,13,6,13,5,14,5,15,4,15,4,16
            BYTE 3,17,3,18,3,19,3,20,4,21,5,21,6,22,7,22
            BYTE 8,22,9,22,10,22,11,22
mapPix      BYTE 676 DUP(0)
mapBgCol    BYTE 2
mapNew      SDWORD NUM_CARS DUP(0)
mapDrawn    SDWORD NUM_CARS DUP(-1)
dotX        SDWORD NUM_CARS DUP(0)
dotY        SDWORD NUM_CARS DUP(0)
oldDX       SDWORD NUM_CARS DUP(0)
oldDY       SDWORD NUM_CARS DUP(0)
mapDirty    BYTE 0
mapRow      BYTE 0
mapTitle    BYTE " TRACK MAP ",0
mapCx       DWORD 0
mapCr       DWORD 0
mapGX       DWORD 0
mapGY       DWORD 0
mapUp       BYTE 0
mapLow      BYTE 0
mrX0        DWORD 0
mrY0        DWORD 0
mrX1        DWORD 0
mrY1        DWORD 0
rdI         DWORD 0
rdX         DWORD 0
rdY         DWORD 0
bpX         DWORD 0
bpY         DWORD 0
bpDx        DWORD 0
bpDy        DWORD 0

texAttr     DWORD 0
texC1       BYTE ','
texC2       BYTE '"'
texC3       BYTE '.'
groundBuf   BYTE 125 DUP(0)
groundRow   BYTE 0
needGo      DWORD 0
scSlot      DWORD 0
scIdx       DWORD 0
scC         DWORD 0
carBody     DWORD 0

fuel        SDWORD FUEL_MAX
lastFuelSeg DWORD 10
fuelCollected DWORD 0
fuelPerCan  DWORD 800
fuelCansPerLap DWORD 6
fuelColor   DWORD 0
hudFuel     BYTE "FUEL ",0
hudLow      BYTE "  LOW FUEL!  ",0
hudBlank    BYTE "             ",0
resFuel     BYTE "     Fuel cans: ",0
instrFuel   BYTE "Red F can = fuel for your tank (the faster you drive, the faster it burns)",0
srCar       DWORD 0

coinsPerLap DWORD 8
obstPerLap  DWORD 3
boostPerLap DWORD 2

difficulty  BYTE 2
penEdge     DWORD 5
penObst     DWORD 10
penCar      DWORD 15
slowFrames  SDWORD 50
coinPoints  DWORD 10
laneMin     DWORD 60
laneRange   DWORD 100

coinPct     DWORD 125,100,75
obstPct     DWORD 67,100,150
fuelCanPct  DWORD 120,100,65
fuelAmtPct  DWORD 115,100,80
penEdgeTab  DWORD 3,5,8
penObstTab  DWORD 5,10,15
penCarTab   DWORD 10,15,20
slowTab     DWORD 38,50,75
coinPtsTab  DWORD 10,10,15
laneMinTab  DWORD 120,60,30
laneRangeTab DWORD 150,100,60
speedTables SDWORD 4,2,3,2,4
            SDWORD 4,3,5,4,6
            SDWORD 4,5,6,5,7

diffTitle   BYTE "CHOOSE DIFFICULTY",0
diffOpt1    BYTE "1.  EASY",0
diffOpt2    BYTE "2.  NORMAL",0
diffOpt3    BYTE "3.  HARD",0
diffDesc1   BYTE "Slower opponents, fewer obstacles, more coins and fuel, small penalties",0
diffDesc2   BYTE "The standard game",0
diffDesc3   BYTE "Fast opponents, more obstacles, fewer coins and fuel, big penalties, coins worth 15",0
diffAsk     BYTE "Press 1, 2 or 3",0

tagStr      BYTE "C A R   G A M E",0
creditStr   BYTE "Made by Shadab   |   24i-3053   |   FAST NUCES Islamabad",0
skipStr     BYTE "Press any key to continue",0
introFrame  DWORD 0

carArt      BYTE 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            BYTE 0,0,0,0,0,0,0,0,0,0,0,12,12,12,12,12,12,12,12,12,12,12,12,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            BYTE 12,12,12,12,12,12,12,0,0,0,12,12,12,8,7,8,8,12,8,8,8,8,12,12,12,0,0,0,0,0,0,0,0,0,0,0,0,0
            BYTE 4,4,4,4,4,4,4,0,0,12,12,8,8,8,8,8,8,12,8,8,8,8,8,8,8,8,12,0,0,0,0,0,0,0,0,0,0,0
            BYTE 0,0,4,4,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,0,0,0,0,0,0,0
            BYTE 4,0,12,12,12,12,0,8,8,8,0,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,12,0,8,8,8,0,12,12,12,12,0,15
            BYTE 4,12,12,12,12,0,8,8,8,8,8,0,12,12,12,12,12,12,12,12,12,12,12,12,12,12,0,8,8,8,8,8,0,12,12,12,15,15
            BYTE 4,4,4,4,15,8,8,7,7,7,8,8,15,15,15,15,15,15,15,15,15,15,15,15,15,15,8,8,7,7,7,8,8,15,15,4,4,0
            BYTE 4,4,4,4,4,8,8,7,15,7,8,8,4,4,4,4,4,4,4,4,4,4,4,4,4,4,8,8,7,15,7,8,8,4,4,4,4,4
            BYTE 0,4,4,4,4,8,8,7,7,7,8,8,4,4,4,4,4,4,4,4,4,4,4,4,4,4,8,8,7,7,7,8,8,4,4,4,4,0
            BYTE 0,0,0,0,0,0,8,8,8,8,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,8,8,8,8,0,0,0,0,0,0
            BYTE 0,0,0,0,0,0,0,8,8,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,8,8,0,0,0,0,0,0,0
posterHl    SDWORD -1
posterNew   SDWORD -1
posterK     DWORD 0
tlK         DWORD 0
tlCol       DWORD 0
tlOff       DWORD 0
dmPtr       DWORD 0
dmLeft      DWORD 0
dmTop       DWORD 0
dmR         DWORD 0
dmX         DWORD 0
dmPc        DWORD 0
dmUp        DWORD 0
dmLo        DWORD 0
caR         DWORD 0
caC         DWORD 0
caColor     DWORD 0
caRun       DWORD 0

menuRow     BYTE 0
menuBadge1  BYTE " 1 ",0
menuBadge2  BYTE " 2 ",0
menuBadge3  BYTE " 3 ",0
menuLbl1    BYTE "START RACE",0
menuLbl2    BYTE "HOW TO PLAY",0
menuLbl3    BYTE "QUIT",0
hintStr     BYTE "Press  1,  2  or  3  to choose          M = sound on / off",0
diffName1   BYTE "EASY  ",0
diffName2   BYTE "NORMAL",0
diffName3   BYTE "HARD  ",0

glyph3      BYTE 7,1,7,1,7
glyph2      BYTE 7,1,7,4,7
glyph1      BYTE 2,6,2,2,7
glyphG      BYTE 7,4,5,5,7
glyphO      BYTE 7,5,5,5,7
glyphEx     BYTE 2,2,2,0,2
glyphR      BYTE 7,5,7,6,5
glyphA      BYTE 7,5,7,5,5
glyphC      BYTE 7,4,4,4,7
glyphI      BYTE 7,2,2,2,7
glyphN      BYTE 5,7,7,5,5
titleGlyphs DWORD OFFSET glyphR, OFFSET glyphA, OFFSET glyphC, OFFSET glyphI, OFFSET glyphN, OFFSET glyphG
titleColors BYTE lightRed,yellow,lightGreen,lightCyan,lightMagenta,white
ttTop       BYTE 0
ttCount     DWORD 0
ttRot       DWORD 0
ttK         DWORD 0
glyphLeft   BYTE 0
blkX        BYTE 0
blkW        DWORD 0

cfX         BYTE NUM_CONF DUP(0)
cfY         BYTE NUM_CONF DUP(0)
cfC         BYTE NUM_CONF DUP(0)
cfCh        BYTE NUM_CONF DUP(0)
confColors  BYTE lightRed,yellow,lightGreen,lightCyan,lightMagenta,white
confChars   BYTE '*','+','o','#'
flashTab    BYTE yellow,white,lightRed,lightCyan
bandRows    BYTE 0,1,27,28
bandCount   DWORD 4
animFrame   DWORD 0
bandShift   DWORD 0
finWinTxt   BYTE "*** YOU WIN! ***",0
finDoneTxt  BYTE "RACE COMPLETE!",0
finWinner   BYTE "Winner: ",0
finPress    BYTE "Press any key to see your results",0

cSlow       SDWORD NUM_CARS DUP(0)
cBoost      SDWORD NUM_CARS DUP(0)

iType       BYTE MAX_ITEMS DUP(0)
iX          BYTE MAX_ITEMS DUP(0)
iDist       SDWORD MAX_ITEMS DUP(0)
iActive     BYTE MAX_ITEMS DUP(0)
iHit        BYTE MAX_ITEMS DUP(0)
iDrawn      SDWORD MAX_ITEMS DUP(-100)
numItems    DWORD 0

coinsCollected DWORD 0
obstacleHits   DWORD 0
lapsPaid       DWORD 0
finishBonus    DWORD 200,150,100,50,0
bonusVal       DWORD 0

itemChanged BYTE 0

tgtX        BYTE NUM_CARS DUP(0)
laneTimer   SDWORD NUM_CARS DUP(0)
frameTick   DWORD 0

carOldX     BYTE NUM_CARS DUP(0)
carOldRow   SDWORD NUM_CARS DUP(-100)
lineOld     SDWORD 2 DUP(-100)
iOld        SDWORD MAX_ITEMS DUP(-100)

cursorSize    DWORD 1
cursorVisible DWORD 0
ckCar       DWORD 0
genType     BYTE 0
genCount    DWORD 0
lapNo       DWORD 0

.code

main PROC
    call Randomize
    call LoadLeaderboard
    call ShowIntro

menuLoop:
    call ShowStart
    cmp al,'1'
    je doStart
    cmp al,'2'
    je doInstr
    cmp al,'3'
    je quitGame
    jmp menuLoop

doStart:
    call GetName
    call ShowDifficulty
    mov score,0
    mov level,1
playLevel:
    call StartRace
    cmp al,1
    je levelDone
    cmp level,1
    jbe menuLoop
    call AddToLeaderboard
    jmp menuLoop
levelDone:
    call ShowFinishAnimation
    call ShowResult
    cmp al,1
    je nextLevel
    movzx eax,al
    mov resultChoice,eax
    call AddToLeaderboard
    cmp resultChoice,2
    je raceAgain
    jmp menuLoop
nextLevel:
    inc level
    jmp playLevel
raceAgain:
    mov score,0
    mov level,1
    jmp playLevel

doInstr:
    call ShowInstructions
    jmp menuLoop

quitGame:
    call ClearBlack
    exit
main ENDP

ClearBlack PROC
    mov eax,white+(black*16)
    call SetTextColor
    call Clrscr
    ret
ClearBlack ENDP

; Print the character in AL, ECX times
PrintRepeat PROC
    cmp ecx,0
    je prDone
prAgain:
    push ecx
    call WriteChar
    pop ecx
    loop prAgain
prDone:
    ret
PrintRepeat ENDP

; Start screen: title, framed menu, top-5 table. A checkered flag waves at
ShowStart PROC
    call CursorOff
    call MusicMenu
    call ClearBlack
    mov bandCount,2
    mov animFrame,0
    call DrawBands

    mov ttTop,4
    mov ttCount,6
    mov ttRot,0
    call DrawTitle

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,52
    mov dh,10
    call Gotoxy
    mov edx,OFFSET tagStr
    call WriteString

    mov eax,lightCyan+(black*16)
    call SetTextColor
    mov dl,42
    mov dh,12
    call Gotoxy
    mov al,201
    call WriteChar
    mov al,205
    mov ecx,34
    call PrintRepeat
    mov al,187
    call WriteChar
    mov menuRow,13
ssBoxRow:
    mov dl,42
    mov dh,menuRow
    call Gotoxy
    mov al,186
    call WriteChar
    mov al,' '
    mov ecx,34
    call PrintRepeat
    mov al,186
    call WriteChar
    inc menuRow
    cmp menuRow,16
    jb ssBoxRow
    mov dl,42
    mov dh,16
    call Gotoxy
    mov al,200
    call WriteChar
    mov al,205
    mov ecx,34
    call PrintRepeat
    mov al,188
    call WriteChar

    mov eax,black+(lightGreen*16)
    call SetTextColor
    mov dl,46
    mov dh,13
    call Gotoxy
    mov edx,OFFSET menuBadge1
    call WriteString
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,50
    mov dh,13
    call Gotoxy
    mov edx,OFFSET menuLbl1
    call WriteString

    mov eax,black+(yellow*16)
    call SetTextColor
    mov dl,46
    mov dh,14
    call Gotoxy
    mov edx,OFFSET menuBadge2
    call WriteString
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,50
    mov dh,14
    call Gotoxy
    mov edx,OFFSET menuLbl2
    call WriteString

    mov eax,black+(lightRed*16)
    call SetTextColor
    mov dl,46
    mov dh,15
    call Gotoxy
    mov edx,OFFSET menuBadge3
    call WriteString
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,50
    mov dh,15
    call Gotoxy
    mov edx,OFFSET menuLbl3
    call WriteString

    mov lbRow0,19
    call DrawLeaderboard

    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,33
    mov dh,28
    call Gotoxy
    mov edx,OFFSET creditStr
    call WriteString

ssLoop:
    mov eax,animFrame
    xor edx,edx
    mov ecx,3
    div ecx
    cmp edx,0
    jne ssNoBand
    call DrawBands
ssNoBand:
    mov eax,animFrame
    xor edx,edx
    mov ecx,8
    div ecx
    cmp edx,0
    jne ssNoBlink
    test al,1
    jz ssHintOn
    mov eax,gray+(black*16)
    jmp ssHintDraw
ssHintOn:
    mov eax,white+(black*16)
ssHintDraw:
    call SetTextColor
    mov dl,32
    mov dh,26
    call Gotoxy
    mov edx,OFFSET hintStr
    call WriteString
ssNoBlink:
    mov eax,60
    call Delay
    call ReadKey
    jz ssNoKey
    cmp al,'m'
    je ssSound
    cmp al,'M'
    jne ssNotM
ssSound:
    call ToggleSound
    jmp ssNoKey
ssNotM:
    cmp al,'1'
    jb ssNoKey
    cmp al,'3'
    ja ssNoKey
    ret
ssNoKey:
    inc animFrame
    jmp ssLoop
ShowStart ENDP

; The "How to play" screen (keys, penalties, what the items mean).
ShowInstructions PROC
    call ClearBlack

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,50
    mov dh,5
    call Gotoxy
    mov edx,OFFSET instr0
    call WriteString

    mov eax,white+(black*16)
    call SetTextColor
    mov dl,35
    mov dh,8
    call Gotoxy
    mov edx,OFFSET instr1
    call WriteString

    mov dl,35
    mov dh,9
    call Gotoxy
    mov edx,OFFSET instrWS
    call WriteString

    mov dl,35
    mov dh,10
    call Gotoxy
    mov edx,OFFSET instrP
    call WriteString

    mov dl,35
    mov dh,12
    call Gotoxy
    mov edx,OFFSET instrM
    call WriteString

    mov dl,35
    mov dh,11
    call Gotoxy
    mov edx,OFFSET instr2
    call WriteString

    mov dl,35
    mov dh,13
    call Gotoxy
    mov edx,OFFSET instr3
    call WriteString

    mov dl,35
    mov dh,15
    call Gotoxy
    mov edx,OFFSET instr4
    call WriteString

    mov dl,35
    mov dh,17
    call Gotoxy
    mov edx,OFFSET instr5
    call WriteString

    mov dl,35
    mov dh,18
    call Gotoxy
    mov edx,OFFSET instrFuel
    call WriteString

    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,35
    mov dh,20
    call Gotoxy
    mov edx,OFFSET instrAny
    call WriteString

    call ReadChar
    ret
ShowInstructions ENDP

; Ask for the player's name (up to 20 characters; if nothing is typed the name is "Player").
GetName PROC
    call CursorOn
    call ClearBlack
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,40
    mov dh,12
    call Gotoxy
    mov edx,OFFSET promptName
    call WriteString

    mov edx,OFFSET playerName
    mov ecx,20
    call ReadString
    cmp eax,0
    jne nameOk
    INVOKE Str_copy,ADDR defaultName,ADDR playerName
nameOk:
    ret
GetName ENDP

; Race setup
StartRace PROC
    call CursorOff
    mov boundaryHits,0

    cmp level,1
    ja level2Settings

    mov trackW,41
    mov trackL,39
    mov laneW,8
    mov laneInner,7
    mov oppChange,0
    mov coinsPerLap,8
    mov obstPerLap,3
    mov boostPerLap,2
    mov fuelCansPerLap,6
    mov fuelPerCan,800
    mov groundAttr,black+(green*16)
    mov mapBgCol,green
    mov texAttr,lightGreen+(green*16)
    mov texC1,','
    mov texC2,'"'
    mov texC3,'.'
    jmp settingsDone

level2Settings:
    mov trackW,31
    mov trackL,44
    mov laneW,6
    mov laneInner,5
    mov oppChange,1
    mov coinsPerLap,14
    mov obstPerLap,6
    mov boostPerLap,2
    mov fuelCansPerLap,5
    mov fuelPerCan,700
    mov groundAttr,black+(yellow*16)
    mov mapBgCol,yellow
    mov texAttr,brown+(yellow*16)
    mov texC1,'.'
    mov texC2,':'
    mov texC3,'~'

settingsDone:
    call ApplyDifficulty
    call LoadScenery
    mov al,laneW
    sub al,4
    shr al,1
    inc al
    mov carOff,al

    call InitCars
    call DrawTrack
    call DrawHUD
    call ComputeLines
    call DrawLines
    call DrawItems
    call DrawAllCars
    call Countdown
    call GetMseconds
    mov raceStartMs,eax
    call MusicRace
    call RaceLoop
    ret
StartRace ENDP

; Put the five cars side by side on the starting line, one per lane
InitCars PROC
    mov scrollRow,0
    mov esi,0
initLoop:
    movzx eax,laneOf[esi]
    movzx edx,laneW
    imul eax,edx
    add al,trackL
    add al,carOff
    mov carX[esi],al
    mov drawnX[esi],al
    mov tgtX[esi],al
    mov cDist[esi*4],0
    mov newRow[esi*4],PLAYER_ROW
    mov drawnRow[esi*4],-100
    mov eax,baseSpeed[esi*4]
    mov cSpeed[esi*4],eax
    mov cSlow[esi*4],0
    mov cBoost[esi*4],0
    mov eax,100
    call RandomRange
    add eax,40
    mov laneTimer[esi*4],eax
    mov mapNew[esi*4],0
    mov mapDrawn[esi*4],-1
    mov touching[esi],0
    mov placed[esi],0
    mov finOrder[esi],0
    inc esi
    cmp esi,NUM_CARS
    jb initLoop

    mov curLap,1
    mov raceOver,0
    mov speedTimer,0
    mov lineDrawn[0],-100
    mov lineDrawn[4],-100
    mov coinsCollected,0
    mov obstacleHits,0
    mov lapsPaid,0
    mov carCollisions,0
    mov finCount,0
    mov frameTick,0
    mov raceSec,0
    mov lastSec,0
    mov fuel,FUEL_MAX
    mov lastFuelSeg,10
    mov fuelCollected,0
    call GenerateItems
    ret
InitCars ENDP

; Grass on both sides, grey road with 5 lanes (rows 1..28)
DrawTrack PROC
    call ClearBlack
    mov row,1

trackRow:
    mov dl,0
    mov dh,row
    call Gotoxy

    mov eax,groundAttr
    call SetTextColor
    mov al,' '
    movzx ecx,trackL
    call PrintRepeat

    mov dh,row
    call WriteBorderCell

    mov ebx,5
laneLoop:
    mov eax,black+(gray*16)
    call SetTextColor
    mov al,' '
    movzx ecx,laneInner
    call PrintRepeat

    mov eax,white+(gray*16)
    call SetTextColor
    cmp ebx,1
    je solidEdge
    movzx edx,row
    add edx,scrollRow
    test dl,1
    jz dashOn
    mov al,' '
    jmp putDivider
dashOn:
    mov al,179
    jmp putDivider
solidEdge:
    mov dh,row
    call WriteBorderCell
    jmp dividerDone
putDivider:
    call WriteChar
dividerDone:
    dec ebx
    jnz laneLoop

    mov eax,groundAttr
    call SetTextColor
    mov ecx,120
    movzx ebx,trackL
    sub ecx,ebx
    movzx ebx,trackW
    sub ecx,ebx
    mov al,' '
    call PrintRepeat

    inc row
    cmp row,29
    jb trackRow
    call DrawGround
    call DrawMapFrame
    ret
DrawTrack ENDP

; Redraw only the 4 dotted divider columns (used when the lines scroll)
DrawDividers PROC
    mov dh,1
divRow:
    mov eax,white+(gray*16)
    call SetTextColor
    mov dl,trackL
    mov esi,1
divCol:
    add dl,laneW
    call Gotoxy
    mov eax,scrollRow
    movzx ebx,dh
    add eax,ebx
    test al,1
    jnz divGap
    mov al,179
    jmp divPut
divGap:
    mov al,' '
divPut:
    call WriteChar
    inc esi
    cmp esi,5
    jb divCol

    mov dl,trackL
    call Gotoxy
    call WriteBorderCell
    mov dl,trackL
    add dl,trackW
    dec dl
    call Gotoxy
    call WriteBorderCell

    inc dh
    cmp dh,29
    jb divRow
    ret
DrawDividers ENDP

; One kerb cell: DH = row, the cursor is already on the cell.
WriteBorderCell PROC
    movzx eax,dh
    add eax,scrollRow
    test al,1
    jnz wbWhite
    mov eax,lightRed+(gray*16)
    jmp wbPut
wbWhite:
    mov eax,white+(gray*16)
wbPut:
    call SetTextColor
    mov al,219
    call WriteChar
    ret
WriteBorderCell ENDP

; Top bar: player name, level, lap, score
DrawHUD PROC
    mov eax,white+(black*16)
    call SetTextColor

    mov dl,2
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudPlayer
    call WriteString
    mov edx,OFFSET playerName
    call WriteString

    mov dl,40
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudLevel
    call WriteString
    movzx eax,level
    call WriteDec
    mov dl,50
    mov dh,0
    call Gotoxy
    call WriteDifficulty

    mov dl,60
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudLap
    call WriteString
    mov eax,curLap
    call WriteDec
    mov edx,OFFSET hudOf
    call WriteString

    mov dl,73
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudTime
    call WriteString
    call WriteTime

    mov dl,85
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudScore
    call WriteString
    mov eax,score
    call WriteDec
    mov al,' '
    mov ecx,3
    call PrintRepeat

    mov dl,102
    mov dh,0
    call Gotoxy
    mov edx,OFFSET hudSpeed
    call WriteString
    mov eax,cSpeed[0]
    call WriteDec
    mov al,' '
    mov ecx,3
    call PrintRepeat

    call DrawFuelBar
    ret
DrawHUD ENDP

; The car sprite: still 3 columns x 2 rows (so collisions, lanes and
DrawCarAt PROC
    and eax,0Fh
    mov carBody,eax
    push edx

    mov eax,carBody
    shl eax,4
    call SetTextColor
    call Gotoxy
    mov al,223
    call WriteChar

    mov eax,carBody
    add eax,3*16
    call SetTextColor
    mov al,223
    call WriteChar

    mov eax,carBody
    shl eax,4
    call SetTextColor
    mov al,223
    call WriteChar

    pop edx
    inc dh
    call Gotoxy

    mov eax,carBody
    call SetTextColor
    mov al,223
    call WriteChar

    mov eax,carBody
    shl eax,4
    add eax,15
    call SetTextColor
    mov al,223
    call WriteChar

    mov eax,carBody
    call SetTextColor
    mov al,223
    call WriteChar
    ret
DrawCarAt ENDP

; Repaint one cell (DL = x, DH = y) exactly as the track looks there
EraseCell PROC
    push edx
    call Gotoxy
    cmp dl,trackL
    jb groundCell
    mov al,dl
    sub al,trackL
    mov bl,trackW
    dec bl
    cmp al,bl
    ja groundCell
    je solidCell
    cmp al,0
    je solidCell
    movzx ax,al
    mov bl,laneW
    div bl
    test ah,ah
    jnz roadCell
    movzx ebx,dh
    add ebx,scrollRow
    test bl,1
    jnz roadCell
    mov eax,white+(gray*16)
    call SetTextColor
    mov al,179
    call WriteChar
    pop edx
    ret
solidCell:
    call WriteBorderCell
    pop edx
    ret
roadCell:
    mov eax,black+(gray*16)
    call SetTextColor
    mov al,' '
    call WriteChar
    pop edx
    ret
groundCell:
    push edi
    movzx edi,dl
    call GroundChar
    pop edi
    push eax
    mov eax,texAttr
    call SetTextColor
    pop eax
    call WriteChar
    pop edx
    ret
EraseCell ENDP

; Draw every car at its new position and remember where it is drawn
DrawAllCars PROC
    mov esi,0
daLoop:
    mov eax,newRow[esi*4]
    mov drawnRow[esi*4],eax
    mov bl,carX[esi]
    mov drawnX[esi],bl
    cmp eax,1
    jl daSkip
    cmp eax,27
    jg daSkip
    mov dh,al
    mov dl,bl
    mov eax,cColor[esi*4]
    call DrawCarAt
daSkip:
    inc esi
    cmp esi,NUM_CARS
    jb daLoop
    ret
DrawAllCars ENDP

; Items (coins, obstacles, boosters)
GenerateItems PROC
    mov numItems,0
    mov lapNo,0
genLapLoop:
    mov genType,0
    mov eax,coinsPerLap
    mov genCount,eax
    call AddItems

    mov genType,1
    mov eax,obstPerLap
    mov genCount,eax
    call AddItems

    mov genType,2
    mov eax,boostPerLap
    mov genCount,eax
    call AddItems

    mov genType,ITEM_FUEL
    mov eax,fuelCansPerLap
    mov genCount,eax
    call AddItems

    mov genType,ITEM_TREE
    mov genCount,14
    call AddItems
    mov genType,ITEM_TREE2
    mov genCount,10
    call AddItems
    mov genType,ITEM_BUSH
    mov genCount,12
    call AddItems

    inc lapNo
    cmp lapNo,TOTAL_LAPS
    jb genLapLoop
    ret
GenerateItems ENDP

; Adds genCount items of type genType somewhere inside lap lapNo
AddItems PROC
    mov ecx,genCount
    cmp ecx,0
    je aiDone
aiLoop:
    push ecx
    mov esi,numItems
    cmp esi,MAX_ITEMS
    jb aiRoom
    pop ecx
    ret
aiRoom:
    mov al,genType
    mov iType[esi],al
    mov iActive[esi],1
    mov iHit[esi],0
    mov iDrawn[esi*4],-100

    cmp genType,ITEM_TREE
    jae aiDecDist
    mov eax,250
    call RandomRange
    add eax,40
    jmp aiDistDone
aiDecDist:
    mov eax,300
    call RandomRange
aiDistDone:
    shl eax,3
    mov edx,lapNo
    imul edx,edx,LAP_UNITS
    add eax,edx
    mov iDist[esi*4],eax

    cmp genType,ITEM_TREE
    jae aiDecor

    mov eax,5
    call RandomRange
    movzx edx,laneW
    imul eax,edx
    mov ebx,eax
    cmp genType,1
    je aiObst
    movzx eax,laneInner
    jmp aiOff
aiObst:
    movzx eax,laneInner
    sub eax,2
aiOff:
    call RandomRange
    inc eax
    add eax,ebx
    add al,trackL
    jmp aiStoreX

aiDecor:
    mov eax,2
    call RandomRange
    cmp eax,0
    jne aiRightSide
    movzx eax,trackL
    sub eax,6
    call RandomRange
    inc eax
    jmp aiStoreX
aiRightSide:
    mov ebx,115
    movzx edx,trackL
    sub ebx,edx
    movzx edx,trackW
    sub ebx,edx
    sub ebx,2
    mov eax,ebx
    call RandomRange
    movzx edx,trackL
    add eax,edx
    movzx edx,trackW
    add eax,edx
    add eax,2
aiStoreX:
    mov iX[esi],al
    inc numItems
    pop ecx
    dec ecx
    jnz aiLoop
aiDone:
    ret
AddItems ENDP

; Draw every coin, obstacle, booster and fuel can that is on the screen (scenery is drawn by DrawGr...
DrawItems PROC
    mov esi,0
diLoop:
    cmp esi,numItems
    jae diDone
    cmp iType[esi],ITEM_TREE
    jae diNext
    mov iDrawn[esi*4],-100
    cmp iActive[esi],0
    je diNext

    mov eax,iDist[esi*4]
    sar eax,3
    sub eax,scrollRow
    neg eax
    add eax,PLAYER_ROW
    cmp eax,1
    jl diNext
    cmp eax,28
    jg diNext
    mov iDrawn[esi*4],eax
    mov dh,al
    mov dl,iX[esi]

    cmp iType[esi],ITEM_COIN
    je diCoin
    cmp iType[esi],ITEM_OBST
    je diObstacle
    cmp iType[esi],ITEM_FUEL
    je diFuel

    mov eax,white+(lightGreen*16)
    call SetTextColor
    call Gotoxy
    mov al,'^'
    call WriteChar
    jmp diNext
diCoin:
    mov eax,yellow+(brown*16)
    call SetTextColor
    call Gotoxy
    mov al,233
    call WriteChar
    jmp diNext
diObstacle:
    mov eax,lightRed+(white*16)
    call SetTextColor
    call Gotoxy
    mov al,223
    call WriteChar
    mov eax,white+(lightRed*16)
    call SetTextColor
    mov al,223
    call WriteChar
    mov eax,lightRed+(white*16)
    call SetTextColor
    mov al,223
    call WriteChar
    jmp diNext
diFuel:
    mov eax,white+(lightRed*16)
    call SetTextColor
    call Gotoxy
    mov al,'F'
    call WriteChar
diNext:
    inc esi
    jmp diLoop
diDone:
    ret
DrawItems ENDP

; Does any car touch any item? Works in world distance, so opponents
CheckItems PROC
    mov ckCar,0
ckCarLoop:
    mov esi,0
ckItemLoop:
    cmp esi,numItems
    jae ckNextCar
    cmp iActive[esi],0
    je ckNextItem
    cmp iType[esi],ITEM_TREE
    jae ckNextItem

    cmp iType[esi],ITEM_COIN
    je ckPlayerOnly
    cmp iType[esi],ITEM_FUEL
    jne ckTypeOk
ckPlayerOnly:
    cmp ckCar,0
    jne ckNextItem
ckTypeOk:
    mov ebx,ckCar
    mov eax,cDist[ebx*4]
    sar eax,3
    mov edx,iDist[esi*4]
    sar edx,3
    sub eax,edx
    cmp eax,0
    jl ckNextItem
    cmp eax,1
    jg ckNextItem

    movzx eax,carX[ebx]
    add eax,2
    movzx edx,iX[esi]
    cmp edx,eax
    jg ckNextItem
    mov ecx,0
    cmp iType[esi],1
    jne ckWidthDone
    mov ecx,2
ckWidthDone:
    add edx,ecx
    movzx eax,carX[ebx]
    cmp edx,eax
    jl ckNextItem

    call HandleHit
ckNextItem:
    inc esi
    jmp ckItemLoop
ckNextCar:
    inc ckCar
    cmp ckCar,NUM_CARS
    jb ckCarLoop
    ret
CheckItems ENDP

; ESI = item index, ckCar = car that touched it
HandleHit PROC
    movzx eax,iType[esi]
    cmp eax,0
    je hitCoin
    cmp eax,1
    je hitObstacle
    cmp eax,ITEM_FUEL
    je hitFuel

    mov iActive[esi],0
    mov ebx,ckCar
    mov cBoost[ebx*4],BOOST_FRAMES
    mov itemChanged,1
    cmp ebx,0
    jne hbNoSound
    call PlayBoost
hbNoSound:
    ret

hitCoin:
    mov iActive[esi],0
    mov eax,coinPoints
    add score,eax
    inc coinsCollected
    call PlayCoin
    mov itemChanged,1
    call DrawHUD
    ret

hitObstacle:
    mov ebx,ckCar
    mov ecx,ebx
    mov edx,1
    shl edx,cl
    test iHit[esi],dl
    jnz hoDone
    or iHit[esi],dl
    mov eax,slowFrames
    mov cSlow[ebx*4],eax
    cmp ebx,0
    jne hoDone
    mov eax,penObst
    call SubScore
    inc obstacleHits
    call PlayCrash
    call DrawHUD
hoDone:
    ret

hitFuel:
    mov iActive[esi],0
    mov eax,fuel
    add eax,fuelPerCan
    cmp eax,FUEL_MAX
    jle fuelFits
    mov eax,FUEL_MAX
fuelFits:
    mov fuel,eax
    inc fuelCollected
    call PlayFuel
    mov itemChanged,1
    call DrawHUD
    ret
HandleHit ENDP

; EAX = points to take away; the score never goes below zero
SubScore PROC
    cmp score,eax
    jae ssOk
    mov score,0
    ret
ssOk:
    sub score,eax
    ret
SubScore ENDP

; Cursor on / off
CursorOff PROC
    INVOKE GetStdHandle,STD_OUTPUT_HANDLE
    mov cursorVisible,0
    INVOKE SetConsoleCursorInfo,eax,ADDR cursorSize
    ret
CursorOff ENDP

; Show the text cursor again (needed while the player types the name).
CursorOn PROC
    INVOKE GetStdHandle,STD_OUTPUT_HANDLE
    mov cursorVisible,1
    INVOKE SetConsoleCursorInfo,eax,ADDR cursorSize
    ret
CursorOn ENDP

; Remember where cars, lines and items are drawn right now
SaveOldPositions PROC
    mov esi,0
soCars:
    mov al,drawnX[esi]
    mov carOldX[esi],al
    mov eax,drawnRow[esi*4]
    mov carOldRow[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb soCars

    mov eax,lineDrawn[0]
    mov lineOld[0],eax
    mov eax,lineDrawn[4]
    mov lineOld[4],eax

    mov esi,0
soItems:
    cmp esi,numItems
    jae soDone
    mov eax,iDrawn[esi*4]
    mov iOld[esi*4],eax
    inc esi
    jmp soItems
soDone:
    ret
SaveOldPositions ENDP

; Erase an item only where it used to be and is not any more.
EraseOldItems PROC
    mov esi,0
eoLoop:
    cmp esi,numItems
    jae eoDone
    cmp iType[esi],ITEM_TREE
    jae eoNext
    mov eax,iOld[esi*4]
    cmp eax,1
    jl eoNext
    cmp eax,iDrawn[esi*4]
    je eoNext
    mov dh,al
    mov dl,iX[esi]
    mov ecx,1
    cmp iType[esi],ITEM_OBST
    jne eoCell
    mov ecx,3
eoCell:
    call EraseCell
    inc dl
    loop eoCell
eoNext:
    inc esi
    jmp eoLoop
eoDone:
    ret
EraseOldItems ENDP

; Erase a finish-line row only if the line is no longer on that row
EraseOldLines PROC
    mov esi,0
elnLoop:
    mov eax,lineOld[esi*4]
    cmp eax,1
    jl elnNext
    cmp eax,lineDrawn[0]
    je elnNext
    cmp eax,lineDrawn[4]
    je elnNext
    mov dh,al
    call EraseFinishRow
elnNext:
    inc esi
    cmp esi,2
    jb elnLoop
    ret
EraseOldLines ENDP

; Erase only the cells of a car's OLD position that are not covered
EraseOldCars PROC
    mov esi,0
ocCar:
    mov eax,carOldRow[esi*4]
    cmp eax,1
    jl ocNext
    cmp eax,drawnRow[esi*4]
    jne ocErase
    mov bl,carOldX[esi]
    cmp bl,drawnX[esi]
    je ocNext
ocErase:
    mov edi,0
ocRow:
    mov ecx,0
ocCol:
    mov dl,carOldX[esi]
    add dl,cl
    mov eax,carOldRow[esi*4]
    add eax,edi
    mov dh,al

    mov eax,drawnRow[esi*4]
    cmp eax,1
    jl ocDoErase
    movzx ebx,dh
    sub ebx,eax
    cmp ebx,0
    jl ocDoErase
    cmp ebx,1
    jg ocDoErase
    movzx ebx,dl
    movzx eax,drawnX[esi]
    sub ebx,eax
    cmp ebx,0
    jl ocDoErase
    cmp ebx,2
    jg ocDoErase
    jmp ocSkip
ocDoErase:
    call EraseCell
ocSkip:
    inc ecx
    cmp ecx,3
    jb ocCol
    inc edi
    cmp edi,2
    jb ocRow
ocNext:
    inc esi
    cmp esi,NUM_CARS
    jb ocCar
    ret
EraseOldCars ENDP

; Car-to-car collisions (player against each opponent)
CheckCarCollisions PROC
    mov esi,1
ccLoop:
    mov eax,cDist[esi*4]
    sar eax,3
    mov edx,cDist[0]
    sar edx,3
    sub eax,edx
    cmp eax,-1
    jl ccApart
    cmp eax,1
    jg ccApart

    movzx eax,carX[esi]
    movzx edx,carX[0]
    sub eax,edx
    cmp eax,-2
    jl ccApart
    cmp eax,2
    jg ccApart

    cmp touching[esi],0
    jne ccNext
    mov touching[esi],1
    inc carCollisions
    mov eax,slowFrames
    mov cSlow[0],eax
    mov cSlow[esi*4],eax
    mov eax,penCar
    call SubScore
    call PlayCrash
    call DrawHUD
    jmp ccNext
ccApart:
    mov touching[esi],0
ccNext:
    inc esi
    cmp esi,NUM_CARS
    jb ccLoop
    ret
CheckCarCollisions ENDP

; Remember (in order) every car that has crossed the finish line
RecordFinishers PROC
    mov esi,0
rfLoop:
    cmp placed[esi],0
    jne rfNext
    mov eax,cDist[esi*4]
    cmp eax,TOTAL_UNITS
    jl rfNext
    mov edx,finCount
    mov eax,esi
    mov finOrder[edx],al
    mov placed[esi],1
    inc finCount
rfNext:
    inc esi
    cmp esi,NUM_CARS
    jb rfLoop
    ret
RecordFinishers ENDP

; The race ends when the player finishes. Cars that already finished keep
BuildRanking PROC
    mov esi,finCount
brSlot:
    cmp esi,NUM_CARS
    jae brFind
    mov ebx,0
    mov edx,-1
    mov edi,0
brScan:
    cmp placed[edi],0
    jne brNext
    mov eax,cDist[edi*4]
    cmp eax,edx
    jle brNext
    mov edx,eax
    mov ebx,edi
brNext:
    inc edi
    cmp edi,NUM_CARS
    jb brScan
    mov eax,ebx
    mov finOrder[esi],al
    mov placed[ebx],1
    inc esi
    jmp brSlot

brFind:
    mov esi,0
brLook:
    cmp finOrder[esi],0
    je brFound
    inc esi
    cmp esi,NUM_CARS
    jb brLook
brFound:
    inc esi
    mov position,esi
    ret
BuildRanking ENDP

; Called once when the race is over: final ranking and finish bonus
FinishRace PROC
    call BuildRanking
    call MusicStop
    cmp position,1
    jne frLose
    call PlayWin
    jmp frSound
frLose:
    call PlayLose
frSound:
    mov esi,position
    dec esi
    mov eax,finishBonus[esi*4]
    mov bonusVal,eax
    add score,eax
    ret
FinishRace ENDP

; Pause screen
DrawPauseBox PROC
    mov eax,white+(blue*16)
    call SetTextColor
    mov dh,9
pbRow:
    mov dl,40
    call Gotoxy
    mov al,' '
    mov ecx,40
    call PrintRepeat
    inc dh
    cmp dh,18
    jb pbRow

    mov eax,yellow+(blue*16)
    call SetTextColor
    mov dl,54
    mov dh,11
    call Gotoxy
    mov edx,OFFSET pauseTitle
    call WriteString

    mov eax,white+(blue*16)
    call SetTextColor
    mov dl,46
    mov dh,13
    call Gotoxy
    mov edx,OFFSET pauseOpt1
    call WriteString

    mov dl,46
    mov dh,15
    call Gotoxy
    mov edx,OFFSET pauseOpt2
    call WriteString
    ret
DrawPauseBox ENDP

; Redraw the whole race screen (used after the pause box is closed,
RedrawRace PROC
    call DrawTrack
    call DrawHUD
    call ComputeLines
    call DrawLines
    call DrawItems
    call DrawAllCars
    ret
RedrawRace ENDP

; Race is frozen while we wait here: UpdateWorld is simply not called,
PauseGame PROC
    call DrawPauseBox
pgKey:
    call ReadChar
    or al,20h
    cmp al,'p'
    je pgResume
    cmp al,'1'
    je pgResume
    cmp al,'2'
    je pgQuit
    jmp pgKey
pgResume:
    call RedrawRace
    mov al,1
    ret
pgQuit:
    mov al,0
    ret
PauseGame ENDP

; Result screen. Returns AL = 1 Next Level, 2 Race Again, 3 Cancel
ShowResult PROC
    mov eax,600
    call Delay
srDrain:
    call ReadKey
    jnz srDrain

    call ClearBlack

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,52
    mov dh,2
    call Gotoxy
    mov edx,OFFSET resTitle
    call WriteString

    mov eax,white+(black*16)
    call SetTextColor
    mov dl,35
    mov dh,4
    call Gotoxy
    mov edx,OFFSET resPlayer
    call WriteString
    mov edx,OFFSET playerName
    call WriteString
    mov edx,OFFSET resLevel
    call WriteString
    movzx eax,level
    call WriteDec
    mov edx,OFFSET resDiff
    call WriteString
    call WriteDifficulty

    mov dl,35
    mov dh,6
    call Gotoxy
    mov edx,OFFSET resPos
    call WriteString
    mov esi,position
    dec esi
    mov edx,ordTable[esi*4]
    call WriteString
    mov edx,OFFSET resOf
    call WriteString
    mov edx,OFFSET resTime
    call WriteString
    call WriteTime

    mov dl,35
    mov dh,8
    call Gotoxy
    mov edx,OFFSET resOrder
    call WriteString

    mov srI,0
srOrdLoop:
    mov eax,srI
    add al,9
    mov dh,al
    mov dl,38
    call Gotoxy
    mov esi,srI
    movzx ebx,finOrder[esi]
    mov srCar,ebx
    mov eax,cColor[ebx*4]
    and eax,0Fh
    call SetTextColor
    mov eax,srI
    inc eax
    call WriteDec
    mov al,'.'
    call WriteChar
    mov al,' '
    call WriteChar
    mov ebx,srCar
    mov edx,carNames[ebx*4]
    call WriteString
    cmp srCar,0
    jne srNotYou
    mov edx,OFFSET resYou
    call WriteString
srNotYou:
    inc srI
    cmp srI,NUM_CARS
    jb srOrdLoop

    mov eax,white+(black*16)
    call SetTextColor

    mov dl,35
    mov dh,15
    call Gotoxy
    mov edx,OFFSET resScore
    call WriteString
    mov eax,score
    call WriteDec
    mov edx,OFFSET resBonus
    call WriteString
    mov eax,bonusVal
    call WriteDec

    mov dl,35
    mov dh,16
    call Gotoxy
    mov edx,OFFSET resCoins
    call WriteString
    mov eax,coinsCollected
    call WriteDec
    mov edx,OFFSET resFuel
    call WriteString
    mov eax,fuelCollected
    call WriteDec

    mov dl,35
    mov dh,17
    call Gotoxy
    mov edx,OFFSET resColl
    call WriteString
    mov eax,carCollisions
    call WriteDec
    mov edx,OFFSET resBound
    call WriteString
    mov eax,boundaryHits
    call WriteDec
    mov edx,OFFSET resObst
    call WriteString
    mov eax,obstacleHits
    call WriteDec

    mov dl,35
    mov dh,18
    call Gotoxy
    mov edx,OFFSET resPen
    call WriteString
    mov eax,carCollisions
    add eax,boundaryHits
    add eax,obstacleHits
    call WriteDec

    mov dl,35
    mov dh,19
    call Gotoxy
    mov edx,OFFSET resRank
    call WriteString
    mov eax,score
    call FindRank
    cmp eax,LB_COUNT
    jae srNotRanked
    inc eax
    push eax
    mov edx,OFFSET resRankIn
    call WriteString
    pop eax
    call WriteDec
    mov edx,OFFSET resRankNote
    call WriteString
    jmp srRankDone
srNotRanked:
    mov edx,OFFSET resRankOut
    call WriteString
srRankDone:

    mov eax,lightCyan+(black*16)
    call SetTextColor
    cmp level,1
    jne srNoNext
    mov dl,35
    mov dh,22
    call Gotoxy
    mov edx,OFFSET resOpt1
    call WriteString
srNoNext:
    mov dl,35
    mov dh,23
    call Gotoxy
    mov edx,OFFSET resOpt2
    call WriteString
    mov dl,35
    mov dh,24
    call Gotoxy
    mov edx,OFFSET resOpt3
    call WriteString

srKey:
    call ReadChar
    cmp al,'1'
    jne srNot1
    cmp level,1
    jne srKey
    mov al,1
    ret
srNot1:
    cmp al,'2'
    jne srNot2
    mov al,2
    ret
srNot2:
    cmp al,'3'
    jne srKey
    mov al,3
    ret
ShowResult ENDP

; ESI = car, EDX = column the car wants to be at.
LaneBlocked PROC
    push edi
    mov edi,0
lbLoop:
    cmp edi,esi
    je lbNext
    mov eax,cDist[esi*4]
    sar eax,3
    mov ebx,cDist[edi*4]
    sar ebx,3
    sub eax,ebx
    cmp eax,-3
    jl lbNext
    cmp eax,3
    jg lbNext

    movzx eax,carX[edi]
    mov ebx,edx
    sub ebx,eax
    cmp ebx,-3
    jl lbCheckTarget
    cmp ebx,3
    jle lbBlocked

lbCheckTarget:
    cmp edi,0
    je lbNext
    movzx eax,tgtX[edi]
    mov ebx,edx
    sub ebx,eax
    cmp ebx,-3
    jl lbNext
    cmp ebx,3
    jle lbBlocked
lbNext:
    inc edi
    cmp edi,NUM_CARS
    jb lbLoop
    pop edi
    xor eax,eax
    ret
lbBlocked:
    pop edi
    mov eax,1
    ret
LaneBlocked ENDP

; Level 2: opponents change lanes now and then (see LaneBlocked).
MoveOpponents PROC
    cmp oppChange,0
    je moDone
    inc frameTick
    mov esi,1
moLoop:
    movzx eax,carX[esi]
    movzx edx,tgtX[esi]
    cmp eax,edx
    jne moMoving

    dec laneTimer[esi*4]
    jg moNext
    mov eax,laneRange
    call RandomRange
    add eax,laneMin
    mov laneTimer[esi*4],eax
    mov eax,2
    call RandomRange
    movzx edx,carX[esi]
    movzx ebx,laneW
    cmp eax,0
    jne moGoRight
    sub edx,ebx
    jmp moCheckRange
moGoRight:
    add edx,ebx
moCheckRange:
    movzx eax,trackL
    movzx ebx,carOff
    add eax,ebx
    cmp edx,eax
    jl moNext
    movzx ebx,laneW
    imul ebx,ebx,4
    add eax,ebx
    cmp edx,eax
    jg moNext
    call LaneBlocked
    cmp eax,1
    je moNext
    mov tgtX[esi],dl
    jmp moNext

moMoving:
    test frameTick,1
    jnz moNext
    cmp eax,edx
    jl moRight
    dec eax
    jmp moTry
moRight:
    inc eax
moTry:
    mov edx,eax
    call LaneBlocked
    cmp eax,1
    je moNext
    mov carX[esi],dl
moNext:
    inc esi
    cmp esi,NUM_CARS
    jb moLoop
moDone:
    ret
MoveOpponents ENDP

; Read leaderboard.dat. If the file does not exist, is too short or is
LoadLeaderboard PROC
    mov edi,OFFSET leaderboard
    mov ecx,LB_SIZE
    xor al,al
    cld
    rep stosb

    mov edx,OFFSET scoreFile
    call OpenInputFile
    cmp eax,INVALID_HANDLE_VALUE
    je llDone
    mov fileHandle,eax

    mov edx,OFFSET leaderboard
    mov ecx,LB_SIZE
    call ReadFromFile
    jc llBad
    cmp eax,LB_SIZE
    jae llClose
llBad:
    mov edi,OFFSET leaderboard
    mov ecx,LB_SIZE
    xor al,al
    rep stosb
llClose:
    mov eax,fileHandle
    call CloseFile
llDone:
    ret
LoadLeaderboard ENDP

; Write the whole board to leaderboard.dat (the old file is replaced)
SaveLeaderboard PROC
    mov edx,OFFSET scoreFile
    call CreateOutputFile
    cmp eax,INVALID_HANDLE_VALUE
    je slDone
    mov fileHandle,eax

    mov edx,OFFSET leaderboard
    mov ecx,LB_SIZE
    call WriteToFile
    mov eax,fileHandle
    call CloseFile
slDone:
    ret
SaveLeaderboard ENDP

; EAX = a score. Returns EAX = the place (0..4) it would take on the board,
FindRank PROC
    mov ecx,eax
    mov esi,0
frLoop2:
    imul ebx,esi,LB_REC
    cmp ecx,DWORD PTR leaderboard[ebx]
    ja frFound2
    inc esi
    cmp esi,LB_COUNT
    jb frLoop2
frFound2:
    mov eax,esi
    ret
FindRank ENDP

; Put the current score (and name and difficulty) on the board if it is in the
AddToLeaderboard PROC
    mov eax,score
    call FindRank
    cmp eax,LB_COUNT
    jae alDone
    mov lbPos,eax

    mov lbI,LB_COUNT-2
alShift:
    mov eax,lbI
    cmp eax,lbPos
    jl alShifted
    imul ebx,eax,LB_REC
    mov esi,OFFSET leaderboard
    add esi,ebx
    mov edi,esi
    add edi,LB_REC
    mov ecx,LB_REC
    cld
    rep movsb
    dec lbI
    jmp alShift
alShifted:

    imul ebx,lbPos,LB_REC
    mov edi,OFFSET leaderboard
    add edi,ebx
    mov eax,score
    mov DWORD PTR [edi],eax
    add edi,4
    mov esi,OFFSET playerName
    mov ecx,21
    cld
    rep movsb
    mov al,difficulty
    mov BYTE PTR [edi],al
    call SaveLeaderboard
alDone:
    ret
AddToLeaderboard ENDP

; The five places, drawn on the Start screen (the title is one row above the first place, see lbRow0)
DrawLeaderboard PROC
    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,50
    mov eax,lbRow0
    dec eax
    mov dh,al
    call Gotoxy
    mov edx,OFFSET lbTitle
    call WriteString

    mov lbI,0
dlbLoop:
    mov eax,lightGray+(black*16)
    cmp lbI,0
    jne dlbColour
    mov eax,yellow+(black*16)
dlbColour:
    call SetTextColor

    mov eax,lbI
    add eax,lbRow0
    mov dh,al
    mov dl,38
    call Gotoxy
    mov eax,lbI
    inc eax
    call WriteDec
    mov al,'.'
    call WriteChar

    imul ebx,lbI,LB_REC
    cmp DWORD PTR leaderboard[ebx],0
    jne dlbEntry

    mov eax,lbI
    add eax,lbRow0
    mov dh,al
    mov dl,42
    call Gotoxy
    mov edx,OFFSET lbEmpty
    call WriteString
    jmp dlbNext

dlbEntry:
    mov eax,lbI
    add eax,lbRow0
    mov dh,al
    mov dl,42
    call Gotoxy
    imul ebx,lbI,LB_REC
    mov edx,OFFSET leaderboard
    add edx,ebx
    add edx,4
    call WriteString

    mov eax,lbI
    add eax,lbRow0
    mov dh,al
    mov dl,64
    call Gotoxy
    imul ebx,lbI,LB_REC
    mov eax,DWORD PTR leaderboard[ebx]
    call WriteDec

    mov eax,lbI
    add eax,lbRow0
    mov dh,al
    mov dl,74
    call Gotoxy
    imul ebx,lbI,LB_REC
    mov al,BYTE PTR leaderboard[ebx+25]
    call WriteDiffName
dlbNext:
    inc lbI
    cmp lbI,LB_COUNT
    jb dlbLoop
    ret
DrawLeaderboard ENDP

; Work out the seconds since the race started; redraw the HUD only
UpdateTimer PROC
    call GetMseconds
    sub eax,raceStartMs
    jns utPositive
    add eax,86400000
utPositive:
    xor edx,edx
    mov ecx,1000
    div ecx
    mov raceSec,eax
    cmp eax,lastSec
    je utDone
    mov lastSec,eax
    call DrawHUD
utDone:
    ret
UpdateTimer ENDP

; Print raceSec as minutes:seconds (for example 1:05)
WriteTime PROC
    mov eax,raceSec
    xor edx,edx
    mov ecx,60
    div ecx
    push edx
    call WriteDec
    mov al,':'
    call WriteChar
    pop eax
    cmp eax,10
    jae wtTwoDigits
    push eax
    mov al,'0'
    call WriteChar
    pop eax
wtTwoDigits:
    call WriteDec
    ret
WriteTime ENDP

; In:  EAX = speed the car wants to drive at this frame
BurnFuel PROC
    cmp fuel,0
    jg bfHasFuel
    cmp eax,2
    jle bfDone
    mov eax,2
    jmp bfDone
bfHasFuel:
    mov edx,eax
    imul edx,eax
    shr edx,3
    cmp edx,1
    jae bfUse
    mov edx,1
bfUse:
    sub fuel,edx
    cmp fuel,0
    jge bfDone
    mov fuel,0
bfDone:
    ret
BurnFuel ENDP

; Bottom row of the screen:  FUEL [######....]   (+ a warning when the tank is nearly empty)
DrawFuelBar PROC
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,2
    mov dh,29
    call Gotoxy
    mov edx,OFFSET hudFuel
    call WriteString

    mov eax,lightGreen
    cmp lastFuelSeg,5
    jg fbColour
    mov eax,yellow
    cmp lastFuelSeg,3
    jge fbColour
    mov eax,lightRed
fbColour:
    mov fuelColor,eax

    mov ecx,lastFuelSeg
    cmp ecx,0
    je fbEmptyPart
    mov eax,fuelColor
    call SetTextColor
    mov al,219
    call PrintRepeat

fbEmptyPart:
    mov ecx,10
    sub ecx,lastFuelSeg
    cmp ecx,0
    je fbWarning
    mov eax,gray+(black*16)
    call SetTextColor
    mov al,176
    call PrintRepeat

fbWarning:
    mov eax,lightRed+(black*16)
    call SetTextColor
    cmp lastFuelSeg,3
    jge fbNoWarning
    mov edx,OFFSET hudLow
    call WriteString
    ret
fbNoWarning:
    mov edx,OFFSET hudBlank
    call WriteString
    ret
DrawFuelBar ENDP

; Copy this level's scenery pictures into decW / decH / decChar / decAttr
LoadScenery PROC
    cld
    cmp level,1
    ja lsLevel2

    mov esi,OFFSET sc1W
    mov edi,OFFSET decW
    mov ecx,3
    rep movsb
    mov esi,OFFSET sc1H
    mov edi,OFFSET decH
    mov ecx,3
    rep movsb
    mov esi,OFFSET sc1Char
    mov edi,OFFSET decChar
    mov ecx,60
    rep movsb
    mov esi,OFFSET sc1Attr
    mov edi,OFFSET decAttr
    mov ecx,60
    rep movsb
    ret

lsLevel2:
    mov esi,OFFSET sc2W
    mov edi,OFFSET decW
    mov ecx,3
    rep movsb
    mov esi,OFFSET sc2H
    mov edi,OFFSET decH
    mov ecx,3
    rep movsb
    mov esi,OFFSET sc2Char
    mov edi,OFFSET decChar
    mov ecx,60
    rep movsb
    mov esi,OFFSET sc2Attr
    mov edi,OFFSET decAttr
    mov ecx,60
    rep movsb
    ret
LoadScenery ENDP

; EAX = value, EBX = percent  ->  EAX = value * percent / 100 (rounded, at least 1)
ScaleValue PROC
    imul eax,ebx
    add eax,50
    xor edx,edx
    mov ecx,100
    div ecx
    cmp eax,1
    jae svDone
    mov eax,1
svDone:
    ret
ScaleValue ENDP

; Called by StartRace after the level's own settings. Looks up row
ApplyDifficulty PROC
    movzx esi,difficulty
    dec esi

    mov eax,coinsPerLap
    mov ebx,coinPct[esi*4]
    call ScaleValue
    mov coinsPerLap,eax

    mov eax,obstPerLap
    mov ebx,obstPct[esi*4]
    call ScaleValue
    mov obstPerLap,eax

    mov eax,fuelCansPerLap
    mov ebx,fuelCanPct[esi*4]
    call ScaleValue
    mov fuelCansPerLap,eax

    mov eax,fuelPerCan
    mov ebx,fuelAmtPct[esi*4]
    call ScaleValue
    mov fuelPerCan,eax

    mov eax,penEdgeTab[esi*4]
    mov penEdge,eax
    mov eax,penObstTab[esi*4]
    mov penObst,eax
    mov eax,penCarTab[esi*4]
    mov penCar,eax
    mov eax,slowTab[esi*4]
    mov slowFrames,eax
    mov eax,coinPtsTab[esi*4]
    mov coinPoints,eax
    mov eax,laneMinTab[esi*4]
    mov laneMin,eax
    mov eax,laneRangeTab[esi*4]
    mov laneRange,eax

    mov eax,esi
    imul eax,20
    mov esi,OFFSET speedTables
    add esi,eax
    mov edi,OFFSET baseSpeed
    mov ecx,5
    cld
    rep movsd
    ret
ApplyDifficulty ENDP

; Print EASY / NORMAL / HARD at the cursor, in green / yellow / red
WriteDifficulty PROC
    mov al,difficulty
    call WriteDiffName
    ret
WriteDifficulty ENDP

; AL = 1 (Easy), 2 (Normal) or 3 (Hard): print its name in its own colour
WriteDiffName PROC
    cmp al,1
    jne wdNotEasy
    mov eax,lightGreen+(black*16)
    mov edx,OFFSET diffName1
    jmp wdPrint
wdNotEasy:
    cmp al,2
    jne wdHard
    mov eax,yellow+(black*16)
    mov edx,OFFSET diffName2
    jmp wdPrint
wdHard:
    mov eax,lightRed+(black*16)
    mov edx,OFFSET diffName3
wdPrint:
    call SetTextColor
    call WriteString
    mov eax,white+(black*16)
    call SetTextColor
    ret
WriteDiffName ENDP

; The "Choose difficulty" screen (shown after the name)
ShowDifficulty PROC
    call CursorOff
    call ClearBlack

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,50
    mov dh,5
    call Gotoxy
    mov edx,OFFSET diffTitle
    call WriteString

    mov eax,lightGreen+(black*16)
    call SetTextColor
    mov dl,30
    mov dh,9
    call Gotoxy
    mov edx,OFFSET diffOpt1
    call WriteString
    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,34
    mov dh,10
    call Gotoxy
    mov edx,OFFSET diffDesc1
    call WriteString

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,30
    mov dh,13
    call Gotoxy
    mov edx,OFFSET diffOpt2
    call WriteString
    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,34
    mov dh,14
    call Gotoxy
    mov edx,OFFSET diffDesc2
    call WriteString

    mov eax,lightRed+(black*16)
    call SetTextColor
    mov dl,30
    mov dh,17
    call Gotoxy
    mov edx,OFFSET diffOpt3
    call WriteString
    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,34
    mov dh,18
    call Gotoxy
    mov edx,OFFSET diffDesc3
    call WriteString

    mov eax,white+(black*16)
    call SetTextColor
    mov dl,52
    mov dh,23
    call Gotoxy
    mov edx,OFFSET diffAsk
    call WriteString

dfKey:
    call ReadChar
    cmp al,'1'
    jb dfKey
    cmp al,'3'
    ja dfKey
    sub al,'0'
    mov difficulty,al
    ret
ShowDifficulty ENDP

; ESI = the glyph (5 bytes, one per row), EAX = colour, DL = left column,
DrawGlyph PROC
    push edi
    mov glyphLeft,dl
    call SetTextColor
    mov edi,5
gRowLoop:
    movzx ebx,BYTE PTR [esi]
    inc esi
    mov ecx,0
gColLoop:
    push ecx
    mov eax,2
    sub eax,ecx
    mov ecx,eax
    mov eax,ebx
    shr eax,cl
    pop ecx
    test al,1
    jz gSkip
    mov dl,glyphLeft
    mov eax,ecx
    add eax,eax
    add dl,al
    call Gotoxy
    mov al,219
    call WriteChar
    mov al,219
    call WriteChar
gSkip:
    inc ecx
    cmp ecx,3
    jb gColLoop
    inc dh
    dec edi
    jnz gRowLoop
    pop edi
    ret
DrawGlyph ENDP

; Paint a block of road back: DL = left column, DH = top row, ECX = width, 5 rows tall
EraseBlock PROC
    push esi
    push edi
    mov blkX,dl
    mov blkW,ecx
    mov esi,5
ebRow:
    mov dl,blkX
    mov edi,blkW
ebCol:
    call EraseCell
    inc dl
    dec edi
    jnz ebCol
    inc dh
    dec esi
    jnz ebRow
    pop edi
    pop esi
    ret
EraseBlock ENDP

; DL = column, DH = row.  EAX = 1 if that spot is inside the area where the
InTextBox PROC
    cmp dl,36
    jb itbNo
    cmp dl,84
    ja itbNo
    cmp dh,8
    jb itbNo
    cmp dh,18
    ja itbNo
    mov eax,1
    ret
itbNo:
    xor eax,eax
    ret
InTextBox ENDP

; Two rows of black/white squares at the top and two at the bottom.
DrawBands PROC
    mov eax,animFrame
    xor edx,edx
    mov ecx,3
    div ecx
    mov bandShift,eax
    mov esi,0
bandRowLoop:
    movzx eax,bandRows[esi]
    mov dh,al
    mov dl,0
    call Gotoxy
    mov edi,0
bandSquare:
    mov eax,edi
    add eax,esi
    add eax,bandShift
    test al,1
    jz bandWhite
    mov eax,black+(black*16)
    jmp bandPut
bandWhite:
    mov eax,black+(white*16)
bandPut:
    call SetTextColor
    mov al,' '
    mov ecx,4
    call PrintRepeat
    inc edi
    cmp edi,30
    jb bandSquare
    inc esi
    cmp esi,bandCount
    jb bandRowLoop
    ret
DrawBands ENDP

; Every piece falls one row; it is erased where it was and drawn where it is now
MoveConfetti PROC
    mov esi,0
mcLoop:
    mov dl,cfX[esi]
    mov dh,cfY[esi]
    call InTextBox
    cmp eax,1
    je mcMove
    call Gotoxy
    mov eax,white+(black*16)
    call SetTextColor
    mov al,' '
    call WriteChar
mcMove:
    inc cfY[esi]
    cmp cfY[esi],26
    jbe mcDraw
    mov cfY[esi],2
    mov eax,118
    call RandomRange
    inc eax
    mov cfX[esi],al
mcDraw:
    mov dl,cfX[esi]
    mov dh,cfY[esi]
    call InTextBox
    cmp eax,1
    je mcNext
    call Gotoxy
    movzx eax,cfC[esi]
    call SetTextColor
    mov al,cfCh[esi]
    call WriteChar
mcNext:
    inc esi
    cmp esi,NUM_CONF
    jb mcLoop
    ret
MoveConfetti ENDP

; Banner (flashing), position, winner's name and the "press any key" line
DrawFinishText PROC
    mov eax,animFrame
    shr eax,2
    and eax,3
    movzx eax,flashTab[eax]
    call SetTextColor

    cmp position,1
    jne dfDone
    mov dl,52
    mov dh,10
    call Gotoxy
    mov edx,OFFSET finWinTxt
    call WriteString
    jmp dfLines
dfDone:
    mov dl,53
    mov dh,10
    call Gotoxy
    mov edx,OFFSET finDoneTxt
    call WriteString

dfLines:
    mov eax,white+(black*16)
    call SetTextColor
    mov dl,48
    mov dh,12
    call Gotoxy
    mov edx,OFFSET resPos
    call WriteString
    mov esi,position
    dec esi
    mov edx,ordTable[esi*4]
    call WriteString
    mov edx,OFFSET resOf
    call WriteString

    mov dl,48
    mov dh,14
    call Gotoxy
    mov edx,OFFSET finWinner
    call WriteString
    movzx ebx,finOrder[0]
    mov eax,cColor[ebx*4]
    and eax,0Fh
    call SetTextColor
    mov edx,carNames[ebx*4]
    call WriteString

    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,44
    mov dh,16
    call Gotoxy
    mov edx,OFFSET finPress
    call WriteString
    ret
DrawFinishText ENDP

; Plays for about 3.5 seconds; any key skips it
ShowFinishAnimation PROC
    mov eax,300
    call Delay
faDrain:
    call ReadKey
    jnz faDrain
    call ClearBlack
    mov bandCount,4

    mov esi,0
faInit:
    mov eax,118
    call RandomRange
    inc eax
    mov cfX[esi],al
    mov eax,25
    call RandomRange
    add eax,2
    mov cfY[esi],al
    mov eax,6
    call RandomRange
    mov bl,confColors[eax]
    mov cfC[esi],bl
    mov eax,4
    call RandomRange
    mov bl,confChars[eax]
    mov cfCh[esi],bl
    inc esi
    cmp esi,NUM_CONF
    jb faInit

    mov animFrame,0
faLoop:
    mov eax,animFrame
    xor edx,edx
    mov ecx,3
    div ecx
    cmp edx,0
    jne faNoBands
    call DrawBands
faNoBands:
    call MoveConfetti
    call DrawFinishText
    mov eax,50
    call Delay
    call ReadKey
    jnz faDone
    inc animFrame
    cmp animFrame,70
    jb faLoop
faDone:
    ret
ShowFinishAnimation ENDP

; EDI = column, DH = screen row  ->  AL = character for that ground cell.
GroundChar PROC
    movzx eax,dh
    sub eax,scrollRow
    imul eax,eax,104729
    mov ebx,edi
    imul ebx,ebx,7919
    add eax,ebx
    imul eax,eax,40503
    shr eax,9
    and eax,31
    cmp eax,0
    je gcFirst
    cmp eax,1
    je gcSecond
    cmp eax,2
    je gcThird
    cmp eax,3
    je gcFirst
    mov al,' '
    ret
gcFirst:
    mov al,texC1
    ret
gcSecond:
    mov al,texC2
    ret
gcThird:
    mov al,texC3
    ret
GroundChar ENDP

; DL = first column, DH = row, ECX = number of cells: build the row of
DrawGroundSegment PROC
    push esi
    push edi
    movzx edi,dl
    mov esi,0
dgsLoop:
    call GroundChar
    mov groundBuf[esi],al
    inc esi
    inc edi
    cmp esi,ecx
    jb dgsLoop
    mov groundBuf[esi],0
    call Gotoxy
    mov edx,OFFSET groundBuf
    call WriteString
    pop edi
    pop esi
    ret
DrawGroundSegment ENDP

; Work out where every scenery picture is on the screen right now
ComputeSceneryRows PROC
    mov esi,0
csLoop:
    cmp esi,numItems
    jae csDone
    cmp iType[esi],ITEM_TREE
    jb csNext
    mov iDrawn[esi*4],-100
    mov eax,iDist[esi*4]
    sar eax,3
    sub eax,scrollRow
    neg eax
    add eax,PLAYER_ROW
    cmp eax,-3
    jl csNext
    cmp eax,28
    jg csNext
    mov iDrawn[esi*4],eax
csNext:
    inc esi
    jmp csLoop
csDone:
    ret
ComputeSceneryRows ENDP

; DH = screen row. Draw the part of every scenery picture that lies on this row.
DrawSceneryOnRow PROC
    push esi
    mov esi,0
dsLoop:
    cmp esi,numItems
    jae dsDone
    movzx eax,iType[esi]
    cmp eax,ITEM_TREE
    jb dsNext
    mov ebx,iDrawn[esi*4]
    cmp ebx,-100
    je dsNext
    sub eax,ITEM_TREE
    mov scSlot,eax
    movzx ecx,dh
    sub ecx,ebx
    cmp ecx,0
    jl dsNext
    mov eax,scSlot
    movzx eax,decH[eax]
    cmp ecx,eax
    jge dsNext

    mov eax,scSlot
    imul eax,SPR_CELLS
    imul ecx,ecx,SPR_W
    add eax,ecx
    mov scIdx,eax
    mov scC,0
    mov needGo,1
dsCell:
    mov ebx,scIdx
    cmp decChar[ebx],0
    je dsSkip
    cmp dh,MAP_BOX_B
    ja dsNotMap
    cmp dh,MAP_BOX_T
    jb dsNotMap
    mov al,iX[esi]
    add al,BYTE PTR scC
    cmp al,MAP_BOX_R
    ja dsNotMap
    cmp al,MAP_BOX_L
    jae dsSkip
dsNotMap:
    cmp needGo,0
    je dsDraw
    mov dl,iX[esi]
    mov eax,scC
    add dl,al
    call Gotoxy
    mov needGo,0
dsDraw:
    mov ebx,scIdx
    movzx eax,decAttr[ebx]
    call SetTextColor
    mov ebx,scIdx
    mov al,decChar[ebx]
    call WriteChar
    jmp dsAdvance
dsSkip:
    mov needGo,1
dsAdvance:
    inc scIdx
    inc scC
    mov eax,scSlot
    movzx eax,decW[eax]
    cmp scC,eax
    jb dsCell
dsNext:
    inc esi
    jmp dsLoop
dsDone:
    pop esi
    ret
DrawSceneryOnRow ENDP

; Draw all the ground beside the road: for every row the left part, the
DrawGround PROC
    call ComputeSceneryRows
    mov groundRow,1
dgRow:
    mov eax,texAttr
    call SetTextColor

    mov dh,groundRow
    cmp dh,MAP_BOX_T
    jb dgFullLeft
    cmp dh,MAP_BOX_B
    ja dgFullLeft
    mov dl,0
    mov ecx,MAP_BOX_L
    call DrawGroundSegment
    mov dl,MAP_BOX_R+1
    mov dh,groundRow
    movzx ecx,trackL
    sub ecx,MAP_BOX_R+1
    call DrawGroundSegment
    jmp dgLeftDone
dgFullLeft:
    mov dl,0
    mov dh,groundRow
    movzx ecx,trackL
    call DrawGroundSegment
dgLeftDone:

    mov dl,trackL
    add dl,trackW
    mov dh,groundRow
    mov ecx,120
    movzx eax,trackL
    sub ecx,eax
    movzx eax,trackW
    sub ecx,eax
    call DrawGroundSegment

    mov dh,groundRow
    call DrawSceneryOnRow

    inc groundRow
    cmp groundRow,29
    jb dgRow
    ret
DrawGround ENDP

; Draws the first ttCount letters of RACING with their top row at ttTop.
DrawTitle PROC
    mov ttK,0
dtLoop:
    mov eax,ttK
    cmp eax,ttCount
    jae dtDone
    add eax,ttRot
    xor edx,edx
    mov ecx,6
    div ecx
    movzx eax,titleColors[edx]
    mov ebx,ttK
    mov esi,titleGlyphs[ebx*4]
    mov ecx,ebx
    shl ecx,3
    add ecx,37
    mov dl,cl
    mov dh,ttTop
    call DrawGlyph
    inc ttK
    jmp dtLoop
dtDone:
    ret
DrawTitle ENDP

; dmPtr = the letter (5 bytes), dmPc = pixel column 0..2, EAX = pixel row 0..4
GlyphBit PROC
    mov ebx,dmPtr
    movzx eax,BYTE PTR [ebx+eax]
    mov ecx,2
    sub ecx,dmPc
    shr eax,cl
    and eax,1
    ret
GlyphBit ENDP

; ESI = a letter of the 3 x 5 font, EAX = colour, DL = left column, DH = top row.
DrawMidGlyph PROC
    call SetTextColor
    mov dmPtr,esi
    movzx eax,dl
    mov dmLeft,eax
    movzx eax,dh
    mov dmTop,eax
    mov dmR,0
dmRow:
    mov dmX,0
dmCol:
    mov eax,dmX
    xor edx,edx
    mov ecx,3
    div ecx
    mov dmPc,eax

    mov eax,dmR
    add eax,eax
    xor edx,edx
    mov ecx,3
    div ecx
    call GlyphBit
    mov dmUp,eax

    mov dmLo,0
    mov eax,dmR
    add eax,eax
    inc eax
    cmp eax,15
    jae dmHaveBoth
    xor edx,edx
    mov ecx,3
    div ecx
    call GlyphBit
    mov dmLo,eax
dmHaveBoth:

    mov eax,dmUp
    add eax,eax
    add eax,dmLo
    cmp eax,0
    je dmNext
    cmp eax,1
    je dmLower
    cmp eax,2
    je dmUpper
    mov bl,219
    jmp dmDraw
dmLower:
    mov bl,220
    jmp dmDraw
dmUpper:
    mov bl,223
dmDraw:
    mov eax,dmX
    add eax,dmLeft
    mov dl,al
    mov eax,dmR
    add eax,dmTop
    mov dh,al
    call Gotoxy
    mov al,bl
    call WriteChar
dmNext:
    inc dmX
    cmp dmX,9
    jb dmCol
    inc dmR
    cmp dmR,8
    jb dmRow
    ret
DrawMidGlyph ENDP

; EAX = letter number 0..5 (R A C I N G), EBX = colour, ECX = 0 for the letter,
DrawTitleLetter PROC
    mov tlK,eax
    mov tlCol,ebx
    mov tlOff,ecx
    mov ebx,tlK
    mov esi,titleGlyphs[ebx*4]
    mov eax,tlK
    imul eax,eax,12
    add eax,25
    add eax,tlOff
    mov dl,al
    mov eax,tlOff
    add eax,3
    mov dh,al
    mov eax,tlCol
    call DrawMidGlyph
    ret
DrawTitleLetter ENDP

; The race car picture. A "run" is a row of neighbouring pixels with the same
DrawCarArt PROC
    mov caR,0
caRow:
    mov caC,0
caCol:
    cmp caC,CAR_W
    jae caRowEnd
    mov eax,caR
    imul eax,eax,CAR_W
    add eax,caC
    movzx ebx,carArt[eax]
    cmp ebx,0
    jne caStart
    inc caC
    jmp caCol
caStart:
    mov caColor,ebx
    mov caRun,1
caExtend:
    mov eax,caC
    add eax,caRun
    cmp eax,CAR_W
    jae caDraw
    mov eax,caR
    imul eax,eax,CAR_W
    add eax,caC
    add eax,caRun
    movzx ebx,carArt[eax]
    cmp ebx,caColor
    jne caDraw
    inc caRun
    jmp caExtend
caDraw:
    mov eax,caColor
    call SetTextColor
    mov eax,caC
    add eax,eax
    add eax,CAR_X
    mov dl,al
    mov eax,caR
    add eax,CAR_Y
    mov dh,al
    call Gotoxy
    mov eax,caRun
    add eax,eax
    mov ecx,eax
    mov al,219
    call PrintRepeat
    mov eax,caC
    add eax,caRun
    mov caC,eax
    jmp caCol
caRowEnd:
    inc caR
    cmp caR,CAR_H
    jb caRow
    ret
DrawCarArt ENDP

; Draw the whole poster once
DrawPoster PROC
    mov eax,red+(black*16)
    call SetTextColor
    mov dl,10
    mov dh,1
    call Gotoxy
    mov al,205
    mov ecx,100
    call PrintRepeat

    mov posterK,0
dpShadow:
    mov eax,posterK
    mov ebx,red
    mov ecx,1
    call DrawTitleLetter
    inc posterK
    cmp posterK,6
    jb dpShadow

    mov posterK,0
dpLetter:
    mov eax,posterK
    mov ebx,white
    mov ecx,0
    call DrawTitleLetter
    inc posterK
    cmp posterK,6
    jb dpLetter

    mov eax,red+(black*16)
    call SetTextColor
    mov dl,38
    mov dh,13
    call Gotoxy
    mov al,205
    mov ecx,12
    call PrintRepeat
    mov dl,69
    mov dh,13
    call Gotoxy
    mov al,205
    mov ecx,12
    call PrintRepeat
    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,52
    mov dh,13
    call Gotoxy
    mov edx,OFFSET tagStr
    call WriteString

    mov eax,gray+(black*16)
    call SetTextColor
    mov dl,33
    mov dh,14
    call Gotoxy
    mov edx,OFFSET creditStr
    call WriteString

    call DrawCarArt

    mov eax,gray+(black*16)
    call SetTextColor
    mov dl,26
    mov dh,28
    call Gotoxy
    mov al,223
    mov ecx,68
    call PrintRepeat
    ret
DrawPoster ENDP

; The poster stays still; a white shine travels over the letters one after the
ShowIntro PROC
    call CursorOff
    call MusicMenu
    call ClearBlack
    call DrawPoster
    mov posterHl,-1
    mov introFrame,0

siLoop:
    mov eax,introFrame
    xor edx,edx
    mov ecx,3
    div ecx
    xor edx,edx
    mov ecx,9
    div ecx
    mov eax,edx
    cmp eax,6
    jb siShine
    mov eax,-1
siShine:
    cmp eax,posterHl
    je siNoShine
    mov posterNew,eax
    cmp posterHl,0
    jl siNoOld
    mov eax,posterHl
    mov ebx,white
    mov ecx,0
    call DrawTitleLetter
siNoOld:
    mov eax,posterNew
    mov posterHl,eax
    cmp eax,0
    jl siNoShine
    mov ebx,yellow
    mov ecx,0
    call DrawTitleLetter
siNoShine:

    mov eax,introFrame
    xor edx,edx
    mov ecx,6
    div ecx
    cmp edx,0
    jne siNoBlink
    test al,1
    jz siHintOn
    mov eax,gray+(black*16)
    jmp siHintDraw
siHintOn:
    mov eax,white+(black*16)
siHintDraw:
    call SetTextColor
    mov dl,47
    mov dh,29
    call Gotoxy
    mov edx,OFFSET skipStr
    call WriteString
siNoBlink:

    mov eax,100
    call Delay
    call ReadKey
    jnz siDone
    inc introFrame
    cmp introFrame,INTRO_FRAMES
    jb siLoop
siDone:
    ret
ShowIntro ENDP

; EAX = pixel column, EDX = pixel row, CL = colour  ->  mapPix[row * 26 + column] = colour
SetPixel PROC
    imul edx,edx,MAPW
    add edx,eax
    mov mapPix[edx],cl
    ret
SetPixel ENDP

; EAX = point number on the circuit  ->  EAX = pixel column, EDX = pixel row
MapPoint PROC
    mov ebx,eax
    add ebx,ebx
    movzx eax,mapPts[ebx]
    movzx edx,mapPts[ebx+1]
    ret
MapPoint ENDP

; Paint the picture of the track once: background, a dark 3-pixel wide road
BuildMapPixels PROC
    cld
    mov edi,OFFSET mapPix
    mov ecx,MAPW*MAPH*2
    mov al,mapBgCol
    rep stosb

    mov esi,0
bpEdge:
    mov eax,esi
    call MapPoint
    mov bpX,eax
    mov bpY,edx
    mov bpDy,-1
bpRowLoop:
    mov bpDx,-1
bpColLoop:
    mov eax,bpX
    add eax,bpDx
    mov edx,bpY
    add edx,bpDy
    mov cl,gray
    call SetPixel
    inc bpDx
    cmp bpDx,1
    jle bpColLoop
    inc bpDy
    cmp bpDy,1
    jle bpRowLoop
    inc esi
    cmp esi,MAP_N
    jb bpEdge

    mov esi,0
bpMid:
    mov eax,esi
    call MapPoint
    mov cl,lightGray
    call SetPixel
    inc esi
    cmp esi,MAP_N
    jb bpMid

    mov eax,0
    call MapPoint
    mov bpX,eax
    mov bpY,edx
    mov eax,bpX
    mov edx,bpY
    dec edx
    mov cl,white
    call SetPixel
    mov eax,bpX
    mov edx,bpY
    mov cl,black
    call SetPixel
    mov eax,bpX
    mov edx,bpY
    inc edx
    mov cl,white
    call SetPixel
    ret
BuildMapPixels ENDP

; mapGX, mapGY = a pixel  ->  AL = its colour. A dot hides the track under it:
GetPixelColor PROC
    mov eax,mapGX
    sub eax,dotX[0]
    mov edx,mapGY
    sub edx,dotY[0]
    cmp eax,-1
    jl gpOthers
    cmp eax,1
    jg gpOthers
    cmp edx,-1
    jl gpOthers
    cmp edx,1
    jg gpOthers
    or eax,edx
    jz gpWhite
    mov al,red
    ret
gpWhite:
    mov al,white
    ret
gpOthers:
    mov ecx,NUM_CARS-1
gpLoop:
    mov eax,mapGX
    sub eax,dotX[ecx*4]
    cmp eax,0
    jl gpNext
    cmp eax,1
    jg gpNext
    mov edx,mapGY
    sub edx,dotY[ecx*4]
    cmp edx,0
    jl gpNext
    cmp edx,1
    jg gpNext
    mov eax,cColor[ecx*4]
    and eax,0Fh
    ret
gpNext:
    dec ecx
    jnz gpLoop
    mov eax,mapGY
    imul eax,eax,MAPW
    add eax,mapGX
    mov al,mapPix[eax]
    ret
GetPixelColor ENDP

; mapCx = cell column (0..25), mapCr = cell row (0..12). A cell shows two
RenderMapCell PROC
    mov eax,mapCx
    mov mapGX,eax
    mov eax,mapCr
    add eax,eax
    mov mapGY,eax
    call GetPixelColor
    mov mapUp,al
    inc mapGY
    call GetPixelColor
    mov mapLow,al
    movzx eax,mapLow
    shl eax,4
    movzx ebx,mapUp
    add eax,ebx
    call SetTextColor
    mov eax,mapCx
    add eax,MAPX
    mov dl,al
    mov eax,mapCr
    add eax,MAPY
    mov dh,al
    call Gotoxy
    mov al,223
    call WriteChar
    ret
RenderMapCell ENDP

; Redraw all the cells that touch the pixel rectangle (mrX0,mrY0)-(mrX1,mrY1)
RenderMapRect PROC
    mov eax,mrY0
    sar eax,1
    mov mapCr,eax
mrRow:
    mov eax,mrX0
    mov mapCx,eax
mrCol:
    call RenderMapCell
    inc mapCx
    mov eax,mapCx
    cmp eax,mrX1
    jle mrCol
    inc mapCr
    mov eax,mrY1
    sar eax,1
    cmp mapCr,eax
    jle mrRow
    ret
RenderMapRect ENDP

; Put the pixel position of every dot (from mapNew) into dotX / dotY
SetDotCoords PROC
    mov esi,0
sdLoop:
    mov eax,mapNew[esi*4]
    call MapPoint
    mov dotX[esi*4],eax
    mov dotY[esi*4],edx
    inc esi
    cmp esi,NUM_CARS
    jb sdLoop
    ret
SetDotCoords ENDP

; rdI = car, (rdX, rdY) = a dot position: redraw the cells around it
RenderDotRect PROC
    mov eax,rdX
    mov mrX0,eax
    mov mrX1,eax
    mov eax,rdY
    mov mrY0,eax
    mov mrY1,eax
    cmp rdI,0
    jne rdOpponent
    dec mrX0
    dec mrY0
    inc mrX1
    inc mrY1
    jmp rdGo
rdOpponent:
    inc mrX1
    inc mrY1
rdGo:
    call RenderMapRect
    ret
RenderDotRect ENDP

; Work out each car's point from its distance in the current lap. If a dot
UpdateMap PROC
    mov mapDirty,0
    mov esi,0
umLoop:
    mov eax,cDist[esi*4]
    xor edx,edx
    mov ecx,LAP_UNITS
    div ecx
    mov eax,edx
    imul eax,eax,MAP_N
    xor edx,edx
    mov ecx,LAP_UNITS
    div ecx
    mov mapNew[esi*4],eax
    cmp eax,mapDrawn[esi*4]
    je umSame
    mov mapDirty,1
umSame:
    inc esi
    cmp esi,NUM_CARS
    jb umLoop

    cmp mapDirty,0
    je umDone

    mov esi,0
umSave:
    mov eax,dotX[esi*4]
    mov oldDX[esi*4],eax
    mov eax,dotY[esi*4]
    mov oldDY[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb umSave
    call SetDotCoords

    mov esi,0
umRedraw:
    mov eax,mapNew[esi*4]
    cmp eax,mapDrawn[esi*4]
    je umNext
    mov rdI,esi
    mov eax,oldDX[esi*4]
    mov rdX,eax
    mov eax,oldDY[esi*4]
    mov rdY,eax
    call RenderDotRect
    mov eax,dotX[esi*4]
    mov rdX,eax
    mov eax,dotY[esi*4]
    mov rdY,eax
    call RenderDotRect
umNext:
    inc esi
    cmp esi,NUM_CARS
    jb umRedraw

    mov esi,0
umCommit:
    mov eax,mapNew[esi*4]
    mov mapDrawn[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb umCommit
umDone:
    ret
UpdateMap ENDP

; The framed panel: frame, title, and the whole picture (drawn once)
DrawMapFrame PROC
    mov eax,lightGray+(black*16)
    call SetTextColor
    mov dl,MAP_BOX_L
    mov dh,MAP_BOX_T
    call Gotoxy
    mov al,201
    call WriteChar
    mov al,205
    mov ecx,MAPW
    call PrintRepeat
    mov al,187
    call WriteChar

    mov mapRow,MAPY
mfSide:
    mov dl,MAP_BOX_L
    mov dh,mapRow
    call Gotoxy
    mov al,186
    call WriteChar
    mov dl,MAP_BOX_R
    mov dh,mapRow
    call Gotoxy
    mov al,186
    call WriteChar
    inc mapRow
    cmp mapRow,MAPY+MAPH
    jb mfSide

    mov dl,MAP_BOX_L
    mov dh,MAP_BOX_B
    call Gotoxy
    mov al,200
    call WriteChar
    mov al,205
    mov ecx,MAPW
    call PrintRepeat
    mov al,188
    call WriteChar

    mov eax,yellow+(black*16)
    call SetTextColor
    mov dl,MAPX+7
    mov dh,MAP_BOX_T
    call Gotoxy
    mov edx,OFFSET mapTitle
    call WriteString

    call BuildMapPixels
    call SetDotCoords
    mov esi,0
mfCommit:
    mov eax,mapNew[esi*4]
    mov mapDrawn[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb mfCommit

    mov mapCr,0
mfRow:
    mov mapCx,0
mfCol:
    call RenderMapCell
    inc mapCx
    cmp mapCx,MAPW
    jb mfCol
    inc mapCr
    cmp mapCr,MAPH
    jb mfRow
    ret
DrawMapFrame ENDP

; EDX = address of a file name: play that WAV once (only when the sound is on)
PlaySfx PROC
    pushad
    cmp soundOn,0
    je psDone
    INVOKE PlaySoundA,edx,0,SND_FILENAME OR SND_ASYNC OR SND_NODEFAULT
psDone:
    popad
    ret
PlaySfx ENDP

PlayCoin PROC
    mov edx,OFFSET sfxCoin
    call PlaySfx
    ret
PlayCoin ENDP

PlayBoost PROC
    mov edx,OFFSET sfxBoost
    call PlaySfx
    ret
PlayBoost ENDP

PlayFuel PROC
    mov edx,OFFSET sfxFuel
    call PlaySfx
    ret
PlayFuel ENDP

PlayBeep PROC
    mov edx,OFFSET sfxBeep
    call PlaySfx
    ret
PlayBeep ENDP

PlayGo PROC
    mov edx,OFFSET sfxGo
    call PlaySfx
    ret
PlayGo ENDP

PlayLap PROC
    mov edx,OFFSET sfxLap
    call PlaySfx
    ret
PlayLap ENDP

PlayWin PROC
    mov edx,OFFSET sfxWin
    call PlaySfx
    ret
PlayWin ENDP

PlayLose PROC
    mov edx,OFFSET sfxLose
    call PlaySfx
    ret
PlayLose ENDP

; Crash sound for obstacles, other cars and the track edge. While the player
PlayCrash PROC
    cmp crashCool,0
    jg pcDone
    mov crashCool,12
    pushad
    mov edx,OFFSET sfxCrash
    call PlaySfx
    popad
pcDone:
    ret
PlayCrash ENDP

; Stop the music and free the file ("bgm" is the name of the music)
MusicClose PROC
    pushad
    INVOKE mciSendStringA,ADDR mciStopCmd,0,0,0
    INVOKE mciSendStringA,ADDR mciCloseCmd,0,0,0
    popad
    ret
MusicClose ENDP

; No music at all (the race is over)
MusicStop PROC
    call MusicClose
    mov musicScene,0
    ret
MusicStop ENDP

; Menu music for the intro and the screens around the game. If it is already
MusicMenu PROC
    pushad
    cmp musicScene,1
    je mmDone
    call MusicClose
    mov musicScene,1
    cmp soundOn,0
    je mmDone
    INVOKE mciSendStringA,ADDR mciOpenMenu,0,0,0
    INVOKE mciSendStringA,ADDR mciPlayLoop,0,0,0
mmDone:
    popad
    ret
MusicMenu ENDP

; Race music: it always starts again from the beginning
MusicRace PROC
    pushad
    call MusicClose
    mov musicScene,2
    cmp soundOn,0
    je mrDone
    INVOKE mciSendStringA,ADDR mciOpenRace,0,0,0
    INVOKE mciSendStringA,ADDR mciPlayLoop,0,0,0
mrDone:
    popad
    ret
MusicRace ENDP

MusicPause PROC
    pushad
    cmp soundOn,0
    je mpDone
    INVOKE mciSendStringA,ADDR mciPauseCmd,0,0,0
mpDone:
    popad
    ret
MusicPause ENDP

MusicResume PROC
    pushad
    cmp soundOn,0
    je mresDone
    INVOKE mciSendStringA,ADDR mciResumeCmd,0,0,0
mresDone:
    popad
    ret
MusicResume ENDP

; M key: sound on <-> off. Switching on starts the music of the current scene.
ToggleSound PROC
    pushad
    xor soundOn,1
    cmp soundOn,0
    je tsOff
    movzx eax,musicScene
    mov musicScene,0
    cmp eax,1
    jne tsNotMenu
    call MusicMenu
    jmp tsDone
tsNotMenu:
    cmp eax,2
    jne tsDone
    call MusicRace
    jmp tsDone
tsOff:
    call MusicClose
tsDone:
    popad
    ret
ToggleSound ENDP

; EAX = row in, EAX = row out (or -100 if it is off the screen)
ClampLineRow PROC
    cmp eax,1
    jl clampOut
    cmp eax,28
    jg clampOut
    ret
clampOut:
    mov eax,-100
    ret
ClampLineRow ENDP

; Work out the lap number and the screen rows of the two lines
ComputeLines PROC
    mov eax,cDist[0]
    xor edx,edx
    mov ecx,LAP_UNITS
    div ecx
    mov lapIdx,eax

    mov eax,edx
    neg eax
    sar eax,3
    neg eax
    add eax,PLAYER_ROW+FINISH_OFF
    call ClampLineRow
    mov lineNew[0],eax

    mov eax,LAP_UNITS
    sub eax,edx
    sar eax,3
    neg eax
    add eax,PLAYER_ROW+FINISH_OFF
    call ClampLineRow
    mov lineNew[4],eax
    ret
ComputeLines ENDP

; DH = row. Checkered black/white strip across the inside of the road
DrawFinishRow PROC
    push esi
    mov dl,trackL
    inc dl
    call Gotoxy
    movzx esi,trackW
    sub esi,2
    mov bl,0
fCell:
    test bl,1
    jz fWhite
    mov eax,black+(black*16)
    jmp fPut
fWhite:
    mov eax,black+(white*16)
fPut:
    call SetTextColor
    mov al,' '
    call WriteChar
    inc bl
    dec esi
    jnz fCell
    pop esi
    ret
DrawFinishRow ENDP

; DH = row. Paint the road back (lane dividers included)
EraseFinishRow PROC
    push esi
    mov dl,trackL
    inc dl
    movzx esi,trackW
    sub esi,2
eCell:
    call EraseCell
    inc dl
    dec esi
    jnz eCell
    pop esi
    ret
EraseFinishRow ENDP

; Draw the finish / start lines that are on the screen now and remember their rows.
DrawLines PROC
    mov esi,0
dlLoop:
    mov eax,lineNew[esi*4]
    mov lineDrawn[esi*4],eax
    cmp eax,1
    jl dlSkip
    mov dh,al
    call DrawFinishRow
dlSkip:
    inc esi
    cmp esi,2
    jb dlLoop
    ret
DrawLines ENDP

; Player speed (W / S)
SpeedUp PROC
    cmp cSpeed[0],MAX_SPEED
    jge suDone
    inc cSpeed[0]
    call DrawHUD
suDone:
    ret
SpeedUp ENDP

; S key: the player drives slower (never below MIN_SPEED).
SpeedDown PROC
    cmp cSpeed[0],MIN_SPEED
    jle sdDone
    dec cSpeed[0]
    call DrawHUD
sdDone:
    ret
SpeedDown ENDP

; Countdown: a big 3 - 2 - 1 - GO! drawn with block letters in the
Countdown PROC
    mov esi,OFFSET glyph3
    mov eax,lightRed
    mov dl,57
    mov dh,9
    call DrawGlyph
    call PlayBeep
    mov eax,900
    call Delay
    mov dl,57
    mov dh,9
    mov ecx,6
    call EraseBlock

    mov esi,OFFSET glyph2
    mov eax,yellow
    mov dl,57
    mov dh,9
    call DrawGlyph
    call PlayBeep
    mov eax,900
    call Delay
    mov dl,57
    mov dh,9
    mov ecx,6
    call EraseBlock

    mov esi,OFFSET glyph1
    mov eax,lightGreen
    mov dl,57
    mov dh,9
    call DrawGlyph
    call PlayBeep
    mov eax,900
    call Delay
    mov dl,57
    mov dh,9
    mov ecx,6
    call EraseBlock

    call PlayGo
    mov esi,OFFSET glyphG
    mov eax,lightGreen
    mov dl,49
    mov dh,9
    call DrawGlyph
    mov esi,OFFSET glyphO
    mov eax,lightGreen
    mov dl,57
    mov dh,9
    call DrawGlyph
    mov esi,OFFSET glyphEx
    mov eax,lightGreen
    mov dl,65
    mov dh,9
    call DrawGlyph
    mov eax,700
    call Delay
    mov dl,49
    mov dh,9
    mov ecx,22
    call EraseBlock
    ret
Countdown ENDP

; Race loop: ReadKey does NOT wait, so the opponents keep
RaceLoop PROC
raceTop:
    mov dirMove,0
    call ReadKey
    jz noKey

    or al,20h
    cmp al,'x'
    je raceQuit
    cmp al,'a'
    jne notA
    mov dirMove,-1
    jmp noKey
notA:
    cmp al,'d'
    jne notD
    mov dirMove,1
    jmp noKey
notD:
    cmp al,'w'
    jne notW
    call SpeedUp
    jmp noKey
notW:
    cmp al,'s'
    jne notS
    call SpeedDown
    jmp noKey
notS:
    cmp al,'p'
    jne notP
    call GetMseconds
    push eax
    call MusicPause
    call PauseGame
    mov bl,al
    cmp bl,0
    je rlNoResume
    call MusicResume
rlNoResume:
    call GetMseconds
    pop edx
    sub eax,edx
    add raceStartMs,eax
    cmp bl,0
    je raceQuit
    jmp noKey
notP:
    cmp al,'m'
    jne noKey
    call ToggleSound

noKey:
    call UpdateWorld
    call UpdateTimer
    cmp raceOver,0
    jne raceFinished
    mov eax,40
    call Delay
    jmp raceTop

raceFinished:
    call FinishRace
    mov al,1
    ret

raceQuit:
    mov al,0
    ret
RaceLoop ENDP

; One frame of the game
UpdateWorld PROC
    mov itemChanged,0
    cmp crashCool,0
    jle noCrashCool
    dec crashCool
noCrashCool:

    inc speedTimer
    cmp speedTimer,40
    jb noVary
    mov speedTimer,0
    mov esi,1
varLoop:
    mov eax,3
    push esi
    call RandomRange
    pop esi
    dec eax
    add eax,baseSpeed[esi*4]
    cmp eax,1
    jge varOk
    mov eax,1
varOk:
    mov cSpeed[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb varLoop
noVary:

    cmp dirMove,0
    je advance
    movzx ebx,carX[0]
    add ebx,dirMove
    mov hitFlag,0

    movzx edx,trackL
    inc edx
    cmp ebx,edx
    jge leftOk
    mov ebx,edx
    mov hitFlag,1
leftOk:
    movzx edx,trackL
    movzx ecx,trackW
    add edx,ecx
    sub edx,4
    cmp ebx,edx
    jle rightOk
    mov ebx,edx
    mov hitFlag,1
rightOk:
    mov carX[0],bl
    cmp hitFlag,0
    je advance
    call HitBoundary

advance:
    call MoveOpponents

    mov esi,0
advLoop:
    mov eax,cSpeed[esi*4]
    cmp cSlow[esi*4],0
    jle notSlow
    cmp cBoost[esi*4],0
    jg effDone
    sar eax,1
    cmp eax,1
    jge effDone
    mov eax,1
    jmp effDone
notSlow:
    cmp cBoost[esi*4],0
    jle effDone
    add eax,4
effDone:
    cmp esi,0
    jne noFuelUse
    call BurnFuel
noFuelUse:
    add cDist[esi*4],eax
    cmp cSlow[esi*4],0
    jle noSlowTick
    dec cSlow[esi*4]
noSlowTick:
    cmp cBoost[esi*4],0
    jle noBoostTick
    dec cBoost[esi*4]
noBoostTick:
    inc esi
    cmp esi,NUM_CARS
    jb advLoop

    mov eax,fuel
    add eax,FUEL_SEG-1
    xor edx,edx
    mov ecx,FUEL_SEG
    div ecx
    cmp eax,lastFuelSeg
    je fuelBarSame
    mov lastFuelSeg,eax
    call DrawHUD
fuelBarSame:

    mov eax,cDist[0]
    cmp eax,TOTAL_UNITS
    jl notFinished
    mov raceOver,1
notFinished:

    call RecordFinishers

    call CheckItems
    call CheckCarCollisions

    mov esi,1
rowLoop:
    mov eax,cDist[esi*4]
    sub eax,cDist[0]
    sar eax,3
    neg eax
    add eax,PLAYER_ROW
    cmp eax,1
    jl rowOut
    cmp eax,27
    jle rowStore
rowOut:
    mov eax,-100
rowStore:
    mov newRow[esi*4],eax
    inc esi
    cmp esi,NUM_CARS
    jb rowLoop

    call ComputeLines
    mov eax,lapIdx
    cmp eax,lapsPaid
    jbe bonusDone
    add score,50
    inc lapsPaid
    call PlayLap
    call DrawHUD
bonusDone:
    mov eax,lapIdx
    inc eax
    cmp eax,TOTAL_LAPS
    jbe lapOk
    mov eax,TOTAL_LAPS
lapOk:
    cmp eax,curLap
    je lapSame
    mov curLap,eax
    call DrawHUD
lapSame:

    call UpdateMap

    mov changed,0
    mov scrollChanged,0
    mov eax,cDist[0]
    sar eax,3
    mov newScroll,eax
    cmp eax,scrollRow
    je scrollSame
    mov scrollChanged,1
    mov changed,1
scrollSame:
    cmp itemChanged,0
    je noItemChg
    mov changed,1
noItemChg:
    mov esi,0
chkLoop:
    movzx eax,carX[esi]
    movzx ebx,drawnX[esi]
    cmp eax,ebx
    jne markChanged
    mov eax,newRow[esi*4]
    cmp eax,drawnRow[esi*4]
    jne markChanged
    jmp nextChk
markChanged:
    mov changed,1
nextChk:
    inc esi
    cmp esi,NUM_CARS
    jb chkLoop

    mov esi,0
lnChk:
    mov eax,lineNew[esi*4]
    cmp eax,lineDrawn[esi*4]
    je lnNext
    mov changed,1
lnNext:
    inc esi
    cmp esi,2
    jb lnChk

    cmp changed,0
    je frameDone

    call SaveOldPositions
    mov eax,newScroll
    mov scrollRow,eax
    cmp scrollChanged,0
    je noDividers
    call DrawDividers
    call DrawGround
noDividers:
    call DrawLines
    call DrawItems
    call EraseOldLines
    call EraseOldItems
    call DrawAllCars
    call EraseOldCars

frameDone:
    ret
UpdateWorld ENDP

; Boundary touched: -5 points (never below 0), count the hit
HitBoundary PROC
    inc boundaryHits
    mov eax,slowFrames
    mov cSlow[0],eax
    mov eax,penEdge
    call SubScore
    call PlayCrash
    call DrawHUD
    ret
HitBoundary ENDP

END main