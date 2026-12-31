{ Startup prompts, paths and temporary directories. }
unit INITP;
{$A+,B+,F+,G-,I+,O+,R-,S-,V-}
interface

uses Common;

const
  VideoModeNames: array[0..3] of String[11] =
    ('Current', '25 lines', '28 lines', '43/50 lines');

var
  ExternalEventMinutes: Integer;  { External event minutes in INITP }
  SkipPendingEvents, DisablePathResolution, OverrideNode: Boolean;  { Skip pending events, disable path resolution and override node flag }
  ConnectSuffix: String[50];  { Connect suffix in INITP }

function askyn(Prompt: String): Boolean;
procedure CreateTemporaryDirectories;
procedure StartupError(Message: String);
procedure readp;
procedure init;
procedure findbadpaths;
procedure LoadHardwareSpecification;
procedure askpath(Row: Integer; Caption: String; var Dir: String; MaxLen: Byte; Flag: Boolean);
procedure initp1;
procedure allocbuffers;

function LanguageIndexReadFailed(FileName: String): Boolean;
procedure CheckIndexesAndLanguages;
procedure ProcessStartupEvents;
procedure CheckNightlyMaintenance;
procedure UpdateDriveTable;

implementation

uses MsgCtrl, Crt, Dos, Common1, Common3, DosFile, FileQue, Fossil, Language,
  MiscX, SysOp11;

var
  SessionSpeed: String[6] absolute spd;  { Session speed in INITP }
  DoorBatchName: String[150] absolute doorbatch;  { Door batch name in INITP }

{ Update Started and Answer during askyn. }
function askyn(Prompt: String): Boolean;
var
  Answer: Char;  { Answer for askyn }
  Started: LongInt;  { Started for askyn }
