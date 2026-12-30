/*
 * "Unreal Gold.exe": the launcher of the Windows release zips (scripts/package-desktop.sh), built twice: for the 32-bit
 * engine (windows-x86) and, with UGOLD_X64, for the 64-bit one (windows-x64). The zip holds our files only (payload\), none of OldUnreal's.
 *
 * The first start (packaging/setup/ousetup.c, OuEnsure) asks for the player's Unreal Gold folder with a folder browser (the one with Maps,
 * Music, Sounds, Textures; remembered in %LOCALAPPDATA%\UnrealGold-227), downloads OldUnreal's 227k_15 patch from github.com/OldUnreal,
 * checks its SHA-256, installs it into that folder as OldUnreal's installer does (its Maps, Textures, Sounds and Music are the patch's
 * newer ones), lays payload\ over it, takes OpenGLDrv out (XOpenGLDrv, our build of 227k's, is the OpenGL renderer) and deletes the
 * download, in a window that shows each step. Later starts compare the stamp (OldUnreal-port-setup.txt in the game folder) and go on:
 * a settings file that still names OpenGLDrv is corrected, then System[64]\Unreal.exe starts with the arguments given.
 *
 * RecompLauncher (recomplauncher.json) runs "--prepare --game-dir=<folder>" once, without a window (OuPrepare): the game is then set up
 * in the data folder it gives, from a copy of the player's files and OldUnreal's patch, downloaded after the player's tick. Play starts that
 * one and waits for it to end. Without RecompLauncher and without --prepare nothing of this applies.
 */
#define WIN32_LEAN_AND_MEAN
#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ousetup.h"
#include "ou-manifest.h"
#ifndef PORT_ID
#define PORT_ID L"dev"
#endif
#define TITLE L"Unreal Gold"
#ifdef UGOLD_X64
#define BINDIR L"System64"
#else
#define BINDIR L"System"
#endif

static int Fail(const WCHAR* Text) { MessageBoxW(NULL, Text, TITLE, MB_OK | MB_ICONEXCLAMATION); return 1; }

/* Unreal Gold's own files: Maps\Vortex2.unr and Sounds\AmbAncient.uax (CD, GOG and Steam installs alike) */
static BOOL IsGameFolder(const WCHAR* Dir)
{
	WCHAR M[MAX_PATH], S[MAX_PATH];
	OuJoin(M, Dir, L"Maps"); OuJoin(S, Dir, L"Sounds");
	return M[0] && S[0] && OuExists(M, L"Vortex2.unr") && OuExists(S, L"AmbAncient.uax") && OuExists(Dir, L"Textures");
}

static BOOL StartsWithI(const WCHAR* S, const WCHAR* P) { return !_wcsnicmp(S, P, lstrlenW(P)); }
static BOOL EndsWithI(const WCHAR* S, const WCHAR* P) { int a = lstrlenW(S), b = lstrlenW(P); return a >= b && !_wcsicmp(S + a - b, P); }

/* What of the patch is unpacked: not the other engine, not OpenGLDrv (XOpenGLDrv takes its place), not UnrealEd's resources. */
static const WCHAR* MapEntry(const WCHAR* Name, void* User, WCHAR* Buf)
{
	const WCHAR* Base = wcsrchr(Name, L'/'); Base = Base ? Base + 1 : Name;
	(void)User; (void)Buf;
	if (StartsWithI(Base, L"OpenGLDrv.")) return NULL;
	if (StartsWithI(Name, L"System/editorres/") || StartsWithI(Name, L"System64/editorres/")) return NULL;
#ifdef UGOLD_X64
	/* System keeps the packages and texts: its 32-bit engine (the programs and libraries beside them) is not wanted */
	if (StartsWithI(Name, L"System/") && !wcschr(Name + 7, L'/') && (EndsWithI(Name, L".exe") || EndsWithI(Name, L".dll"))) return NULL;
#else
	if (StartsWithI(Name, L"System64/") || !_wcsicmp(Name, L"System64")) return NULL;
#endif
	return Name;
}

