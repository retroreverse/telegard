{ External door setup and DOS handoff. }
unit Doors;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, Fossil;

procedure ShowDoorBanner(Title: String);
procedure RestoreAfterDoor;
procedure DoDoorFunc(Kind: Char; Command: astr);
function expandcmd(Command: astr): astr;
procedure write_chain_txt(Flag: Boolean);
procedure write_door_sys(Flag: Boolean);
procedure write_dorinfo1_def(UseRealName: Boolean);
procedure write_pcboard_sys(Flag: Boolean);

function DropFileBaud: astr;
function DropFileMinutes: astr;
type
  PCBoardFlag = array[1..2] of Char;

var
  SavedScreen: ScreenRec;  { Working ScreenRec record }
  SavedAttr: Byte;  { Text attributes to restore }
  SavedX, SavedY: Word;  { Saved x and saved y }
  BannerShown: Boolean;  { Banner shown flag }


procedure shelldos(Online, Swap: Boolean; Command, WorkDir, Banner: String; var ErrorLevel: Integer);

implementation

uses
  MSGBASE, Common1, CUser, Crt, Dos, FileQue, Spawno, TimeJunk,
  DosFile;

const
  SwapNames: array[0..2] of String[4] = ('disk', 'XMS', 'EMS');

{ Unit-private door screen state; the saved screen is overlay data at DS:A61E. }

{$I+}
{ Show door banner and update BannerShown. }
procedure ShowDoorBanner(Title: String);
begin
  BannerShown := False;
  if Title <> '' then
  begin
    BannerShown := True;
    SavedX := WhereX;
    SavedY := WhereY;
    if (Hi(WindMax) - Hi(WindMin) + 1 <> ScreenRows) and SystemSettings.IsTopWindow then
      SavedY := SavedY + getwindysize(SystemSettings.CurWindow);
    SavedAttr := TextAttr;
    SaveClearScreen(SavedScreen);
    ClrScr;
    lcolor(31);
    ClrEol;
    if Length(Title) > 79 then Title := Copy(Title, 1, 76) + ' . . .';
    Write(Title);
    lcolor(7);
    WriteLn;
  end
  else if SystemSettings.CurWindow <> 0 then sclearwindow;
end;

{ Restore after door using RestoreScreen. }
procedure RestoreAfterDoor;
begin
  if BannerShown then
  begin
    ClrScr;
    RestoreScreen(SavedScreen);
    GotoXY(SavedX, SavedY);
    TextAttr := SavedAttr;
    topscr;
  end
  else if SystemSettings.CurWindow <> 0 then schangewindow(True, SystemSettings.CurWindow);
end;

