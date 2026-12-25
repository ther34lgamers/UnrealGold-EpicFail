//=============================================================================
// UGoldMenus (Unreal 227): the classic Unreal menus (UnrealShare's, drawn by the HUD) beside 227's UT-style ones (UMenu), their size,
// and an ENHANCEMENTS page in them for the options of our additions. A console interaction (227's UWinInteraction, kept across
// map changes), started by the Mod menu's Menu Style entry (UGoldMenusItem) or, with 227's own classic console
// (UBrowser.UBrowserConsole, which has no Mod menu), by UGoldBrowserRoot.
//
//   bClassicMenus   Escape opens the classic menus, with 227's ordinary console (UMenu.UnrealConsole) and no restart
//   Percent         the classic menus' size: 0 AUTO, the original 640x480 proportions (screen height / 480, no narrower than 640);
//                   100 unscaled, 125, 150 ... up to what leaves 420 lines (UGoldMenuDraw pushes 227's canvas scale)
// Settings in the player's ini, [UGoldMenus.UGoldMenus].
//=============================================================================
class UGoldMenus extends UWinInteraction config(User);

const STEP = 25;
const P_CLASSIC = 1;
const P_BROWSER = 2;

var() config bool bClassicMenus;
var() config int Percent;

var transient float Wait;               // until Pending happens: 1 the classic menus open, 2 the server browser does
var transient int Pending;
var transient int MaxPercent;           // the largest step for the screen last drawn on
var localized string AutoText, ClassicText, UTText, EnhanceText, EnhanceHelp;

function Initialized()
{
	bRequestTick = True;
	bRequestInput = True;
	bRemoveAfterMapchange = False;
	HookClassicConsole();
}

// 227's classic console builds its own root window, without a Mod menu: UGoldBrowserRoot, the same window, also starts our additions
// (227 loads the root window named in its settings; the player's other choices there stay)
function HookClassicConsole()
{
	if (class'UBrowserConsole'.default.RootWindow ~= "UBrowser.UBrowserRootWindow" && Viewport != None && Viewport.Actor != None)
		Viewport.Actor.ConsoleCommand("set UBrowser.UBrowserConsole RootWindow UGoldMenus.UGoldBrowserRoot");
}

// 227's own classic console is running (then the menus are classic whatever bClassicMenus says)
function bool IsClassicConsole()
{
	return UBrowserConsole(Console) != None;
}

function bool IsClassic()
{
	return bClassicMenus || IsClassicConsole();
}

function SetClassic(bool bClassic)
{
	bClassicMenus = bClassic;
	SaveConfig();
}

function Tick(float Delta)
{
	local PlayerPawn P;
	local UGoldMenuDraw D;

	if (Viewport == None)
		return;
	P = Viewport.Actor;
	if (P == None || P.bDeleteMe)
		return;
	D = UGoldMenuDraw(P.FindInteraction(class'UGoldMenuDraw'));
	if (D == None)
		D = Attach(P);
	D.Menus = Self;
	if (Pending != 0)
	{
		Wait -= Delta;
		if (Wait <= 0)
			DoPending();
	}
	// UPakHUD closes the first menu without telling the console, which then would keep waiting for menu keys
	if (Console.IsInState('Menuing') && !P.bShowMenu)
		Console.GotoState('');
	if (bClassicMenus && Console.bQuickKeyEnable && Console.IsInState('UWindow') && !IsClassicConsole())
		TakeLoadWindow(P);
}

// After a death in single player 227 opens its load window (UMenu): with the classic menus, their load menu instead
function TakeLoadWindow(PlayerPawn P)
{
	local UWindowWindow W;

	if (Console.Root == None || UnrealHUD(P.myHUD) == None)
		return;
	W = Console.Root.FindChildWindow(class'UMenuLoadGameWindow');
	if (W == None || !W.bWindowVisible)
		return;
	W.HideWindow();
	Console.CloseUWindow();
	P.bSpecialMenu = True;
	P.SpecialMenu = class'UnrealLoadMenu';
	Later(P_CLASSIC);
}

// From one kind of menu to the other: after a moment of play. 227 shows or hides the pointer only when it takes or lets go of the mouse,
// so a direct change would leave the pointer (and the Android app's controls) as they were.
function Later(int What)
{
	Pending = What;
	Wait = 0.25;
}

function DoPending()
{
	local int What;
	local UMenuRootWindow R;
	local UMenuMultiplayerMenu MP;

	What = Pending;
	Pending = 0;
	if (What == P_CLASSIC)
	{
		OpenClassic();
		return;
	}
	R = UMenuRootWindow(Console.Root);
	if (R == None || R.MenuBar == None)
		return;
	MP = UMenuMultiplayerMenu(R.MenuBar.Multiplayer);
	if (MP == None)
		return;
	Console.bQuickKeyEnable = False;        // (the quick mode shows only windows made for it)
	Console.LaunchUWindow();
	R.bUWindowActive = True;                // (else the pages the browser hides while it is made close UWindow again)
	MP.bOpenLAN = False;
	MP.bOpenLocation = False;
	MP.LoadUBrowser();
}