begin
  Write(Prompt);
  Started := ltime;
  repeat
    if KeyPressed then Answer := UpCase(ReadKey)
    else Answer := '!';
    Write(10 - ltime + Started:2, #8#8);
  until (Answer in ['N', 'Y']) or (ltime - Started >= 10);
  if ltime - Started >= 10 then Answer := 'Y';
  WriteLn(aonoff(Answer = 'Y', 'Yes', 'No'));
  askyn := Answer <> 'Y';
end;

{ Create temporary directories and update Ready. }
procedure CreateTemporaryDirectories;
var
  Ready: Boolean;  { Ready flag for CreateTemporaryDirectories }
begin
  Ready := True;
  Ready := Ready and mkpath(ConfigDir);
  Ready := Ready and mkpath(ConfigDir + '\ARC');
  Ready := Ready and mkpath(ConfigDir + '\FILE');
  Ready := Ready and mkpath(ConfigDir + '\MAIL');
  if not Ready then
  begin
    WriteLn('Unable to create temporary directories.');
    Halt(exiterrors);
  end;
end;

{ Update TransferRateBoost and PresetBaud during readp. }
procedure readp;
var
  Index, OptionCount: Integer;  { Index and option count for readp }
  Number, RateIndex: LongInt;  { Number and rate index for readp }
  Arguments: String;  { Arguments from GetEnv }
  Arg: String[40];  { Arg from allcaps }

  { Enable option and update Flag. }
  procedure EnableOption(var Flag: Boolean);
  begin
    Flag := True;
    Inc(OptionCount);
  end;

begin
  TransferRateBoost := False;
  PresetBaud := -1;
  UnpackQWKAtStartup := False;
  PackQWKAtStartup := False;
  resetqwk := False;
  SortAtStartup := False;
  NodeNumber := 0;
  StartupSuccessLevel := 255;
  exiterrors := 254;
  ExternalEventMinutes := 0;
  ExitAfterCall := False;
  localioonly := False;
  SkipPendingEvents := False;
  OptionCount := 0;
  ConnectSuffix := '';
  scrlines := -1;
  DisablePathResolution := False;
  OverrideNode := False;
  Arguments := GetEnv('TG_OPTS') + ' ';
  for Index := 1 to ParamCount do
    Arguments := Arguments + ParamStr(Index) + ' ';
  Arguments := trim(Arguments);
  for Index := 1 to 25 do
  begin
    Arg := allcaps(extractword(Arguments, Index));
    if Arg = '' then Break;
    if (Length(Arg) > 1) and ((Arg[1] = '-') or (Arg[1] = '/')) then
      case Arg[2] of
        'C':
          begin
            ConnectSuffix := Copy(Arg, 3, 255);
            if Length(ConnectSuffix) > 0 then Inc(OptionCount);
          end;
        'B':
          if Length(Arg) > 2 then
          begin
            Number := value(Copy(Arg, 3, 255));
            if Number = 0 then PresetBaud := 0
            else
              for RateIndex := 1 to 25 do
                if Number = SysopValues[RateIndex] then PresetBaud := Number;
            if PresetBaud > -1 then Inc(OptionCount);
          end;
        'D': EnableOption(PackQWKAtStartup);
        'E':
          if Length(Arg) > 3 then
          begin
            Number := value(Copy(Arg, 4, 255));
            if (Number >= 0) and (Number <= 255) then
            begin
              case Arg[3] of
                'E': exiterrors := Number;
                'N': StartupSuccessLevel := Number;
              end;
              Inc(OptionCount);
            end;
          end;
        'F': EnableOption(SortAtStartup);
        'P': EnableOption(DisablePathResolution);
        'K', 'L': EnableOption(localioonly);
        'N':
          if Copy(Arg, 2, 3) = 'NET' then localkeys := False
          else if Config.MultiNode then
          begin
            NodeNumber := Abs(value(Copy(Arg, 3, 255)));
            Inc(OptionCount);
          end;
        'V':
          if Arg[3] = 'C' then scrlines := 0
          else
          begin
            Arg := Copy(Arg, 3, 2);
            if value(Arg) = 25 then scrlines := 1
            else if value(Arg) = 28 then scrlines := 2
            else if value(Arg) = 43 then scrlines := 3
            else if value(Arg) = 50 then scrlines := 3;
          end;
        'O': OverrideNode := True;
        'Q': EnableOption(ExitAfterCall);
        'R': EnableOption(resetqwk);
        'S': EnableOption(SkipPendingEvents);
        'U': EnableOption(UnpackQWKAtStartup);
        'X':
          begin
            ExternalEventMinutes := value(Copy(Arg, 3, 255));
            Inc(OptionCount);
          end;
        '?':
          begin
            WriteLn('-B[n]   BPS rate for direct login      -NET    Enable network support');
            WriteLn('-C[s]   Extra connection string (ARQ)  -P      Disable filepath resolution');
            WriteLn('-D      Download QWK mail packet       -Q      Quit after logoff');
            WriteLn('-EE[n]  Errorlevel for error exits     -R      Reset pointers w/QWK');
            WriteLn('-EN[n]  Errorlevel for normal exits    -S      Skip all pending events');
            WriteLn('-F      Update file statistics         -U      Upload QWK mail packet');
            WriteLn('-L      Local I/O Only (no modem)      -V[n]   Video override C,25,28,43');
            WriteLn('-N[n]   Node number                    -X[n]   External event time (minutes)');
            Halt(StartupSuccessLevel);
          end;
      end;
  end;
  if Config.MultiNode and (NodeNumber = 0) then
  begin
    if Config.NodeTask then
    begin
      NodeNumber := value(GetEnv('TASK'));
      if NodeNumber <> 0 then
        WriteLn('Using node number from TASK environment setting.'#10);
    end;
    if NodeNumber = 0 then
    begin
      WriteLn('Node number not specified for multinode system.');
      Halt(StartupSuccessLevel);
    end;
  end;
  if localioonly or PackQWKAtStartup or UnpackQWKAtStartup or SortAtStartup then
  begin
    PresetBaud := -1;
    TransferRateBoost := False;
  end;
  lcolor(10);
  WriteLn('Command parameters:');
  lcolor(2);
  if OptionCount = 0 then WriteLn('- None');
  if NodeNumber > 0 then
    WriteLn('- Using node number ' + cstrl(NodeNumber) +
      aonoff(OverrideNode, ' w/override ENABLED', ''));
  if localioonly then WriteLn('- Local I/O only');
  if PresetBaud > -1 then
    WriteLn('- Connected at ' + cstrl(PresetBaud) + ' bps' +
      aonoff(ConnectSuffix <> '', ' (' + ConnectSuffix + ')', ''));
  if ExternalEventMinutes > 0 then
    WriteLn('- External event in ' + cstrl(ExternalEventMinutes) + ' minutes');
  if ExitAfterCall then WriteLn('- Quit after user logoff');
  if StartupSuccessLevel <> 255 then
    WriteLn('- Normal exit ERRORLEVEL = ' + cstrl(StartupSuccessLevel));
  if exiterrors <> 254 then
    WriteLn('- Critical error exit ERRORLEVEL = ' + cstrl(exiterrors));
  if PackQWKAtStartup then WriteLn('- Download QWK mail packet');
  if resetqwk then WriteLn('- Reset pointers after QWK download');
  if UnpackQWKAtStartup then WriteLn('- Upload REP reply packet');
  if SortAtStartup then WriteLn('- Update file statistics');
  if SkipPendingEvents then WriteLn('- Skip all pending events');
  if scrlines > -1 then WriteLn('- (TEMP) Video mode override = ' + VideoModeNames[scrlines]);
  keepabort := True;
end;

{ Call lcolor from StartupError. }
procedure StartupError(Message: String);
begin
  lcolor(12);
  WriteLn;
  WriteLn('*** ' + Message + ' (ERR) ***');
  Halt(exiterrors);
end;

{ Call inputpath from askpath. }
procedure askpath(Row: Integer; Caption: String; var Dir: String; MaxLen: Byte; Flag: Boolean);
begin
  repeat
    WriteLn;
    if (Dir <> '') and Flag then
      WriteLn('Unable to find or create ' + Caption + ' path.'#10);
    case Row of
      1:
      begin
        WriteLn('Telegard needs to know where you want to store your BBS data files.');
        WriteLn('All of your configuration and online information will be stored in');
        WriteLn('this directory.  Please ensure that it has a suitable, unique name');
        WriteLn('for security purposes.');
      end;
      2:
      begin
        WriteLn('Telegard needs to know the default path for storage of the text files.');
      end;
      3:
      begin
        WriteLn('Telegard needs to know where you want to store the language files.');
        WriteLn('These language files will define the various prompts in the system');
        WriteLn('and this path will contain all the languages & extra info required');
        WriteLn('for your language setup.');
      end;
      4:
      begin
        WriteLn('Telegard needs to know where you want to store the default system menus.');
      end;
      5:
      begin
        WriteLn('Telegard needs to know where you want to store the system logs.');
        WriteLn('These files are your SYSOP logs, chat/trap logs and error logs.');
      end;
      6:
      begin
        WriteLn('Telegard needs to know the default path for storage of the message areas.');
      end;
      7:
      begin
        WriteLn('Telegard needs to know where you want to store the semaphore');
        WriteLn('indicator files which are used to trigger various system activities.');
      end;
      8:
      begin
        WriteLn('Telegard needs to know where you want to store any file attaches');
        WriteLn('which are received on the system/uploaded for other users.');
      end;
      9:
      begin
        WriteLn('Telegard needs to know where you want to store the memory swap');
        WriteLn('files when Telegard swaps to disk.');
      end;
      10:
      begin
        WriteLn('Telegard needs to know where you will have (or will be putting) the');
        WriteLn('external utilities (e.g. PKZIP, ARJ, LHA) that will be used to');
        WriteLn('manipulate archives on the bbs.');
      end;
      11:
      begin
        WriteLn('Telegard needs to know where you will have (or will be putting) the');
        WriteLn('external utilities (e.g. DSZ, HSLINK, LYNX) that will be used to');
        WriteLn('perform file transfers on the bbs.');
      end;
      13:
      begin
        WriteLn('Telegard needs to know the default path for storage of the file areas.');
      end;
      14:
      begin
        WriteLn('Telegard needs to know where you want to store the locally downloaded');
        WriteLn('QWK mail packets (i.e. local mail reader inbound directory).');
      end;
      15:
      begin
        WriteLn('Telegard needs to know where you want to look for locally uploaded');
        WriteLn('QWK reply (*.REP) packets (i.e. local mail reader outbound directory).');
      end;
    end;
    WriteLn;
    inputpath('`07Enter ' + Caption + ' path:~SM:`70', Dir, MaxLen, Flag);
  until existdir(Dir) or not Flag;
end;

{ Find badpaths using lcolor. }
procedure findbadpaths;
var
  Reserved: Byte; { Preserves alignment of the short-string temporaries. }
begin
  lcolor(11);
  WriteLn('Checking directories . . .');
  lcolor(7);
  if not mkpath(Config.DataPath) then
    askpath(1, 'Data file', Config.DataPath, 75, True);
  if not mkpath(Config.TextPath) then
    askpath(2, 'Default text file', Config.TextPath, 75, True);
  if not mkpath(Config.LangPath) then
    askpath(3, 'Language', Config.LangPath, 75, True);
  if not mkpath(Config.MenuPath) then
    askpath(4, 'Default menu', Config.MenuPath, 75, True);
  if not mkpath(Config.LogsPath) then
    askpath(5, 'Logs', Config.LogsPath, 75, True);
  if not mkpath(Config.QWKLocalDLPath) then
    askpath(14, 'local QWK outbound', Config.QWKLocalDLPath, 40, True);
  if not mkpath(Config.QWKLocalULPath) then
    askpath(15, 'local QWK reply (*.REP)', Config.QWKLocalULPath, 40, True);
  if not mkpath(Config.AttachPath) then
    askpath(8, 'File attach', Config.AttachPath, 75, True);
  if not mkpath(Config.SwapPath) then
    askpath(9, 'Swap', Config.SwapPath, 75, True);
  if not mkpath(Config.Semaphore) then
    askpath(7, 'Semaphore', Config.Semaphore, 75, True);
  if not mkpath(Config.ArcPath) then
    askpath(10, 'Archive', Config.ArcPath, 40, True);
  if not mkpath(Config.ProtPath) then
    askpath(11, 'Protocol', Config.ProtPath, 40, True);
end;

{ Load hardware specification using HARDWARE.DAT. }
procedure LoadHardwareSpecification;
type
  HardwareRec = packed record
    Reserved: array[1..36] of Byte;  { +0x00 Reserved space in HardwareRec }
    Description: String[40];  { +0x24 Description in HardwareRec }
    Checksum: LongInt;  { +0x4D Checksum in HardwareRec }
    Values: TSysopValues;  { +0x51 Values in HardwareRec }
  end;
var
  F: file of HardwareRec;  { File opened using Config.DataPath }
  Hardware: HardwareRec;  { Data read from F }
  Index: Integer;  { Index into Values }
  Checksum: LongInt;  { Checksum for LoadHardwareSpecification }
begin
  if not exist(Config.DataPath + '.') then Exit;
  if not exist(Config.DataPath + 'HARDWARE.DAT') then
    StartupError('HARDWARE.DAT file not found - replace from distribution archive');
  Assign(F, Config.DataPath + 'HARDWARE.DAT');
  OpenFile(F, 64, SizeOf(HardwareRec));
  Read(F, Hardware);
  Checksum := 1;
  for Index := 1 to 25 do
    if Index div 4 = 0 then Checksum := Checksum div Hardware.Values[Index]
    else if Index div 3 = 0 then Checksum := Checksum * Hardware.Values[Index]
    else if Index div 5 = 0 then Checksum := Checksum - Hardware.Values[Index]
    else Checksum := Checksum + Hardware.Values[Index];
  if Checksum <> Hardware.Checksum then
    StartupError('HARDWARE.DAT file damaged - replace from distribution archive');
  SysopValues := Hardware.Values;
  HardwareSpecification := Hardware.Description;
  Close(F);
end;

{ Access ARCHIVE.DAT and GROUPS.DAT. }
procedure initp1;
var
  Vote: VoteRec;  { Data written to VoteFile }
  Hour, Minute, Second, Hundredth: Word;  { Hour, minute, second and hundredth for initp1 }
  Reserved1, Reserved2: Word; { Unused words in the original frame. }
  Index: Integer;  { Index into SysopValues }
  ReservedMessage: ShortMsgRec; { Preserves the original frame layout. }
begin
  lcolor(11);
  WriteLn('Initializing files . . .');
  lcolor(7);

  Assign(ArchiveFile, Config.DataPath + 'ARCHIVE.DAT');
  OpenFile(ArchiveFile, 65, SizeOf(ArchiveRec));
  case IOResult of
    0: ;
    2:
      begin
        WriteLn('  ARCHIVE.DAT file missing - fixing . . .');
        Rewrite(ArchiveFile);
      end;
  else
    StartupError('ARCHIVE.DAT file could not be opened');
  end;
  if FileSize(ArchiveFile) <= 10 then
  begin
    FillChar(Common.Archive, SizeOf(Common.Archive), 0);
    Seek(ArchiveFile, FileSize(ArchiveFile));
    while FileSize(ArchiveFile) < 10 do Write(ArchiveFile, Common.Archive);
  end
  else
  begin
    Seek(ArchiveFile, 11);
    Truncate(ArchiveFile);
  end;
  Close(ArchiveFile);

  Assign(GroupFile, Config.DataPath + 'GROUPS.DAT');
  OpenFile(GroupFile, 64, SizeOf(ConfRec));
  case IOResult of
    0:
      begin
        {$I-} Read(GroupFile, Groups); {$I+}
        if IOResult > 0 then StartupError('GROUPS.DAT file structure is damaged');
        Close(GroupFile);
      end;
    2:
      begin
        WriteLn('  GROUPS.DAT file missing - fixing . . .');
        Rewrite(GroupFile);
        FillChar(Groups, SizeOf(Groups), 0);
        Groups['@'].Name := 'Global Group';
        Groups['@'].ACS := '^';
        Write(GroupFile, Groups);
        Close(GroupFile);
      end;
  else
    StartupError('GROUPS.DAT file could not be opened');
  end;

  Assign(DriveTableFile, Config.DataPath + 'DRIVES.DAT');
  OpenFile(DriveTableFile, 64, SizeOf(DriveRec));
  case IOResult of
    0:
      begin
        Read(DriveTableFile, Drives);
        Close(DriveTableFile);
      end;
    2:
      begin
        WriteLn('  DRIVES.DAT file missing - fixing . . .');
        Rewrite(DriveTableFile);
        FillChar(Drives, SizeOf(Drives), 0);
        Write(DriveTableFile, Drives);
        Close(DriveTableFile);
      end;
  else
    StartupError('DRIVES.DAT file could not be opened');
  end;

  Assign(EventFile, Config.DataPath + 'EVENTS.DAT');
  OpenFile(EventFile, 64, SizeOf(EventRec));
  case IOResult of
    0:
      begin
        {$I-} Read(EventFile, EventList^); {$I+}
        if IOResult > 0 then StartupError('EVENTS.DAT file structure is damaged');
        Close(EventFile);
      end;
    2:
      begin
        WriteLn('  EVENTS.DAT file missing - fixing . . .');
        Rewrite(EventFile);
        FillChar(EventList^, SizeOf(EventRec), 0);
        with EventList^[0] do
        begin
          Desc := '-X[n] Event';
          EType := 'E';
          ExecData := '255';
          ExecDays := 127;
        end;
        Write(EventFile, EventList^);
        Close(EventFile);
      end;
  else
    StartupError('EVENTS.DAT file could not be opened');
  end;
  with EventList^[0] do
  begin
    Flags := [];
    ExecTime := 0;
    if ExternalEventMinutes <> 0 then
    begin
      Flags := [Active];
      GetTime(Hour, Minute, Second, Hundredth);
      ExecTime := (Hour * 60 + Minute) + ExternalEventMinutes;
      if ExecTime > 1439 then Dec(ExecTime, 1440);
    end;
    Desc := '-X[n] Event';
    EType := 'E';
    ExecData := '255';
    Duration := 0;
    ExecDays := 127;
    LastExec := 0;
    Node := 0;
  end;

  Assign(FileAreaFile, Config.DataPath + 'FAREAS.DAT');
  OpenFile(FileAreaFile, 64, SizeOf(FAreaRec));
  case IOResult of
    0: ;
    2:
      begin
        WriteLn('  FAREAS.DAT file missing - fixing . . .');
        Rewrite(FileAreaFile);
        FillChar(CurrentFileArea, SizeOf(CurrentFileArea), 0);
        CurrentFileArea.Desc := 'To-SysOp-Only Uploads';
        CurrentFileArea.FileName := 'SYSOP';
        CurrentFileArea.FilePath := Config.FilePath;
        CurrentFileArea.Path := StartDir + '\FILES\SYSOP\';
        CurrentFileArea.ListACS := 's255';
        CurrentFileArea.NameACS := 's255';
        CurrentFileArea.CreateDate := ltime;
        Write(FileAreaFile, CurrentFileArea);

        CurrentFileArea.Desc := 'New Uploads';
        CurrentFileArea.FileName := 'UPLOADS';
        CurrentFileArea.Path := StartDir + '\FILES\UPLOADS\';
        CurrentFileArea.ListACS := '^';
        CurrentFileArea.NameACS := 's50';
        Write(FileAreaFile, CurrentFileArea);

        CurrentFileArea.Desc := 'General Files';
        CurrentFileArea.FileName := 'GENERAL';
        CurrentFileArea.Path := StartDir + '\FILES\GENERAL\';
        Write(FileAreaFile, CurrentFileArea);
      end;
  else
    StartupError('FAREAS.DAT file could not be opened');
  end;
  maxulb := FileSize(FileAreaFile);
  Seek(FileAreaFile, 0);
  if not DisablePathResolution then
  begin
    Write('~Checking file paths'#13);
    while not Eof(FileAreaFile) do
    begin
      Read(FileAreaFile, CurrentFileArea);
      if not (FBCDROM in CurrentFileArea.FStatus) then
        if not mkpath(CurrentFileArea.Path) then
          WriteLn(CurrentFileArea.Path + ' file directory could not be created.');
    end;
    ClrEol;
  end;
  Close(FileAreaFile);

  if not exist(Config.DataPath + 'HARDWARE.DAT') then
    StartupError('HARDWARE.DAT file not found - replace from distribution archive')
  else LoadHardwareSpecification;

  Assign(HistoryFile, Config.DataPath + 'HISTORY.DAT');
  OpenFile(HistoryFile, 64, SizeOf(HistoryRec));
  case IOResult of
    0: Close(HistoryFile);
    2:
      begin
        WriteLn('  HISTORY.DAT file missing - fixing . . .');
        Rewrite(HistoryFile);
        FillChar(History, SizeOf(History), 0);
        History.Date := Common.Date;
        Write(HistoryFile, History);
        Close(HistoryFile);
      end;
  else
    StartupError('HISTORY.DAT file could not be opened');
  end;

  Assign(LastOnFile, Config.DataPath + 'LASTON.DAT');
  OpenFile(LastOnFile, 64, SizeOf(LCallers));
  case IOResult of
    0: Close(LastOnFile);
    2:
      begin
        WriteLn('  LASTON.DAT file missing - fixing . . .');
        Rewrite(LastOnFile);
        Close(LastOnFile);
      end;
  else
    StartupError('LASTON.DAT file could not be opened');
  end;

  Assign(LangFile, Config.DataPath + 'LANGUAGE.DAT');
  OpenFile(LangFile, 66, SizeOf(LanguageRec));
  case IOResult of
    0:
      begin
        if FileSize(LangFile) = 0 then
        begin
          FillChar(CurLanguage, SizeOf(CurLanguage), 0);
          CurLanguage.FileName := 'ENGLISH';
          CurLanguage.Desc := 'Telegard Default (English)';
          CurLanguage.CheckText := True;
          CurLanguage.CheckMenus := True;
          Write(LangFile, CurLanguage);
        end
        else Read(LangFile, CurLanguage);
        Close(LangFile);
      end;
    2:
      begin
        WriteLn('  LANGUAGE.DAT file missing - fixing . . .');
        Rewrite(LangFile);
        FillChar(CurLanguage, SizeOf(CurLanguage), 0);
        CurLanguage.FileName := 'ENGLISH';
        CurLanguage.Desc := 'Telegard Default (English)';
        CurLanguage.CheckText := True;
        CurLanguage.CheckMenus := True;
        Write(LangFile, CurLanguage);
        Close(LangFile);
      end;
  else
    StartupError('LANGUAGE.DAT file could not be opened');
  end;

  Assign(LevelFile, Config.DataPath + 'LEVELS.DAT');
  OpenFile(LevelFile, 65, SizeOf(LevelsRec));
  case IOResult of
    0: if FileSize(LevelFile) < 2 then
         StartupError('LEVELS.DAT file structure is damaged beyond repair');
    2:
      begin
        WriteLn('  LEVELS.DAT file missing - fixing . . .');
        Rewrite(LevelFile);
        FillChar(CurrentLevel, SizeOf(CurrentLevel), 0);
        CurrentLevel.ToLevel := Config.NewUserLevel;
        CurrentLevel.Desc := 'New User';
        CurrentLevel.SL := 25;
        Write(LevelFile, CurrentLevel);
        CurrentLevel.Desc := 'Auto Validated User';
        CurrentLevel.SL := 50;
        Write(LevelFile, CurrentLevel);
      end;
  else
    StartupError('LEVELS.DAT file could not be opened');
  end;
  if FileSize(LevelFile) <= 26 then
  begin
    FillChar(CurrentLevel, SizeOf(CurrentLevel), 0);
    Seek(LevelFile, FileSize(LevelFile));
    while FileSize(LevelFile) < 26 do Write(LevelFile, CurrentLevel);
  end
  else
  begin
    Seek(LevelFile, 27);
    Truncate(LevelFile);
  end;
  Close(LevelFile);

  Assign(MacroFile, Config.DataPath + 'MACRO.DAT');
  OpenFile(MacroFile, 64, SizeOf(MacroRec));
  case IOResult of
    0: Close(MacroFile);
    2:
      begin
        WriteLn('  MACRO.DAT file missing - fixing . . .');
        Rewrite(MacroFile);
        Close(MacroFile);
      end;
  else
    StartupError('MACRO.DAT file could not be opened');
  end;

  if not exist(Config.DataPath + 'MENUS.DAT') then
    StartupError('MENUS.DAT file not found - replace from distribution archive');

  Assign(ModemFile, Config.DataPath + 'MODEM.DAT');
  OpenFile(ModemFile, 64, SizeOf(ModemRec));
  case IOResult of
    0:
      begin
        {$I-} Read(ModemFile, Modem); {$I+}
        if IOResult > 0 then StartupError('MODEM.DAT file structure is damaged');
        Close(ModemFile);
      end;
    2:
      begin
        WriteLn('  MODEM.DAT file missing - fixing . . .');
        Rewrite(ModemFile);
        FillChar(Modem, SizeOf(Modem), 0);
        Modem.WaitBaud := 2400;
        Modem.ComPort := 1;
        Modem.Init := 'ATH0Q0V0E0M0X4S0=0S2=1S10=60&C1&D2';
        Modem.Answer := 'ATA';
        Modem.HangUp := '~~~^A^A^A~~~ATH0';
        Modem.OffHook := 'ATM0H1';
        Modem.ReInitTime := 5;
        Modem.Flags := [CTSRTS, DTRDrop];
        Modem.Code_OK := 'OK';
        Modem.Code_Error := 'ERROR';
        Modem.Code_Ring := 'RING';
        Modem.Code_NoCarrier := 'NO CARRIER';
        for Index := 1 to 25 do
          if SysopValues[Index] <= 300 then Modem.Code_Connect[Index] := 'CONNECT'
          else Modem.Code_Connect[Index] := 'CONNECT ' + cstrl(SysopValues[Index]);
        Modem.Delay_Cmd := 5;
        Modem.Delay_Answer := 5;
        Modem.Delay_DTR := 5;
        Modem.Code_ARQ := 'ARQ';
        Write(ModemFile, Modem);
        Close(ModemFile);
      end;
  else
    StartupError('MODEM.DAT file could not be opened');
  end;

  Assign(MsgAreaFile, Config.DataPath + 'MAREAS.DAT');
  OpenFile(MsgAreaFile, 64, SizeOf(MAreaRec));
  case IOResult of
    0: ;
    2:
      begin
        WriteLn('  MAREAS.DAT file missing - fixing . . .');
        Rewrite(MsgAreaFile);
        FillChar(CurrentMsgArea, SizeOf(CurrentMsgArea), 0);
        CurrentMsgArea.Name := 'Private Messages';
        CurrentMsgArea.FileName := 'EMAIL';
        CurrentMsgArea.MsgPath := Config.MsgPath;
        CurrentMsgArea.ReadACS := '^';
        CurrentMsgArea.PostACS := '^';
        CurrentMsgArea.SysopACS := 's255xL';
        CurrentMsgArea.NetACS := '%';
        CurrentMsgArea.MaxMsgs := 65535;
        CurrentMsgArea.MaxDays := 65535;
        CurrentMsgArea.MBFormat := 1;
        CurrentMsgArea.MBType := 1;
        CurrentMsgArea.Anonymous := 1;
        CurrentMsgArea.MBPost := 2;
        CurrentMsgArea.Kludge_Color := 12;
        CurrentMsgArea.Quote_Color := 10;
        CurrentMsgArea.Tear_Color := 1;
        CurrentMsgArea.Origin_Color := 9;
        CurrentMsgArea.Text_Color := 7;
        CurrentMsgArea.CreateDate := ltime;
        CurrentMsgArea.QWKIndex := 0;
        Write(MsgAreaFile, CurrentMsgArea);

        CurrentMsgArea.Name := 'General Messages';
        CurrentMsgArea.FileName := 'GENERAL';
        CurrentMsgArea.MBPost := 1;
        CurrentMsgArea.QWKIndex := 1;
        Write(MsgAreaFile, CurrentMsgArea);
      end;
  else
    StartupError('MAREAS.DAT file could not be opened');
  end;
  numboards := FileSize(MsgAreaFile);
  Seek(MsgAreaFile, 0);
  if not DisablePathResolution then
  begin
    Write('~Checking message paths'#13);
    while not Eof(MsgAreaFile) do
    begin
      Read(MsgAreaFile, CurrentMsgArea);
      if CurrentMsgArea.MsgPath <> '' then
        if not mkpath(CurrentMsgArea.MsgPath) then
          WriteLn(CurrentMsgArea.MsgPath + ' message directory could not be created.');
    end;
    ClrEol;
  end;
  Close(MsgAreaFile);

  Assign(NetworkFile, Config.DataPath + 'NETWORK.DAT');
  OpenFile(NetworkFile, 64, SizeOf(NetworkRec));
  case IOResult of
    0:
      begin
        {$I-} Read(NetworkFile, NetworkSettings); {$I+}
        if IOResult > 0 then StartupError('NETWORK.DAT file structure is damaged');
        Close(NetworkFile);
      end;
    2:
      begin
        WriteLn('  NETWORK.DAT file missing - fixing . . .');
        Rewrite(NetworkFile);
        FillChar(NetworkSettings, SizeOf(NetworkSettings), 0);
        NetworkSettings.Origin := Copy(StripColor(Config.BBSName) + ' ' + Config.BBSPhone, 1, 50);
        NetworkSettings.Kludge_Color := 13;
        NetworkSettings.Quote_Color := 10;
        NetworkSettings.Tear_Color := 9;
        NetworkSettings.Origin_Color := 9;
        NetworkSettings.Text_Color := 7;
        NetworkSettings.Flags := [NStrip, NAddTear, NHoldUser, NKill, NStripColour];
        NetworkSettings.ReadACS := '^';
        NetworkSettings.PostACS := '^';
        NetworkSettings.SysopACS := 's255xL';
        NetworkSettings.AreaFormat := 1;
        NetworkSettings.DefAddr := 1;
        Write(NetworkFile, NetworkSettings);
        Close(NetworkFile);
      end;
  else
    StartupError('NETWORK.DAT file could not be opened');
  end;

  Assign(NodeFile, Config.DataPath + 'NODES.DAT');
  OpenFile(NodeFile, 18, SizeOf(NodesRec));
  case IOResult of
    0: ;
    2:
      begin
        WriteLn('  NODES.DAT file missing - fixing . . .');
        Rewrite(NodeFile);
        FillChar(NodeData, SizeOf(NodeData), 0);
        NodeData.Active := True;
        NodeData.StatusID := 1;
        Write(NodeFile, NodeData);
        Close(NodeFile);
        OpenFile(NodeFile, 18, SizeOf(NodesRec));
      end;
  else
    StartupError('NODES.DAT file could not be opened');
  end;
  if NodeNumber > 0 then
    if NodeNumber > FileSize(NodeFile) then StartupError('Specified node number is invalid')
    else
    begin
      Seek(NodeFile, NodeNumber - 1);
      Read(NodeFile, NodeData);
      if not NodeData.Active then StartupError('Specified node is not active');
      if not OverrideNode then
        if NodeData.StatusID <> 1 then
        begin
          WriteLn;
          WriteLn('Specified node is flagged as unavailable.  This flag could mean:');
          WriteLn('    (a) the node is REALLY in use on another node');
          WriteLn('    (b) the node previously had a system error and was unable to reset');
          WriteLn;
          WriteLn('The specified node can still be used.  However, if it the node is already in');
          WriteLn('use, it is *STRONGLY* recommended not to load the same node more than once.');
          WriteLn;
          if askyn('Continue? (Y/n) ') then StartupError('Specified node is unavailable');
        end;
    end;
  Close(NodeFile);
  if PresetBaud >= 0 then update_nodeid(NodeNumber, 3);

  if NodeNumber > 0 then
  begin
    Assign(ModemFile, Config.DataPath + 'MODEM' + cstrl(NodeNumber) + '.DAT');
    OpenFile(ModemFile, 64, SizeOf(ModemRec));
    case IOResult of
      0:
        begin
          {$I-} Read(ModemFile, Modem); {$I+}
          if IOResult > 0 then
            StartupError('MODEM' + cstrl(NodeNumber) + '.DAT file structure is damaged');
          Close(ModemFile);
        end;
      2:
        begin
          WriteLn('  MODEM' + cstrl(NodeNumber) + '.DAT file missing - using default . . .');
          Rewrite(ModemFile);
          Write(ModemFile, Modem);
          Close(ModemFile);
        end;
    else
      StartupError('MODEM' + cstrl(NodeNumber) + '.DAT file could not be opened');
    end;
  end;
  if ConnectSuffix <> '' then
    TransferRateBoost := Pos(Modem.Code_ARQ, allcaps(ConnectSuffix)) > 0;
  if Modem.ComPort = 0 then
    if PresetBaud > 0 then StartupError('Modem configured for local use only; REFUSING connection!')
    else localioonly := True;

  Assign(ProtFile, Config.DataPath + 'PROTOCOL.DAT');
  OpenFile(ProtFile, 65, SizeOf(ProtRec));
  case IOResult of
    0: ;
    2:
      begin
        WriteLn('  PROTOCOL.DAT file missing - fixing . . .');
        Rewrite(ProtFile);
      end;
  else
    StartupError('PROTOCOL.DAT file could not be opened');
  end;
  if FileSize(ProtFile) <= 26 then
  begin
    FillChar(Protocol, SizeOf(Protocol), 0);
    Seek(ProtFile, FileSize(ProtFile));
    while FileSize(ProtFile) < 26 do Write(ProtFile, Protocol);
  end
  else
  begin
    Seek(ProtFile, 27);
    Truncate(ProtFile);
  end;
  Close(ProtFile);

  Assign(ShortMsgFile, Config.DataPath + 'SHORTMSG.DAT');
  OpenFile(ShortMsgFile, 64, SizeOf(ShortMsgRec));
  case IOResult of
    0: Close(ShortMsgFile);
    2:
      begin
        WriteLn('  SHORTMSG.DAT file missing - fixing . . .');
        Rewrite(ShortMsgFile);
        Close(ShortMsgFile);
      end;
  else
    StartupError('SHORTMSG.DAT file could not be opened');
  end;

  Assign(SysopMacroFile, Config.DataPath + 'SMACROS.DAT');
  OpenFile(SysopMacroFile, 64, SizeOf(SMacroRec));
  case IOResult of
    0:
      begin
        Read(SysopMacroFile, SysOpMacros);
        Close(SysopMacroFile);
      end;
    2:
      begin
        WriteLn('  SMACROS.DAT file missing - fixing . . .');
        Rewrite(SysopMacroFile);
        FillChar(SysOpMacros, SizeOf(SysOpMacros), 0);
        Write(SysopMacroFile, SysOpMacros);
        Close(SysopMacroFile);
      end;
  else
    StartupError('SMACRO.DAT file could not be opened');
  end;

  Assign(SystemFile, Config.DataPath + 'SYSTEM.DAT');
  OpenFile(SystemFile, 64, 128);
  case IOResult of
    0: Close(SystemFile);
    2:
      begin
        WriteLn('  SYSTEM.DAT file missing - fixing . . .');
        Rewrite(SystemFile);
        FillChar(SystemSettings, SizeOf(SystemSettings), 0);
        Write(SystemFile, SystemSettings);
        Close(SystemFile);
      end;
  else
    StartupError('SYSTEM.DAT file could not be opened');
  end;

  Assign(NodeActivityFile, Config.DataPath + 'TIMELOG.DAT');
  OpenFile(NodeActivityFile, 64, SizeOf(NodeActivityRecord));
  case IOResult of
    0: Close(NodeActivityFile);
    2:
      begin
        WriteLn('  TIMELOG.DAT file missing - fixing . . .');
        Rewrite(NodeActivityFile);
        Close(NodeActivityFile);
      end;
  else
    StartupError('TIMELOG.DAT file could not be opened');
  end;

  Assign(UserFile, Config.DataPath + 'USERS.DAT');
  OpenFile(UserFile, 64, SizeOf(UserRec));
  Index := IOResult;
  if Index = 0 then
    if FileSize(UserFile) = 0 then Index := 2;
  if Index = 2 then
  begin
    WriteLn('  USERS.DAT file missing - fixing . . .');
    Rewrite(UserFile);
    FillChar(ThisUser, SizeOf(ThisUser), 0);
    ThisUser.Name := 'SysOp';
    ThisUser.RealName := 'SysOp';
    ThisUser.Street := 'YOUR PERSONAL INFORMATION';
    ThisUser.Location := 'City, State/Province';
    ThisUser.PWText := 'SYSOP';
    ThisUser.PWCRC := crc32str(ThisUser.PWText);
    ThisUser.FirstDate := Common.Date;
    ThisUser.PWDate := Common.Date;
    ThisUser.BirthDate := '00/00/00';
    ThisUser.Gender := '*';
    if Config.MonoScreen then ThisUser.UGraphics := 0
    else ThisUser.UGraphics := 1;
    ThisUser.LineLen := 80;
    ThisUser.PageLen := 24;
    ThisUser.Flags := [NewUserMsg, ClsMsg, HotKey, Pause, Novice];
    ThisUser.SL := 255;
    ThisUser.AFlags1 := ['A'..'Z'];
    ThisUser.AFlags2 := ['A'..'Z'];
    ThisUser.UserID := 1;
    ThisUser.Level := 'B';
    ThisUser.MacroPtr := -1;
    ThisUser.LastConf := '@';
    ThisUser.Credit := 9999;
    ThisUser.FSEType := 2;
    ThisUser.DefProtocol := '!';
    ThisUser.Language := 'ENGLISH';
    Write(UserFile, ThisUser);
    Close(UserFile);
  end
  else if Index = 0 then Close(UserFile)
  else StartupError('USERS.DAT file could not be opened');

  Assign(VoteFile, Config.DataPath + 'VOTING.DAT');
  OpenFile(VoteFile, 64, SizeOf(VoteRec));
  case IOResult of
    0: Close(VoteFile);
    2:
      begin
        WriteLn('  VOTING.DAT file missing - fixing . . .');
        Rewrite(VoteFile);
        FillChar(Vote, SizeOf(Vote), 0);
        Vote.Answer[0].Desc := 'No Comment';
        for Index := 1 to 20 do Write(VoteFile, Vote);
        Close(VoteFile);
      end;
  else
    StartupError('VOTING.DAT file could not be opened');
  end;
end;

{ Return Failed after calling OpenFile. }
function LanguageIndexReadFailed(FileName: String): Boolean;
var
  F: File;  { File opened using FileName }
  Failed: Boolean;  { Failed flag for LanguageIndexReadFailed }
begin
  Assign(F, FileName);
  OpenFile(F, 64, 1);
  {$I-}
  BlockRead(F, LangIndex, SizeOf(LangIndex));
  Failed := IOResult > 0;
  {$I+}
  Close(F);
  LanguageIndexReadFailed := Failed;
end;

{ Check indexes and languages using FAREAS.IDX and FILES.IDX. }
procedure CheckIndexesAndLanguages;
begin
  if not exist(Config.DataPath + 'FAREAS.IDX') then
    StartupError('FAREAS.IDX file missing - rebuild externally');
  if not exist(Config.DataPath + 'FILES.IDX') then
    StartupError('FILES.IDX file missing - rebuild externally');
  if not exist(Config.DataPath + 'MAREAS.IDX') then
    StartupError('MAREAS.IDX file missing - rebuild externally');
  if not exist(Config.DataPath + 'QWK.IDX') then
    StartupError('QWK.IDX file missing - rebuild externally');

  Assign(UserNameIndex, Config.DataPath + 'USERS.IDX');
  OpenFile(UserNameIndex, 64, SizeOf(UserIdxRec));
  case IOResult of
    0: Close(UserNameIndex);
    2: StartupError('USERS.IDX file missing - rebuild externally');
  else
    StartupError('USERS.IDX file could not be opened');
  end;
  Assign(UserIDIndex, Config.DataPath + 'USERID.IDX');
  OpenFile(UserIDIndex, 64, SizeOf(IDidxrec));
  case IOResult of
    0: Close(UserIDIndex);
    2: StartupError('USERID.IDX file missing - rebuild externally');
  else
    StartupError('USERID.IDX file could not be opened');
  end;

  OpenFile(LangFile, 64, SizeOf(LanguageRec));
  while not Eof(LangFile) do
  begin
    Read(LangFile, CurLanguage);
    if not exist(Config.LangPath + CurLanguage.FileName + '.TGL') then
      StartupError(CurLanguage.FileName + '.TGL file is missing - recompile language text')
    else if LanguageIndexReadFailed(Config.LangPath + CurLanguage.FileName + '.TGL') then
      StartupError(CurLanguage.FileName + '.TGL file is damaged - recompile language text');
  end;
  Seek(LangFile, 0);
  Read(LangFile, CurLanguage);
  Close(LangFile);
end;

{ Process startup events using CRITICAL.ERR. }
procedure ProcessStartupEvents;
var
  Index: Integer;
begin
  lcolor(11);
  if SkipPendingEvents then
  begin
    WriteLn('Skipping all pending events . . .');
    OpenFile(EventFile, 17, SizeOf(EventRec));
    for Index := 1 to MaxEvents do
      with EventList^[Index] do
        if EType in ['E', 'O', 'P'] then LastExec := ltime;
    Write(EventFile, EventList^);
    Close(EventFile);
  end;
  if exist(StartDir + '\CRITICAL.ERR') then
  begin
    kill(StartDir + '\CRITICAL.ERR');
    inchistory(23, 1);
    CriticalErrorFound := True;
  end;
end;

{ Check nightly maintenance and update History.Date. }
procedure CheckNightlyMaintenance;
begin
  History.Date := Common.Date;
  OpenFile(HistoryFile, 64, SizeOf(HistoryRec));
  if FileSize(HistoryFile) > 0 then
  begin
    Seek(HistoryFile, FileSize(HistoryFile) - 1);
    Read(HistoryFile, History);
  end;
  Close(HistoryFile);
  if History.Date <> Common.Date then
  begin
    WriteLn('Performing nightly maintenance . . .');
    DailyMaintenance;
  end;
end;

{ Update HangUp and RemoteSession during allocbuffers. }
procedure allocbuffers;
var
  Reserved: Word; { Preserves the original frame layout. }
begin
  New(msgbuf);
  GetMem(mheader, 8268);
  GetMem(msgptr, 8268);
  if (msgbuf = nil) or (mheader = nil) or (msgptr = nil) then
    StartupError('Can''t allocate memory for message buffers (82K)');
  GetMem(LangText, $FFFF);
  if LangText = nil then
    StartupError('Can''t allocate memory for language buffers (64K)');
  New(EventList);
  if EventList = nil then
    StartupError('Can''t allocate memory for event table (1K)');
  New(cmdr);
  if cmdr = nil then
    StartupError('Can''t allocate memory for menu buffers (25K)');
  New(UploadQueue);
  New(DownloadQueue);
  if (DownloadQueue = nil) or (UploadQueue = nil) then
    StartupError('Can''t allocate memory for file queues (12K)');

  HangUp := False;
  RemoteSession := False;
  outcom := False;
  ExitRequested := False;
  CheckBreak := False;
  slogging := True;
  trapping := False;
  LocalSysOpOverride := False;
  beepend := False;
  CriticalErrorFound := False;
  CheckSnow := Config.CGASnow;
  DirectVideo := not Config.UseBIOS;
  inuseredit := False;
  wantout := True;
  inchat := False;
  lil := 0;
  ThisUser.PageLen := 23;
  buf := '';
  ChatRequested := False;
  SessionSpeed := 'KB';
  ChatCarry := '';
  ChatReasonText := '';
  CapturingChat := False;
end;

{ Update drive table using sl1. }
procedure UpdateDriveTable;
begin
  if (Drives.Update = 0) or (Config.Drive_TblUpd = 0) or
     ((Config.Drive_TblUpd <> 255) and
      (LongInt(Config.Drive_TblUpd) * 3600 + Drives.Update < ltime)) then
  begin
    WriteLn('Updating drive tables . . .');
    sl1('Updated drive tables');
    loaddrives;
    OpenFile(DriveTableFile, 65, SizeOf(DriveRec));
    if IOResult = 0 then
    begin
      Write(DriveTableFile, Drives);
      Close(DriveTableFile);
    end;
  end;
end;

{ Update ConfigDir and DoorBatchName during init. }
procedure init;
begin
  allocbuffers;
  LoadHardwareSpecification;
  readp;
  WriteLn;
  findbadpaths;
  initp1;
  CheckIndexesAndLanguages;
  ProcessStartupEvents;
  InitLanguage(CurLanguage.FileName, True);
  if NodeNumber = 0 then ConfigDir := StartDir + '\TEMP'
  else ConfigDir := StartDir + '\TEMP' + cstrl(NodeNumber);
  CreateTemporaryDirectories;
  purgedir(ConfigDir + '\', '*.*');
  purgedir(ConfigDir + '\MAIL\', '*.*');
  purgedir(ConfigDir + '\FILE\', '*.*');
  purgedir(ConfigDir + '\ARC\', '*.*');
  DoorBatchName := ConfigDir + '\TGTEMP.' + Config.BatchFileExt;
  CheckNightlyMaintenance;
  UpdateDriveTable;
  if CriticalErrorFound then
  begin
    lcolor(12);
    WriteLn;
    WriteLn('*** Critical error during last BBS execution! ***');
  end;
  MenuReload := True;
  sl1('`0C---------------> `0ESystem booted on ' +
    FormatTimeStamp('%m/%d/%Y %h:%n:%s', ltime) + '`0C <---------------`07');
  OpenSysOpLog;
  TextAttr := 7;
  if scrlines > -1 then SetScreenLines(scrlines)
  else SetScreenLines(Config.ScreenSize);
end;

end.
