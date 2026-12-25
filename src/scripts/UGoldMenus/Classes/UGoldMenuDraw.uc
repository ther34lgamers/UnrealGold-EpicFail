//=============================================================================
// UGoldMenuDraw (Unreal 227): the local player's half of UGoldMenus. While a classic menu is up it draws it in the HUD's place, through
// 227's canvas scale (the menus lay themselves out for a smaller screen and everything they draw is enlarged), puts the ENHANCEMENTS
// row into the main menu's list before QUIT (the menu object's own list: no class of the game changes), and answers Enter on that row.
// A transient object, attached by UGoldMenus on every map.
//=============================================================================
class UGoldMenuDraw extends UGoldPadMenuHook;

var transient UGoldMenus Menus;

event bool PostRender(Canvas C)
{
	local UnrealHUD H;
	local float F, X, Y;

	if (Menus == None || PlayerOwner == None || !PlayerOwner.bShowMenu)
		return False;
	H = UnrealHUD(PlayerOwner.myHUD);
	if (H == None)
		return False;
	// the HUD would make the menu while drawing it, unscaled and without the row: one wrong frame (UPakHUD has rules of its own)
	if (H.MainMenu == None && !H.IsA('UPakHUD'))
		H.CreateMenu();
	if (H.MainMenu == None || H.MainMenu.bDeleteMe)
		return False;
	Extend(H.MainMenu);
	F = Menus.Factor(C);
	if (Abs(F - C.ScaleFactor) < 0.01)
		return False;
	X = C.ClipX;
	Y = C.ClipY;
	H.HUDSetup(C);
	C.PushCanvasScale(F, True);
	H.DisplayMenu(C);
	if (H.MainMenu != None)
		DrawHiddenHelp(C, H.MainMenu);
	C.PopCanvasScale();
	C.SetOrigin(0, 0);
	C.SetClip(X, Y);
	return True;
}

// The ENHANCEMENTS row: before QUIT in the main menu (Unreal's and Return to Na Pali's; not the shareware's, which has a sixth row)
function Extend(Menu M)
{
	if (UnrealMainMenu(M) == None || UnrealMainMenu(M).bShareware || M.MenuLength != 5)
		return;
	M.MenuList[6] = M.MenuList[5];
	M.HelpMessage[6] = M.HelpMessage[5];
	M.MenuList[5] = Menus.EnhanceText;
	M.HelpMessage[5] = Menus.EnhanceHelp;
	M.MenuLength = 6;
}

// The Options and Audio/Video pages have 20 rows: with few lines their help text has no room under them. It goes beside the panel.
function DrawHiddenHelp(Canvas C, Menu M)
{
	local int Spacing, StartY;
	local float XL, YL, OldX, OldY, W;

	if (UnrealOptionsMenu(M) != None)
		Spacing = Clamp(0.04 * C.ClipY, 11, 32);
	else if (UnrealVideoMenu(M) != None)
		Spacing = Clamp(0.04 * C.ClipY, 16, 32);
	else
		return;
	StartY = Max(36, 0.5 * (C.ClipY - M.MenuLength * Spacing - 128));
	W = 0.5 * C.ClipX - 150;
	if (C.ClipY >= 92 + StartY + M.MenuLength * Spacing || W < 100 || M.Selection < 1 || M.Selection > 20)
		return;
	OldX = C.ClipX;
	OldY = C.ClipY;
	C.bCenter = False;
	C.Font = C.MedFont;
	C.Style = 1;
	C.DrawColor.R = 255;
	C.DrawColor.G = 255;
	C.DrawColor.B = 255;
	C.SetOrigin(10, 0);
	C.SetClip(W, OldY);
	C.StrLen(M.HelpMessage[M.Selection], XL, YL);
	C.SetPos(0, OldY - YL - 12);
	C.DrawText(M.HelpMessage[M.Selection], False);
	C.SetOrigin(0, 0);
	C.SetClip(OldX, OldY);
}

event bool KeyEvent(Actor.EInputKey Key, Actor.EInputAction Action, float Delta)
{
	return Action == IST_Press && int(Key) == 13 && MenuKey(13);
}

// Enter on the rows that are ours
function bool MenuKey(byte K)
{
	local Menu M;

	if (K != 13 || Menus == None || PlayerOwner == None || !PlayerOwner.bShowMenu || PlayerOwner.myHUD == None
		|| !Menus.Console.IsInState('Menuing'))
		return False;
	M = PlayerOwner.myHUD.MainMenu;
	if (UnrealMainMenu(M) != None && M.MenuLength == 6 && M.Selection == 5 && M.MenuList[5] == Menus.EnhanceText)
	{
		Menus.Open(M, class'UGoldEnhanceMenu');
		return True;
	}
	// the classic multiplayer menu: 227's classic console opens the server browser and the player page with the 3D model from it, any
	// other console 1998's pages; with the classic menus on 227's ordinary console, the new ones as well
	if (M != None && M.Class == class'UnrealMultiPlayerMenu' && !Menus.IsClassicConsole())
	{
		if (M.Selection == 1)
			return Menus.OpenBrowser(M);
		if (M.Selection == 3)
		{
			Menus.Open(M, class'UnrealMultiplayerMeshMenu');
			return True;
		}
	}
	return False;
}

defaultproperties
{
	bPostRender=True
	bKeyEvent=True
}