// (a transient object, as UGoldPadInput's: saved games leave it out and do not need this package)
function UGoldMenuDraw Attach(PlayerPawn P)
{
	local UGoldMenuDraw N;

	N = new(P.Outer, 'None', RF_Transient) class'UGoldMenuDraw';
	N.PlayerOwner = P;
	N.NextInteraction = P.LocalInteractions;
	P.LocalInteractions = N;
	N.Initialized();
	return N;
}

// Escape, and pad buttons bound to the menu (ShowMenu), open the menus of the chosen style.
function bool KeyEvent(byte Key, byte Action, float Delta)
{
	if (Action != 1)
		return False;
	if (Key == 27)
		return !Console.bLocked && bClassicMenus && !IsClassicConsole() && OpenClassic();
	if (((Key >= 200 && Key < 216) || (Key >= 240 && Key < 244)) && !IsClassic() && IsMenuButton(Key))
	{
		if (!Console.bLocked)
		{
			Console.bQuickKeyEnable = False;
			Console.LaunchUWindow();
		}
		return True;
	}
	return False;
}

function bool IsMenuButton(byte Key)
{
	if (Viewport == None || Viewport.Actor == None)
		return False;
	return InStr(Caps(Viewport.Actor.ConsoleCommand("KEYBINDING" @ Viewport.Actor.ConsoleCommand("KEYNAME" @ Key))), "SHOWMENU") == 0;
}

// The classic menus for the player's HUD, if it has them
function bool OpenClassic()
{
	local PlayerPawn P;

	if (Viewport == None || Console.CustomUMenu != None)
		return False;
	P = Viewport.Actor;
	if (P == None || UnrealHUD(P.myHUD) == None)
		return False;
	if (P.myHUD.IsA('UPakHUD'))
	{
		if (bool(P.myHUD.GetPropertyText("bNoMenu")))
			return False;
		P.myHUD.SetPropertyText("bCheck", "True");         // (it would close the first menu again)
	}
	P.ShowMenu();
	return True;
}

// A page after M (M stays its parent)
function Open(Menu M, class<Menu> PageClass)
{
	local Menu N;

	N = M.Spawn(PageClass, M.Owner);
	if (N == None)
		return;
	N.ParentMenu = M;
	N.PlayerOwner = M.PlayerOwner;
	if (UGoldMenu(N) != None)
		UGoldMenu(N).Menus = Self;
	HUD(M.Owner).MainMenu = N;
	N.PlayEnterSound();
	N.MenuInit();
}

// The server browser, as UMenu's Multiplayer > Find Internet Games opens it
function bool OpenBrowser(Menu M)
{
	local UMenuRootWindow R;

	R = UMenuRootWindow(Console.Root);
	if (R == None || R.MenuBar == None || UMenuMultiplayerMenu(R.MenuBar.Multiplayer) == None)
		return False;
	M.ExitAllMenus();
	Later(P_BROWSER);
	return True;
}

// ---- the menus' size ----

// (227 hands the HUD a canvas already scaled by its HUD Scale, 2 in some of its settings templates: the screen is what counts, and
// the menus' scale replaces the HUD's)
function float Factor(Canvas C)
{
	local float F, Big, X, Y;

	X = C.ClipX * C.ScaleFactor;
	Y = C.ClipY * C.ScaleFactor;
	Big = FMin(Y / 420.0, X / 540.0);
	MaxPercent = Max(100, STEP * int(Big * 100.0 / STEP));
	if (Percent <= 0)
		F = FMin(Y / 480.0, X / 640.0);
	else
		F = FMin(Percent / 100.0, Big);
	return FMax(F, 1.0);
}

// AUTO, 100%, 125%, ... the largest, AUTO again
function ChangeSize(int Dir)
{
	local int P, Biggest;

	Biggest = Max(100, MaxPercent);
	P = Min(Percent, Biggest);
	if (Dir > 0)
	{
		if (P <= 0)
			P = 100;
		else if (P >= Biggest)
			P = 0;
		else
			P = Min(P + STEP, Biggest);
	}
	else
	{
		if (P <= 0)
			P = Biggest;
		else if (P <= 100)
			P = 0;
		else
			P = Max(P - STEP, 100);
	}
	Percent = P;
	SaveConfig();
}

function string SizeText()
{
	if (Percent <= 0)
		return AutoText;
	return Min(Percent, Max(100, MaxPercent)) $ "%";
}

// The window's Defaults button (keep the same as defaultproperties)
function SetDefaults()
{
	bClassicMenus = False;
	Percent = 0;
	SaveConfig();
}

defaultproperties
{
	Percent=0
	MaxPercent=100
	AutoText="Auto"
	ClassicText="Classic"
	UTText="UT-style"
	EnhanceText="ENHANCEMENTS"
	EnhanceHelp="Hit enter for the menu style and size, the gamepad, the materials and the pixel lighting."
}
