//=============================================================================
// UGoldPixelLight (Unreal 227): the per-pixel lighting options of the render device, for the Pixel Lighting pages (classic
// ENHANCEMENTS > Pixel Lighting, UT-style Mod > Pixel Lighting). Only the forks of the GPU renderers have them: XOpenGLDrvEX and
// AXOpenGLDrv (docs/XOPENGLDRVEX.md, docs/AXOPENGLDRV.md); they light per pixel on 64-bit Linux and Android. The options are the
// device's config settings, set as 227's own video page sets its renderer's (set ini:Engine.Engine.GameRenderDevice), and the
// device reads them every frame. Option 0 is the switch, 1 to 5 sliders.
//=============================================================================
class UGoldPixelLight extends Object
	abstract;

var string Names[6];
var float Mins[6], Maxs[6], Steps[6], Defaults[6];

// Does the active render device have the options? (Another device answers with an error text.)
static function bool Available(PlayerPawn P)
{
	local string S;

	if (P == None)
		return False;
	S = P.ConsoleCommand("get ini:Engine.Engine.GameRenderDevice PixelWrap");
	return (S != "") && (InStr("0123456789.", Left(S, 1)) >= 0);
}

static function bool Enabled(PlayerPawn P)
{
	return bool(P.ConsoleCommand("get ini:Engine.Engine.GameRenderDevice " $ default.Names[0]));
}

static function SetEnabled(PlayerPawn P, bool B)
{
	P.ConsoleCommand("set ini:Engine.Engine.GameRenderDevice " $ default.Names[0] $ " " $ B);
}

static function float Get(PlayerPawn P, int i)
{
	return float(P.ConsoleCommand("get ini:Engine.Engine.GameRenderDevice " $ default.Names[i]));
}

static function Set(PlayerPawn P, int i, float V)
{
	P.ConsoleCommand("set ini:Engine.Engine.GameRenderDevice " $ default.Names[i] $ " " $ FClamp(V, default.Mins[i], default.Maxs[i]));
}

static function SetDefaults(PlayerPawn P)
{
	local int i;

	SetEnabled(P, True);
	for (i = 1; i < 6; i++)
		Set(P, i, default.Defaults[i]);
}

defaultproperties
{
	Names(0)="PixelLighting"
	Names(1)="PixelWrap"
	Names(2)="PixelFill"
	Names(3)="PixelHemisphere"
	Names(4)="PixelHighlight"
	Names(5)="PixelIndirect"
	Maxs(1)=1.0
	Maxs(2)=0.5
	Maxs(3)=0.5
	Maxs(4)=2.0
	Maxs(5)=0.5
	Steps(1)=0.05
	Steps(2)=0.01
	Steps(3)=0.025
	Steps(4)=0.1
	Steps(5)=0.05
	Defaults(1)=0.8
	Defaults(2)=0.15
	Defaults(3)=0.175
	Defaults(4)=0.3
	Defaults(5)=0.15
}