/* ---- OpenGLDrv out of a settings text (scripts/drop-opengl.sh, the same four changes) */
static char* ReadAll(const WCHAR* Path, DWORD* Len)
{
	HANDLE H = CreateFileW(Path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL); DWORD Sz, N; char* B;
	if (H == INVALID_HANDLE_VALUE) return NULL;
	Sz = GetFileSize(H, NULL); B = (char*)HeapAlloc(GetProcessHeap(), 0, (size_t)Sz * 2 + 256);
	if (!B || !ReadFile(H, B, Sz, &N, NULL)) { CloseHandle(H); return NULL; }
	CloseHandle(H); B[N] = 0; *Len = N; return B;
}
static BOOL WriteAll(const WCHAR* Path, const char* B, DWORD Len)
{
	HANDLE H; DWORD N;
	SetFileAttributesW(Path, FILE_ATTRIBUTE_NORMAL);
	H = CreateFileW(Path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
	if (H == INVALID_HANDLE_VALUE) return FALSE;
	WriteFile(H, B, Len, &N, NULL); CloseHandle(H); return N == Len;
}
/* Takes the text in In and writes the changed text to Out; returns whether it differs. dropSection: also the [OpenGLDrv...] section and the alternatives in comments. */
static BOOL FixText(const char* In, char* Out, BOOL Templates)
{
	const char* P = In; char* O = Out; BOOL InGl = FALSE;
	static const char From[] = "=OpenGLDrv.OpenGLRenderDevice", To[] = "=XOpenGLDrv.XOpenGLRenderDevice";
	while (*P)
	{
		const char* E = strchr(P, '\n'); size_t L = E ? (size_t)(E - P) + 1 : strlen(P); BOOL Drop = FALSE;
		if (Templates)
		{
			if (*P == '[') InGl = !_strnicmp(P, "[OpenGLDrv.OpenGLRenderDevice]", 30);
			if (InGl) Drop = TRUE;
			else if (*P == ';' && (!_strnicmp(P, ";GameRenderDevice=", 18) || !_strnicmp(P, ";WindowedRenderDevice=", 22)) && (strstr(P, "OpenGLDrv.") && strstr(P, "OpenGLDrv.") < P + L)) Drop = TRUE;
			else if (!_strnicmp(P, ";XOpenGLDrv.XOpenGLRenderDevice new OpenGL 3.3 rendev.", 51)) Drop = TRUE;
		}
		if (!Drop)
		{
			size_t I = 0;
			while (I < L)
			{
				if (!_strnicmp(P + I, From, sizeof(From) - 1)) { memcpy(O, To, sizeof(To) - 1); O += sizeof(To) - 1; I += sizeof(From) - 1; }
				else *O++ = P[I++];
			}
		}
		P += L;
	}
	*O = 0;
	return strcmp(In, Out) != 0;
}
static void FixFile(const WCHAR* Dir, const WCHAR* Name, BOOL Templates)
{
	WCHAR P[MAX_PATH]; DWORD Len; char *In, *Out;
	OuJoin(P, Dir, Name); if (!P[0]) return;
	In = ReadAll(P, &Len); if (!In) return;
	Out = (char*)HeapAlloc(GetProcessHeap(), 0, (size_t)Len * 2 + 256);
	if (Out && FixText(In, Out, Templates)) WriteAll(P, Out, (DWORD)strlen(Out));
	if (Out) HeapFree(GetProcessHeap(), 0, Out);
	HeapFree(GetProcessHeap(), 0, In);
}

/* after the engine is unpacked and our files are over it: the ini templates name XOpenGLDrv instead of OpenGLDrv */
static BOOL Patch(const WCHAR* Target, WCHAR* Err)
{
	static const WCHAR* Dirs[] = { L"System", L"System64" }; static const WCHAR* Files[] = { L"Default.ini", L"DefaultUnrealED.ini" };
	int D, F, N = 0;
	(void)Err;
	for (D = 0; D < 2; D++)
	{
		WCHAR Dir[MAX_PATH]; OuJoin(Dir, Target, Dirs[D]); if (!Dir[0]) continue;
		for (F = 0; F < 2; F++) { FixFile(Dir, Files[F], TRUE); OuUiProgress(++N * 25, NULL); }
	}
	return TRUE;
}

/* the setup step's end: Unreal.ini as the engine makes it at its first start (a copy of Default.ini), so that a launcher can write settings into it */
static void MakeSettings(const WCHAR* Target)
{
	WCHAR Bin[MAX_PATH], From[MAX_PATH], To[MAX_PATH];
	OuJoin(Bin, Target, BINDIR); if (!Bin[0]) return;
	OuJoin(From, Bin, L"Default.ini"); OuJoin(To, Bin, L"Unreal.ini");
	/* (FirstRun: the engine's version, as its video setup leaves it. The launcher has the renderer setting, so Play opens the game and not that setup) */
	if (From[0] && To[0] && CopyFileW(From, To, TRUE)) WritePrivateProfileStringW(L"FirstRun", L"FirstRun", L"227", To);
	FixFile(Bin, L"Unreal.ini", FALSE);
	OuJoin(To, Target, L"Save"); if (To[0]) OuMakeDirs(To);        /* (the player's own folder has one) */
}
/* past a leading --game-dir=... (this program's, not the engine's) */
static const WCHAR* SkipGameDir(const WCHAR* C)
{
	while (!wcsncmp(C + (*C == L'"'), L"--game-dir=", 11))
	{
		BOOL Q = FALSE;
		for (; *C && (Q || (*C != L' ' && *C != L'\t')); C++) if (*C == L'"') Q = !Q;
		while (*C == L' ' || *C == L'\t') C++;
	}
	return C;
}

static const WCHAR* ExtraArgs(void)
{
	const WCHAR* C = GetCommandLineW();
	if (*C == L'"') { C++; while (*C && *C != L'"') C++; if (*C) C++; }
	else while (*C && *C != L' ' && *C != L'\t') C++;
	while (*C == L' ' || *C == L'\t') C++;
	return C;
}

int WINAPI wWinMain(HINSTANCE Inst, HINSTANCE Prev, LPWSTR CmdLine, int Show)
{
	static WCHAR Cmd[32768]; WCHAR Root[MAX_PATH], Bin[MAX_PATH], Exe[MAX_PATH]; OuGame G; STARTUPINFOW Si; PROCESS_INFORMATION Pi; const WCHAR* Args = ExtraArgs();
	WCHAR Data[MAX_PATH]; BOOL Launcher = OuLauncherData(Data); DWORD Code = 0;
	ZeroMemory(&G, sizeof(G));
	G.AppName = TITLE; G.AppId = L"UnrealGold-227"; G.Engine = OuFind(L"227k-windows"); G.EngineWhat = L"OldUnreal's Unreal 227k_15 patch";
	G.Map = MapEntry; G.OwnFolder = FALSE; G.IsGameFolder = IsGameFolder; G.GameHint = L"the one with Maps, Music, Sounds and Textures";
	G.PayloadDir = L"payload"; G.PayloadId = PORT_ID; G.Patch = Patch; G.StampFile = L"OldUnreal-port-setup.txt";
	if (!G.Engine) return Fail(L"This program has no download for 227k.");
	if (OuHasArg(L"--prepare")) return OuPrepare(&G, MakeSettings);
	if (Launcher) { if (!OuPrepared(&G, Root)) return 20; Args = SkipGameDir(Args); }
	else if (!OuEnsure(&G, Root)) return 1;
	OuJoin(Bin, Root, BINDIR); OuJoin(Exe, Bin, L"Unreal.exe");
	if (!Bin[0] || !Exe[0]) return Fail(L"This folder's path is too long: move the game to a shorter one.");
	if (!OuExists(Bin, L"Unreal.exe")) return Fail(L"Unreal.exe is not in the game folder. Delete OldUnreal-port-setup.txt in it and start again to set it up again.");
	/* settings from an earlier Unreal that name OpenGLDrv (which this package does not have) would stop the engine at its start */
	FixFile(Bin, L"Unreal.ini", FALSE);
	wsprintfW(Cmd, L"\"%s\" %s", Exe, Args);
	ZeroMemory(&Si, sizeof(Si)); Si.cb = sizeof(Si);
	if (!CreateProcessW(NULL, Cmd, NULL, NULL, FALSE, 0, NULL, Bin, &Si, &Pi)) return Fail(L"Could not start Unreal.exe.");
	if (Launcher) { WaitForSingleObject(Pi.hProcess, INFINITE); GetExitCodeProcess(Pi.hProcess, &Code); }      /* (it follows this program: play time, crashes) */
	CloseHandle(Pi.hThread); CloseHandle(Pi.hProcess);
	return (int)Code;
}
