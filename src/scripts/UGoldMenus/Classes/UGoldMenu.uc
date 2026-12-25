//=============================================================================
// UGoldMenu (Unreal 227): a page of settings in the classic menus' style (the long green panel): rows with a value or a slider.
// Left and right change the selected row, Enter toggles or opens it. Every change is saved and applied at once.
//=============================================================================
class UGoldMenu extends UnrealLongMenu
	abstract;

var UGoldMenus Menus;
var string Values[26];
var float Slide[26];                    // the row's slider, 0..1; below 0: none
var localized string OpenText, MissingText;

function MenuInit()
{
	Super.MenuInit();
	Update();
}

// The page is shown: Values and Slide from the settings
function Update();

// The selected row, one step down or up
function bool Change(int Dir);

// Enter on the selected row
function bool Activate()
{
	return False;
}

function bool ProcessLeft()
{
	return Changed(Change(-1));
}

function bool ProcessRight()
{
	return Changed(Change(1));
}

function bool ProcessSelection()
{
	return Changed(Activate());
}

function bool Changed(bool bDone)
{
	if (bDone)
		Update();
	return bDone;
}

function string OnOff(bool B)
{
	if (B)
		return OnString;
	return OffString;
}

function SetValue(int Row, string V)
{
	Values[Row] = V;
	Slide[Row] = -1;
}

function SetSlider(int Row, float V, float Min, float Max, string Text)
{
	Values[Row] = Text;
	Slide[Row] = FClamp((V - Min) / (Max - Min), 0.0, 1.0);
}

// V moved one Step, to a multiple of it
static function float StepTo(float V, int Dir, float Step, float Min, float Max)
{
	return FClamp(Step * int(V / Step + 0.5 + Dir + 1000.0) - 1000.0 * Step, Min, Max);
}

// One decimal
static function string Dec(float V)
{
	local int N;

	N = int(V * 10 + 0.5);
	return (N / 10) $ "." $ (N - (N / 10) * 10);
}

static function string Pct(float V)
{
	return int(V * 100 + 0.5) $ "%";
}

function DrawMenu(Canvas Canvas)
{
	local int StartX, StartY, Spacing, i;

	DrawBackGround(Canvas, Canvas.ClipY < 250);
	Spacing = Clamp(0.04 * Canvas.ClipY, 11, 32);
	StartX = Max(40, 0.5 * Canvas.ClipX - 120);
	DrawTitle(Canvas);
	StartY = Max(36, 0.5 * (Canvas.ClipY - MenuLength * Spacing - 128));
	DrawList(Canvas, False, Spacing, StartX, StartY);
	for (i = 1; i <= MenuLength; i++)
	{
		if (Slide[i] >= 0)
		{
			SetFontBrightness(Canvas, i == Selection);
			DrawSlider(Canvas, StartX + 132, StartY + Spacing * (i - 1) + 1, int(Slide[i] * 1000), 0, 125);
			Canvas.Font = Canvas.MedFont;
			Canvas.Style = ERenderStyle.STY_Normal;
			Canvas.SetPos(StartX + 218, StartY + Spacing * (i - 1));
		}
		else
			Canvas.SetPos(StartX + 140, StartY + Spacing * (i - 1));
		SetFontBrightness(Canvas, i == Selection);
		Canvas.DrawText(Values[i], False);
	}
	Canvas.DrawColor = Canvas.Default.DrawColor;
	DrawHelpPanel(Canvas, StartY + MenuLength * Spacing, 228);
}

defaultproperties
{
	OpenText=""
	MissingText="not installed"
}