{ Transfer control to the DOS command interpreter. }
procedure shelldos(Online, Swap: Boolean; Command, WorkDir, Banner: String; var ErrorLevel: Integer);
var
  TempFile: Text;  { File opened using doorbatch }
  SavedDirectory, Interpreter, SwapDirectory: String;  { Saved directory, interpreter and swap directory for shelldos }
  FossilStatus, Baud, SwapType: Integer;  { Fossil status, baud and swap type for shelldos }

  { Show swap status using cstrl. }
  procedure ShowSwapStatus;
  begin
    WriteLn('Swapping ' + aonoff(Swap, 'to ' + SwapNames[SwapType], 'is DISABLED') +
      ' (' + cstrl(MemAvailK) + ',' +
      cstrl(freek(exdrv(SwapDirectory))) + 'K) . . .');
    if Swap and (SwapType = 0) then WriteLn('   Swap image ' + SwapDirectory);
    WriteLn('      Command "' + Interpreter + ' ' + Command + '"');
  end;

  { Change shell directory using ChDir. }
  procedure ChangeShellDirectory(Directory: String);
  begin
    if Pos(':', Directory) > 0 then
    begin
      ChDir(Copy(Directory, 1, Pos(':', Directory)));
      Delete(Directory, 1, Pos(':', Directory));
    end;
    while (Length(Directory) > 0) and (Directory[Length(Directory)] = '\') do
      Delete(Directory, Length(Directory), 1);
    ChDir(Directory);
  end;

begin
  NoSound;
  if Banner = '' then Banner := Command;
  ShowDoorBanner(Banner);
  if not Config.SwapShell then Swap := False;
  if Online then
  begin
    Assign(TempFile, doorbatch);
    Rewrite(TempFile);
    WriteLn(TempFile, Command);
    Close(TempFile);
    Command := doorbatch;
  end;
  if Command <> '' then Command := '/c ' + Command;
  if Config.EnvSpace > 0 then Command := '/E:' + cstrl(Config.EnvSpace) + ' ' + Command;
  lcolor(7);
  WriteLn;
  if not (fossilhot in Modem.Flags) then remove_port;
  Interpreter := GetEnv('COMSPEC');
  if Swap then
  begin
    SwapDirectory := Config.SwapPath;
    SwapType := 0;
    case Config.SwapShellType of
      1: SwapType := SwapType or 2;
      2: SwapType := SwapType or 1;
    end;
    Init_Spawno(SwapDirectory, SwapType, 20, 0);
  end;
  ShowSwapStatus;
  ChangeShellDirectory(ConfigDir);
  if WorkDir <> '' then ChangeShellDirectory(WorkDir);
  SwapVectors;
  if not Swap then
  begin
    Exec(Interpreter, Command);
    if DosError = 0 then ErrorLevel := Lo(DosExitCode)
    else ErrorLevel := -DosError;
  end
  else
  begin
    ErrorLevel := Spawn(Interpreter, Command, 0);
    if ErrorLevel = -1 then
    begin
      syslog('Swapping error - ' + cstrl(ErrorLevel) + ' (' +
        cstrl(spawno_error) + ')');
      WriteLn('Cannot swap, performing normal execution . . . ');
      Exec(Interpreter, Command);
      if DosError = 0 then ErrorLevel := Lo(DosExitCode)
      else ErrorLevel := -DosError;
    end;
  end;
  SwapVectors;
  if ErrorLevel <> 0 then
  begin
    Assign(TempFile, ConfigDir + '\TELEGARD.#%$');
    {$I-}
    Rewrite(TempFile);
    {$I+}
    if IOResult = 0 then
    begin
      screendump(TempFile);
      Close(TempFile);
    end;
  end;
  if Online then kill(doorbatch);
  if spd = 'KB' then Baud := Integer(Modem.WaitBaud)
  else Baud := Integer(value(spd));
  FossilStatus := iport;
  setspeed(Baud);
  if scrlines > -1 then SetScreenLines(scrlines)
  else SetScreenLines(Config.ScreenSize);
  RestoreAfterDoor;
  ChangeShellDirectory(StartDir);
end;
{$I-}

{ Call cstrl from DropFileBaud. }
function DropFileBaud: astr;
begin
  if spd = 'KB' then DropFileBaud := '0'
  else DropFileBaud := aonoff(Modem.LockedBaud > 0,
    cstrl(Modem.LockedBaud), spd);
end;

{ Return the result of cstrl. }
function DropFileMinutes: astr;
begin
  DropFileMinutes := cstrl(nsl div 60);
end;

{ Expand placeholders in the command line. }
function expandcmd(Command: astr): astr;
var
  Name: String;  { Name from mci }
begin
  Name := Command;
  if Pos('~', Name) > 0 then Name := mci(Name);
  expandcmd := Name;
end;

{$I+}
{ Prepare DORINFO1.DEF for the external door. }
procedure write_dorinfo1_def(UseRealName: Boolean);
var
  DropFile: Text;  { File opened using ConfigDir }
  FirstName, LastName, Name: astr;  { First name, last name and name for write_dorinfo1_def }
begin
  Assign(DropFile, ConfigDir + '\DORINFO1.DEF');
  Rewrite(DropFile);
  WriteLn(DropFile, StripColor(Config.BBSName));
  if Pos(' ', Config.SysOpName) = 0 then
  begin
    FirstName := Config.SysOpName;
    LastName := '';
  end
  else
  begin
    FirstName := Copy(Config.SysOpName, 1, Pos(' ', Config.SysOpName) - 1);
    LastName := Copy(Config.SysOpName, Length(FirstName) + 2, 255);
  end;
  WriteLn(DropFile, FirstName);
  WriteLn(DropFile, LastName);
  if spd = 'KB' then WriteLn(DropFile, 'COM0')
  else WriteLn(DropFile, 'COM' + cstrl(Modem.ComPort));
  WriteLn(DropFile, DropFileBaud + ' BAUD,N,8,1');
  WriteLn(DropFile, '0');
  if UseRealName then Name := ThisUser.RealName
  else Name := caps(ThisUser.Name);
  if Pos(' ', Name) = 0 then
  begin
    FirstName := Name;
    LastName := '';
  end
  else
  begin
    FirstName := Copy(Name, 1, Pos(' ', Name) - 1);
    LastName := Copy(Name, Length(FirstName) + 2, 255);
  end;
  WriteLn(DropFile, FirstName);
  WriteLn(DropFile, LastName);
  WriteLn(DropFile, ThisUser.Location);
  WriteLn(DropFile, ThisUser.UGraphics);
  WriteLn(DropFile, ThisUser.SL);
  Name := DropFileMinutes;
  if Length(Name) > 3 then Name := '999';
  WriteLn(DropFile, Name);
  WriteLn(DropFile, '0');
  Close(DropFile);
end;

{$I-}
{$I+}
{ Write door sys using DOOR.SYS. }
procedure write_door_sys(Flag: Boolean);
var
  DropFile: Text;  { File opened using ConfigDir }
  Reserved: astr; { Original reserved stack slot. }
  ReservedWord: Word;  { Reserved storage }
begin
  Assign(DropFile, ConfigDir + '\DOOR.SYS');
  Rewrite(DropFile);
  if spd <> 'KB' then WriteLn(DropFile, 'COM' + cstrl(Modem.ComPort) + ':')
  else WriteLn(DropFile, 'COM0:');
  if spd <> 'KB' then WriteLn(DropFile, spd)
  else WriteLn(DropFile, cstrl(Modem.WaitBaud));
  WriteLn(DropFile, '8');
  WriteLn(DropFile, NodeNumber);
  WriteLn(DropFile, aonoff(Modem.LockedBaud = 0,
    spd, cstrl(Modem.LockedBaud)));
  if wantout then WriteLn(DropFile, 'Y') else WriteLn(DropFile, 'N');
  WriteLn(DropFile, 'Y');
  if sysop then WriteLn(DropFile, 'Y') else WriteLn(DropFile, 'N');
  if Alert in ThisUser.Status then WriteLn(DropFile, 'Y') else WriteLn(DropFile, 'N');
  if Flag then WriteLn(DropFile, ThisUser.RealName)
  else WriteLn(DropFile, caps(ThisUser.Name));
  WriteLn(DropFile, ThisUser.Location);
  WriteLn(DropFile, ThisUser.VoicePh);
  WriteLn(DropFile, ThisUser.DataPh);
  if (crc32str(ThisUser.PWText) <> ThisUser.PWCRC) or Config.HiddenPW then
    WriteLn(DropFile, '')
  else
    WriteLn(DropFile, ThisUser.PWText);
  WriteLn(DropFile, ThisUser.SL);
  WriteLn(DropFile, ThisUser.TotalCalls);
  WriteLn(DropFile, FormatTimeStamp('%m/%d/%y', ThisUser.LastDate));
  WriteLn(DropFile, nsl);
  WriteLn(DropFile, DropFileMinutes);
  if okansi then WriteLn(DropFile, 'GR') else WriteLn(DropFile, 'NG');
  WriteLn(DropFile, ThisUser.PageLen);
  if Novice in ThisUser.Flags then WriteLn(DropFile, 'N') else WriteLn(DropFile, 'Y');
  WriteLn(DropFile, 'A');
  WriteLn(DropFile, 'A');
  WriteLn(DropFile, ThisUser.ExpireDate);
  WriteLn(DropFile, CurrentUserNum);
  WriteLn(DropFile, ThisUser.DefProtocol);
  WriteLn(DropFile, ThisUser.Uploads);
  WriteLn(DropFile, ThisUser.Downloads);
  WriteLn(DropFile, ThisUser.TodayDK);
  WriteLn(DropFile, Config.DailyKRatio[ThisUser.SL]);
  WriteLn(DropFile, ThisUser.BirthDate);
  WriteLn(DropFile, StartDir);
  WriteLn(DropFile, ConfigDir);
  WriteLn(DropFile, Config.SysOpName);
  WriteLn(DropFile, Config.SysOpName);
  WriteLn(DropFile, '00:00');
  if TransferRateBoost then WriteLn(DropFile, 'Y') else WriteLn(DropFile, 'N');
  WriteLn(DropFile, 'N');
  WriteLn(DropFile, 'Y');
  WriteLn(DropFile, '7');
  WriteLn(DropFile, '0');
  WriteLn(DropFile, FormatTimeStamp('%m/%d/%y', newdate));
  WriteLn(DropFile, FormatTimeStamp('%h:%n', timeon));
  WriteLn(DropFile, FormatTimeStamp('%h:%n', ThisUser.LastDate));
  WriteLn(DropFile, Config.DailyRatio[ThisUser.SL]);
  WriteLn(DropFile, ThisUser.TodayDL);
  WriteLn(DropFile, ThisUser.UK);
  WriteLn(DropFile, ThisUser.DK);
  WriteLn(DropFile, '');
  WriteLn(DropFile, '0');
  WriteLn(DropFile, '0');
  Close(DropFile);
end;
{$I-}

{$I+}
{ Write chain txt using CHAIN.TXT and SYSOP.LOG. }
procedure write_chain_txt(Flag: Boolean);
var
  DropFile: Text;  { File opened using ConfigDir }
  LoginSeconds, UsedSeconds: LongInt;  { Login seconds and used seconds for write_chain_txt }
  Credit: String[20];  { Credit for write_chain_txt }
  Today: DateTimeRec;  { Working DateTimeRec record }

  { Evaluate BoolDigit using Value. }
  function BoolDigit(Value: Boolean): astr;
  begin
    if Value then BoolDigit := '1'
    else BoolDigit := '0';
  end;

begin
  Assign(DropFile, ConfigDir + '\CHAIN.TXT');
  Rewrite(DropFile);
  WriteLn(DropFile, CurrentUserNum);
  if Flag then
  begin
    WriteLn(DropFile, ThisUser.RealName);
    WriteLn(DropFile, ThisUser.Name);
  end
  else
  begin
    WriteLn(DropFile, ThisUser.Name);
    WriteLn(DropFile, ThisUser.RealName);
  end;
  WriteLn(DropFile, '');
  WriteLn(DropFile, ageuser(ThisUser.BirthDate));
  WriteLn(DropFile, ThisUser.Gender);
  Str(ThisUser.Credit:7, Credit);
  WriteLn(DropFile, Credit + '.00');
  WriteLn(DropFile, FormatTimeStamp('%m/%d/%y', ThisUser.LastDate));
  WriteLn(DropFile, ThisUser.LineLen);
  WriteLn(DropFile, ThisUser.PageLen);
  WriteLn(DropFile, ThisUser.SL);
  WriteLn(DropFile, BoolDigit(so));
  WriteLn(DropFile, BoolDigit(cso));
  WriteLn(DropFile, BoolDigit(okansi));
  WriteLn(DropFile, BoolDigit(RemoteSession));
  WriteLn(DropFile, nsl);
  WriteLn(DropFile, Config.DataPath);
  WriteLn(DropFile, Config.DataPath);
  WriteLn(DropFile, 'SYSOP.LOG');
  WriteLn(DropFile, DropFileBaud);
  WriteLn(DropFile, Modem.ComPort);
  WriteLn(DropFile, StripColor(Config.BBSName));
  WriteLn(DropFile, Config.SysOpName);
  COMMON.getdatetime(Today);
  Today.Hour := 0;
  Today.Min := 0;
  Today.Sec := 0;
  Today.Sec100 := 0;
  LoginSeconds := timeon - COMMON.dt2unix(Today);
  UsedSeconds := COMMON.ltime - timeon;
  WriteLn(DropFile, LoginSeconds);
  WriteLn(DropFile, UsedSeconds);
  WriteLn(DropFile, ThisUser.UK);
  WriteLn(DropFile, ThisUser.Uploads);
  WriteLn(DropFile, ThisUser.DK);
  WriteLn(DropFile, ThisUser.Downloads);
  WriteLn(DropFile, '8N1');
  Close(DropFile);
end;
{$I-}

type
  PCBoardDropRecord = packed record
    Display, PrintLog, SysopAvailable, SpareFlag: PCBoardFlag;  { +0x00 Display, print log, sysop available and spare flag in PCBoardDropRecord }
    Separator: Char;  { Separator in PCBoardDropRecord }
    Reliable: PCBoardFlag;  { Reliable in PCBoardDropRecord }
    Graphics, Mode: Char;  { Graphics and mode in PCBoardDropRecord }
    LockedBaud, ConnectBaud: array[1..5] of Char;  { Locked baud and connect baud entries in PCBoardDropRecord }
    UserNumber: Word;  { User number in PCBoardDropRecord }
    FirstName: array[1..15] of Char;  { First name entries in PCBoardDropRecord }
    PasswordAndLoginPad: array[1..16] of Char;  { PCBOARD.SYS password & login time }
    LoginTime: array[1..5] of Char;  { Login time entries in PCBoardDropRecord }
    DailyMinutes, DailyKB: Integer;  { Daily minutes and daily KB in PCBoardDropRecord }
    Conference: Byte;  { Conference in PCBoardDropRecord }
    ConferenceFlags: array[1..10] of Char;      { PCBOARD.SYS joined/scanned confs }
    ConfAddTime, FreeMinutes: Integer;          { PCBOARD.SYS conf add & free mins }
    LanguageExt: array[1..4] of Char;           { PCBOARD.SYS language extension }
    UserName: array[1..25] of Char;  { User name entries in PCBoardDropRecord }
    MinutesLeft: Integer;  { Minutes left in PCBoardDropRecord }
    Node: Byte;  { Node in PCBoardDropRecord }
    EventInfo: array[1..9] of Char;             { PCBOARD.SYS event time & flags }
    BytesDownloaded: LongInt;                   { PCBOARD.SYS bytes downloaded }
    Port: Char;  { Port in PCBoardDropRecord }
    PortReserved, ErrorFree, ANSI: Char;        { PCBOARD.SYS flags }
    CallerReserved: array[1..10] of Char;       { PCBOARD.SYS reserved tail }
    UseFossil, TimeAdjustment, EventActive: Char;  { Use fossil, time adjustment and event active in PCBoardDropRecord }
    ExtendedConference: Word;  { Extended conference in PCBoardDropRecord }
  end;

{$I+}
{ Write pcboard sys using PCBOARD.SYS. }
procedure write_pcboard_sys(Flag: Boolean);
var
  DropFile: file of PCBoardDropRecord;  { File opened using ConfigDir }
  Data: PCBoardDropRecord;  { Data written to DropFile }
  FirstName, UserName: String[30];  { First name and user name for write_pcboard_sys }

  { Copy fixed field and update Padded. }
  procedure CopyFixedField(Value: String; var Field; Width: Integer);
  var
    Padded: String;  { Padded from mln }
  begin
    Padded := mln(Value, Width);
    Move(Padded[1], Field, Width);
  end;

  { Set pc board flag. }
  procedure SetPCBoardFlag(Value: Boolean; var Field: PCBoardFlag);
  begin
    if Value then
    begin
      Field[1] := '-';
      Field[2] := '1';
    end
    else
      Field[2] := '0';
  end;

begin
  Assign(DropFile, ConfigDir + '\PCBOARD.SYS');
  Rewrite(DropFile);
  if Flag then UserName := ThisUser.RealName
  else UserName := ThisUser.Name;
  FillChar(Data, SizeOf(Data), ' ');
  SetPCBoardFlag(True, Data.Display);
  SetPCBoardFlag(False, Data.PrintLog);
  SetPCBoardFlag(sysop, Data.SysopAvailable);
  SetPCBoardFlag(False, Data.SpareFlag);
  Data.Separator := ' ';
  SetPCBoardFlag(TransferRateBoost, Data.Reliable);
  if okansi then Data.Graphics := 'Y' else Data.Graphics := 'N';
  Data.Mode := 'A';
  CopyFixedField(aonoff(spd = 'KB', '0', spd), Data.ConnectBaud, 5);
  CopyFixedField(aonoff(Modem.LockedBaud = 0,
    aonoff(spd = 'KB', '0', spd),
    cstrl(Modem.LockedBaud)), Data.LockedBaud, 5);
  Data.UserNumber := CurrentUserNum;
  if Pos(' ', UserName) > 0 then FirstName := Copy(UserName, 1, Pos(' ', UserName))
  else FirstName := UserName;
  CopyFixedField(FirstName, Data.FirstName, 15);
  CopyFixedField(FormatTimeStamp('%h:%n', timeon), Data.LoginTime, 5);
  Data.DailyMinutes := Config.TimeAllow[ThisUser.SL];
  Data.DailyKB := Config.DailyKRatio[ThisUser.SL];
  if board <= 255 then Data.Conference := board
  else Data.ExtendedConference := board;
  Data.ConfAddTime := 0;
  Data.FreeMinutes := FreeTime div 60;
  CopyFixedField('    ', Data.LanguageExt, 4);
  CopyFixedField(UserName, Data.UserName, 25);
  Data.MinutesLeft := nsl div 60;
  Data.Node := NodeNumber;
  Data.BytesDownloaded := 0;
  if spd <> 'KB' then Data.Port := Chr(Modem.ComPort + 48)
  else Data.Port := '0';
  if okansi then Data.ANSI := '1' else Data.ANSI := '0';
  Data.UseFossil := '0';
  if choptime <> 0 then Data.TimeAdjustment := '1' else Data.TimeAdjustment := '0';
  Data.EventActive := '0';
  Write(DropFile, Data);
  Close(DropFile);
end;
{$I-}

{$I+}
{ Update UseRealName and Swap during DoDoorFunc. }
procedure DoDoorFunc(Kind: Char; Command: astr);
var
  Started, Elapsed: LongInt;  { Started and elapsed for DoDoorFunc }
  SavedUser: UserRec; { Original reserved stack slot. }
  DoorCommand: astr;  { Door command from allcaps }
  Index, ErrorLevel: Integer;  { Index and error level for DoDoorFunc }
  LogDoor, ChargeTime, UseRealName, Swap, UpdateStatus: Boolean;  { Log door, charge time, use real name, swap and update status flag for DoDoorFunc }
begin
  if (sqoutsp(Command) = '') and RemoteSession then
  begin
    sprint('This command is inoperative!');
    if cso then sprint('(An MString of "" will shell to DOS LOCALLY!)');
    Exit;
  end;
  OpenFile(UserFile, 65, SizeOf(UserRec));
  Seek(UserFile, CurrentUserNum);
  Write(UserFile, ThisUser);
  Close(UserFile);
  savebatch(True);
  savebatch(False);
  UseRealName := False;
  Swap := Config.SwapOnDoor;
  ChargeTime := True;
  UpdateStatus := True;
  LogDoor := True;
  Index := Pos(';', Command);
  if (Index > 0) and (Index <= 6) then
  begin
    DoorCommand := allcaps(Copy(Command, 1, Index - 1));
    Command := Copy(Command, Index + 1, 255);
    for Index := 1 to Length(DoorCommand) do
      if DoorCommand[Index] = 'R' then UseRealName := True
      else if DoorCommand[Index] = 'L' then LogDoor := False
      else if DoorCommand[Index] = 'S' then UpdateStatus := False
      else if DoorCommand[Index] = '!' then Swap := False
      else if DoorCommand[Index] = 'T' then ChargeTime := False;
  end;
  if UpdateStatus then update_nodestatus(NodeNumber, LangStr(1906));
  DoorCommand := expandcmd(Command);
  case Kind of
    'C': write_chain_txt(UseRealName);
    'D': write_dorinfo1_def(UseRealName);
    'G': write_door_sys(UseRealName);
    'P': write_pcboard_sys(UseRealName);
  end;
  DoorCommand := trim(DoorCommand);
  if LogDoor then
    syslog('>> ' + FormatTimeStamp('%m/%d/%Y %h:%n:%s', COMMON.ltime) +
      ' - Door "' + DoorCommand + '"');
  Started := COMMON.ltime;
  shelldos(False, Swap, DoorCommand, '', 'Now running "' + DoorCommand + '"', ErrorLevel);
  Elapsed := COMMON.ltime - Started;
  ChDir(StartDir);
  update_nodestatus(NodeNumber, LangStr(1901));
  OpenFile(UserFile, 64, SizeOf(UserRec));
  Seek(UserFile, CurrentUserNum);
  Read(UserFile, ThisUser);
  Close(UserFile);
  COMMON.newcomptables;
  loadbatch(True);
  loadbatch(False);
  readboard := -1;
  readuboard := -1;
  if not ChargeTime then Inc(FreeTime, Elapsed);
  Com_Flush_Rx;
  LastShellReturn := COMMON.ltime;
  if LogDoor then
    syslog('>> ' + FormatTimeStamp('%m/%d/%Y %h:%n:%s', COMMON.ltime) +
      ' - Returned (spent ' + COMMON.ctime(Elapsed) + ')');
end;
{$I-}

end.
