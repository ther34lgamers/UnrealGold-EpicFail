//=============================================================================
// UGoldMenusClientWindow (Unreal 227): the Menu Style page of the UT-style menus. Changes are saved in the player's ini and hold from the
// next time a menu is opened.
//=============================================================================
class UGoldMenusClientWindow extends UMenuPageWindow;

var UGoldMenus Menus;
var bool bInitialized;
var float ControlOffset;

var UWindowComboControl StyleCombo, SizeCombo;
var UMenuLabelControl Note1, Note2;
var UWindowSmallButton OpenButton, DefaultsButton;

var localized string StyleText, StyleHelp, SizeText, SizeHelp, Note1Text, Note2Text, OpenText, OpenHelp, DefaultsText, DefaultsHelp;

function Created()
{
	Super.Created();
	Menus = UGoldMenus(Root.Console.FindInteraction(class'UGoldMenus', True));
	ControlOffset = 8;
	StyleCombo = AddCombo(StyleText, StyleHelp);
	StyleCombo.AddItem(Menus.UTText, "0");
	StyleCombo.AddItem(Menus.ClassicText, "1");
	SizeCombo = AddCombo(SizeText, SizeHelp);
	FillSizes();
	Note1 = AddNote(Note1Text);
	Note2 = AddNote(Note2Text);
	ControlOffset += 6;
	OpenButton = AddButton(OpenText, OpenHelp);
	DefaultsButton = AddButton(DefaultsText, DefaultsHelp);
	LoadSettings();
}

function UWindowComboControl AddCombo(string Text, string Help)
{
	local UWindowComboControl C;

	C = UWindowComboControl(CreateControl(class'UWindowComboControl', 10, ControlOffset, 200, 1));
	C.SetText(Text);
	C.SetHelpText(Help);
	C.SetFont(F_Normal);
	C.SetEditable(False);
	C.SetButtons(True);
	C.Align = TA_Left;
	ControlOffset += 24;
	return C;
}

function UMenuLabelControl AddNote(string Text)
{
	local UMenuLabelControl L;

	L = UMenuLabelControl(CreateWindow(class'UMenuLabelControl', 10, ControlOffset, 200, 1));
	L.SetText(Text);
	L.SetFont(F_Normal);
	ControlOffset += 16;
	return L;
}

function UWindowSmallButton AddButton(string Text, string Help)
{
	local UWindowSmallButton B;

	B = UWindowSmallButton(CreateControl(class'UWindowSmallButton', 10, ControlOffset, 64, 16));
	B.SetText(Text);
	B.SetHelpText(Help);
	ControlOffset += 22;
	return B;
}

// AUTO, 100%, 125% ... the largest for this screen
function FillSizes()
{
	local int P, Biggest;

	Biggest = Max(100, 25 * int(FMin(Root.RealHeight / 420.0, Root.RealWidth / 540.0) * 4));
	Menus.MaxPercent = Biggest;
	SizeCombo.AddItem(Menus.AutoText, "0");
	for (P = 100; P <= Biggest; P += 25)
		SizeCombo.AddItem(P $ "%", string(P));
}

function AfterCreate()
{
	DesiredWidth = 300;
	DesiredHeight = ControlOffset;
}

function BeforePaint(Canvas C, float X, float Y)
{
	local float W, Right;

	Super.BeforePaint(C, X, Y);
	W = WinWidth - 20;
	Right = FMin(150, W * 0.45);
	StyleCombo.SetSize(W, 1);
	StyleCombo.EditBoxWidth = Right;
	SizeCombo.SetSize(W, 1);
	SizeCombo.EditBoxWidth = Right;
	Note1.SetSize(W, 1);
	Note2.SetSize(W, 1);
	OpenButton.AutoWidth(C);
	OpenButton.WinLeft = WinWidth - 10 - OpenButton.WinWidth;
	DefaultsButton.AutoWidth(C);
	DefaultsButton.WinLeft = WinWidth - 10 - DefaultsButton.WinWidth;
}

function LoadSettings()
{
	bInitialized = False;
	StyleCombo.SetSelectedIndex(int(Menus.bClassicMenus));
	SizeCombo.SetValue(Menus.SizeText(), string(Menus.Percent));
	bInitialized = True;
}

function Notify(UWindowDialogControl C, byte E)
{
	Super.Notify(C, E);
	if (!bInitialized || Menus == None)
		return;
	if (E == DE_Click && C == DefaultsButton)
	{
		Menus.SetDefaults();
		LoadSettings();
	}
	else if (E == DE_Click && C == OpenButton)
	{
		Root.Console.CloseUWindow();
		Menus.Later(1);
	}
	else if (E == DE_Change && C == StyleCombo)
		Menus.SetClassic(StyleCombo.GetValue2() == "1");
	else if (E == DE_Change && C == SizeCombo)
	{
		Menus.Percent = int(SizeCombo.GetValue2());
		Menus.SaveConfig();
	}
}

defaultproperties
{
	StyleText="Escape opens"
	StyleHelp="UT-style: these windows. Classic: Unreal's original full-screen menus (keyboard or gamepad)."
	SizeText="Classic menu size"
	SizeHelp="Auto: the original 640x480 proportions on any screen."
	Note1Text="In the classic menus, Enhancements > Menu Style"
	Note2Text="switches back."
	OpenText="Open the classic menus"
	OpenHelp="Closes this window and shows the classic menus now."
	DefaultsText="Defaults"
	DefaultsHelp="Every setting on this page back to its default."
}
